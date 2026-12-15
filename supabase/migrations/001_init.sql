-- ============================================================================
-- LaundryTrack Initial Schema, Constraints, Indexes, Triggers, RLS & Storage
-- Revised Stage 3B: strict order_items pricing, payment sync, status FSM,
-- handover_proofs path checks, Storage tightening, and safe order deletion.
-- Consistent with docs/PRD.md and docs/ARCHITECTURE.md
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ----------------------------------------------------------------------------
-- 1. TABLES
-- ----------------------------------------------------------------------------

-- 1.1 Profiles (extends auth.users)
CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email text NOT NULL UNIQUE,
  full_name text NOT NULL CHECK (length(trim(full_name)) > 0),
  phone text,
  role text NOT NULL DEFAULT 'customer' CHECK (role IN ('admin', 'petugas', 'customer')),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 1.2 Laundry Services
CREATE TABLE public.services (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL CHECK (length(trim(name)) > 0),
  description text,
  unit text NOT NULL DEFAULT 'kg' CHECK (length(trim(unit)) > 0),
  price numeric(12, 2) NOT NULL CHECK (price >= 0),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 1.3 Orders
CREATE TABLE public.orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  confirmed_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  status text NOT NULL DEFAULT 'Menunggu Konfirmasi' CHECK (
    status IN (
      'Menunggu Konfirmasi',
      'Dikonfirmasi',
      'Menunggu Diantar ke Laundry',
      'Diterima Laundry',
      'Sedang Diproses',
      'Siap Diambil / Siap Diantar',
      'Dalam Pengantaran',
      'Diserahkan',
      'Selesai',
      'Ditolak'
    )
  ),
  delivery_method text NOT NULL CHECK (
    delivery_method IN ('ambil_sendiri', 'diantar_petugas')
  ),
  address text,
  latitude double precision CHECK (latitude IS NULL OR (latitude BETWEEN -90 AND 90)),
  longitude double precision CHECK (longitude IS NULL OR (longitude BETWEEN -180 AND 180)),
  customer_notes text,
  staff_notes text,
  rejection_reason text,
  estimated_total numeric(12, 2) NOT NULL DEFAULT 0 CHECK (estimated_total >= 0),
  final_total numeric(12, 2) CHECK (final_total IS NULL OR final_total >= 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT orders_delivery_address_required CHECK (
    delivery_method = 'ambil_sendiri'
    OR (address IS NOT NULL AND length(trim(address)) > 0)
  ),
  CONSTRAINT orders_rejection_reason_required CHECK (
    status <> 'Ditolak'
    OR (rejection_reason IS NOT NULL AND length(trim(rejection_reason)) > 0)
  )
);

-- 1.4 Order Items (multi-service support per order with price snapshot)
CREATE TABLE public.order_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  service_id uuid NOT NULL REFERENCES public.services(id) ON DELETE RESTRICT,
  service_name text NOT NULL CHECK (length(trim(service_name)) > 0),
  unit_price numeric(12, 2) NOT NULL CHECK (unit_price >= 0),
  estimated_qty numeric(10, 2) NOT NULL CHECK (estimated_qty > 0),
  actual_qty numeric(10, 2) CHECK (actual_qty IS NULL OR actual_qty > 0),
  subtotal numeric(12, 2) NOT NULL CHECK (subtotal >= 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 1.5 Handover Proofs (foto bukti penyerahan laundry)
-- ON DELETE RESTRICT prevents accidental cascade loss of handover evidence.
CREATE TABLE public.handover_proofs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL UNIQUE REFERENCES public.orders(id) ON DELETE RESTRICT,
  uploaded_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  storage_path text NOT NULL CHECK (length(trim(storage_path)) > 0),
  uploaded_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT handover_proofs_storage_path_matches_order CHECK (
    split_part(storage_path, '/', 1) = order_id::text
    AND length(trim(split_part(storage_path, '/', 2))) > 0
    AND storage_path NOT LIKE '%/%/%'
  )
);

-- 1.6 Payments (pembayaran tunai terpisah dari status proses pesanan)
CREATE TABLE public.payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL UNIQUE REFERENCES public.orders(id) ON DELETE CASCADE,
  amount numeric(12, 2) NOT NULL CHECK (amount >= 0),
  method text NOT NULL DEFAULT 'tunai' CHECK (method = 'tunai'),
  status text NOT NULL DEFAULT 'Belum Dibayar' CHECK (
    status IN ('Belum Dibayar', 'Sudah Dibayar')
  ),
  confirmed_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  confirmed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT payments_confirmation_required CHECK (
    status = 'Belum Dibayar'
    OR (confirmed_by IS NOT NULL AND confirmed_at IS NOT NULL)
  )
);

-- ----------------------------------------------------------------------------
-- 2. INDEXES
-- ----------------------------------------------------------------------------

CREATE INDEX idx_profiles_role_active ON public.profiles(role, is_active);
CREATE INDEX idx_services_is_active ON public.services(is_active);
CREATE INDEX idx_orders_customer_created ON public.orders(customer_id, created_at DESC);
CREATE INDEX idx_orders_status_created ON public.orders(status, created_at DESC);
CREATE INDEX idx_order_items_order_id ON public.order_items(order_id);
CREATE INDEX idx_order_items_service_id ON public.order_items(service_id);
CREATE INDEX idx_payments_status ON public.payments(status);

-- ----------------------------------------------------------------------------
-- 3. HELPER FUNCTIONS & TRIGGERS
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_services_updated_at
  BEFORE UPDATE ON public.services
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_orders_updated_at
  BEFORE UPDATE ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_order_items_updated_at
  BEFORE UPDATE ON public.order_items
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_payments_updated_at
  BEFORE UPDATE ON public.payments
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Helper RLS: returns true only when caller is active and holds one of target_roles
CREATE OR REPLACE FUNCTION public.is_active_role(target_roles text[])
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND is_active = true
      AND role = ANY(target_roles)
  );
$$;

-- Helper: true only when invoked inside an authorized internal trigger chain
CREATE OR REPLACE FUNCTION public.is_internal_sync()
RETURNS boolean
LANGUAGE sql
VOLATILE
AS $$
  SELECT pg_trigger_depth() > 1
     AND current_setting('app.internal_sync', true) = 'true';
$$;

-- Automatically create a customer profile when a new auth.users row is inserted.
-- Always defaults role to 'customer' regardless of client metadata.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, phone, role, is_active)
  VALUES (
    NEW.id,
    COALESCE(NEW.email, ''),
    COALESCE(
      NULLIF(trim(NEW.raw_user_meta_data->>'full_name'), ''),
      split_part(COALESCE(NEW.email, 'User'), '@', 1)
    ),
    NULLIF(trim(NEW.raw_user_meta_data->>'phone'), ''),
    'customer',
    true
  );
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Prevent non-admin users from altering role, is_active, or email,
-- and prevent admins from demoting/deactivating their own account.
CREATE OR REPLACE FUNCTION public.guard_profile_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Allow server/service_role operations (e.g., migrations or Edge Function)
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  IF NOT public.is_active_role(ARRAY['admin']) THEN
    IF NEW.role IS DISTINCT FROM OLD.role
       OR NEW.is_active IS DISTINCT FROM OLD.is_active
       OR NEW.email IS DISTINCT FROM OLD.email THEN
      RAISE EXCEPTION 'Only active admins may change role, status, or email';
    END IF;
  ELSE
    IF NEW.id = auth.uid()
       AND (NEW.role IS DISTINCT FROM OLD.role OR NEW.is_active = false) THEN
      RAISE EXCEPTION 'Admins cannot demote or deactivate their own account';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_guard_profile_update
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.guard_profile_update();

-- Enforce clean initial state when a customer inserts a new order
CREATE OR REPLACE FUNCTION public.prepare_order_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  NEW.status := 'Menunggu Konfirmasi';
  NEW.confirmed_by := NULL;
  NEW.staff_notes := NULL;
  NEW.rejection_reason := NULL;
  NEW.estimated_total := 0;
  NEW.final_total := NULL;
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_prepare_order_insert
  BEFORE INSERT ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.prepare_order_insert();

-- Automatically create initial payment record when an order is created
CREATE OR REPLACE FUNCTION public.create_initial_payment()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.payments (order_id, amount, method, status)
  VALUES (NEW.id, NEW.estimated_total, 'tunai', 'Belum Dibayar');
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_orders_create_payment
  AFTER INSERT ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.create_initial_payment();

-- Snapshot service_name & unit_price from services and compute subtotal on INSERT
CREATE OR REPLACE FUNCTION public.prepare_order_item_insert()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_service public.services%ROWTYPE;
BEGIN
  SELECT * INTO v_service
  FROM public.services
  WHERE id = NEW.service_id
    AND is_active = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Selected service does not exist or is inactive';
  END IF;

  NEW.service_name := v_service.name;
  NEW.unit_price := v_service.price;
  NEW.actual_qty := NULL;
  NEW.subtotal := round(v_service.price * NEW.estimated_qty, 2);
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_prepare_order_item_insert
  BEFORE INSERT ON public.order_items
  FOR EACH ROW EXECUTE FUNCTION public.prepare_order_item_insert();

-- Guard order_items updates: lock snapshot fields, recalculate subtotal from actual_qty
CREATE OR REPLACE FUNCTION public.guard_order_item_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL THEN
    IF NOT public.is_active_role(ARRAY['petugas']) THEN
      RAISE EXCEPTION 'Only active Petugas may update order item actual quantities';
    END IF;

    IF NEW.order_id IS DISTINCT FROM OLD.order_id
       OR NEW.service_id IS DISTINCT FROM OLD.service_id
       OR NEW.service_name IS DISTINCT FROM OLD.service_name
       OR NEW.unit_price IS DISTINCT FROM OLD.unit_price
       OR NEW.estimated_qty IS DISTINCT FROM OLD.estimated_qty THEN
      RAISE EXCEPTION 'Order item service snapshot and estimate fields are immutable';
    END IF;

    IF EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = OLD.order_id AND o.status IN ('Selesai', 'Ditolak')
    ) THEN
      RAISE EXCEPTION 'Cannot update items of a completed or rejected order';
    END IF;

    IF EXISTS (
      SELECT 1 FROM public.payments p
      WHERE p.order_id = OLD.order_id AND p.status = 'Sudah Dibayar'
    ) THEN
      RAISE EXCEPTION 'Cannot update item quantities after payment is confirmed';
    END IF;
  END IF;

  NEW.subtotal := round(OLD.unit_price * COALESCE(NEW.actual_qty, OLD.estimated_qty), 2);
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_guard_order_item_update
  BEFORE UPDATE ON public.order_items
  FOR EACH ROW EXECUTE FUNCTION public.guard_order_item_update();

-- Recalculate orders.estimated_total / final_total and unpaid payments.amount
-- whenever order_items are inserted, updated, or deleted.
CREATE OR REPLACE FUNCTION public.sync_order_totals_from_items()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order_id uuid;
  v_estimated_sum numeric(12, 2);
  v_actual_sum numeric(12, 2);
  v_has_actual boolean;
  v_prev_sync text;
BEGIN
  v_order_id := COALESCE(NEW.order_id, OLD.order_id);

  -- Skip if the parent order itself no longer exists (e.g., cascade delete)
  IF NOT EXISTS (SELECT 1 FROM public.orders WHERE id = v_order_id) THEN
    RETURN COALESCE(NEW, OLD);
  END IF;

  SELECT
    COALESCE(SUM(round(unit_price * estimated_qty, 2)), 0),
    COALESCE(SUM(subtotal), 0),
    COALESCE(bool_or(actual_qty IS NOT NULL), false)
  INTO v_estimated_sum, v_actual_sum, v_has_actual
  FROM public.order_items
  WHERE order_id = v_order_id;

  v_prev_sync := current_setting('app.internal_sync', true);
  PERFORM set_config('app.internal_sync', 'true', true);

  IF v_has_actual THEN
    UPDATE public.orders
    SET estimated_total = v_estimated_sum,
        final_total = v_actual_sum
    WHERE id = v_order_id
      AND (estimated_total IS DISTINCT FROM v_estimated_sum OR final_total IS DISTINCT FROM v_actual_sum);
  ELSE
    UPDATE public.orders
    SET estimated_total = v_estimated_sum
    WHERE id = v_order_id
      AND estimated_total IS DISTINCT FROM v_estimated_sum;
  END IF;

  UPDATE public.payments p
  SET amount = COALESCE(o.final_total, o.estimated_total)
  FROM public.orders o
  WHERE p.order_id = o.id
    AND o.id = v_order_id
    AND p.status = 'Belum Dibayar'
    AND p.amount IS DISTINCT FROM COALESCE(o.final_total, o.estimated_total);

  PERFORM set_config('app.internal_sync', COALESCE(NULLIF(v_prev_sync, ''), 'false'), true);

  RETURN COALESCE(NEW, OLD);
EXCEPTION
  WHEN OTHERS THEN
    PERFORM set_config('app.internal_sync', COALESCE(NULLIF(v_prev_sync, ''), 'false'), true);
    RAISE;
END;
$$;

CREATE TRIGGER trg_order_items_sync_totals
  AFTER INSERT OR UPDATE OR DELETE ON public.order_items
  FOR EACH ROW EXECUTE FUNCTION public.sync_order_totals_from_items();

-- Guard order updates: lock core details, enforce strict status FSM, and check 'Selesai' preconditions
CREATE OR REPLACE FUNCTION public.guard_order_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_internal boolean;
  v_transition_ok boolean := false;
BEGIN
  v_internal := public.is_internal_sync();

  IF auth.uid() IS NOT NULL AND NOT v_internal THEN
    IF NOT public.is_active_role(ARRAY['petugas']) THEN
      RAISE EXCEPTION 'Only active Petugas may update orders';
    END IF;

    IF OLD.status IN ('Selesai', 'Ditolak') THEN
      RAISE EXCEPTION 'Completed or rejected orders cannot be modified';
    END IF;

    -- Lock customer core details & estimated_total (US05-AC3)
    IF NEW.customer_id IS DISTINCT FROM OLD.customer_id
       OR NEW.delivery_method IS DISTINCT FROM OLD.delivery_method
       OR NEW.address IS DISTINCT FROM OLD.address
       OR NEW.latitude IS DISTINCT FROM OLD.latitude
       OR NEW.longitude IS DISTINCT FROM OLD.longitude
       OR NEW.customer_notes IS DISTINCT FROM OLD.customer_notes
       OR NEW.estimated_total IS DISTINCT FROM OLD.estimated_total THEN
      RAISE EXCEPTION 'Core order details cannot be modified after submission';
    END IF;

    -- Prevent final_total edits after payment is already confirmed
    IF NEW.final_total IS DISTINCT FROM OLD.final_total THEN
      IF EXISTS (
        SELECT 1 FROM public.payments p
        WHERE p.order_id = OLD.id AND p.status = 'Sudah Dibayar'
      ) THEN
        RAISE EXCEPTION 'Cannot change final_total after cash payment is confirmed';
      END IF;
    END IF;

    -- Reject non-empty rejection_reason unless order is Ditolak
    IF NEW.status <> 'Ditolak' AND NEW.rejection_reason IS DISTINCT FROM OLD.rejection_reason AND NEW.rejection_reason IS NOT NULL THEN
      RAISE EXCEPTION 'rejection_reason may only be set when rejecting an order';
    END IF;
  END IF;

  -- Enforce strict status state machine whenever status changes
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    IF auth.uid() IS NOT NULL AND NOT public.is_active_role(ARRAY['petugas']) THEN
      RAISE EXCEPTION 'Only active Petugas may transition order status';
    END IF;

    v_transition_ok := CASE OLD.status
      WHEN 'Menunggu Konfirmasi' THEN NEW.status IN ('Dikonfirmasi', 'Ditolak')
      WHEN 'Dikonfirmasi' THEN NEW.status = 'Menunggu Diantar ke Laundry'
      WHEN 'Menunggu Diantar ke Laundry' THEN NEW.status = 'Diterima Laundry'
      WHEN 'Diterima Laundry' THEN NEW.status = 'Sedang Diproses'
      WHEN 'Sedang Diproses' THEN NEW.status = 'Siap Diambil / Siap Diantar'
      WHEN 'Siap Diambil / Siap Diantar' THEN
        (OLD.delivery_method = 'diantar_petugas' AND NEW.status = 'Dalam Pengantaran')
        OR (OLD.delivery_method = 'ambil_sendiri' AND NEW.status = 'Diserahkan')
      WHEN 'Dalam Pengantaran' THEN
        (OLD.delivery_method = 'diantar_petugas' AND NEW.status = 'Diserahkan')
      WHEN 'Diserahkan' THEN NEW.status = 'Selesai'
      ELSE false
    END;

    IF NOT v_transition_ok THEN
      RAISE EXCEPTION 'Invalid order status transition from "%" to "%" for delivery_method "%"',
        OLD.status, NEW.status, OLD.delivery_method;
    END IF;

    -- Confirming an order requires at least one order item and records confirmed_by
    IF OLD.status = 'Menunggu Konfirmasi' AND NEW.status = 'Dikonfirmasi' THEN
      IF NOT EXISTS (SELECT 1 FROM public.order_items oi WHERE oi.order_id = NEW.id) THEN
        RAISE EXCEPTION 'Cannot confirm an order without order items';
      END IF;
    END IF;

    IF OLD.status = 'Menunggu Konfirmasi' AND NEW.status IN ('Dikonfirmasi', 'Ditolak') THEN
      IF auth.uid() IS NOT NULL THEN
        NEW.confirmed_by := auth.uid();
      END IF;
    ELSIF NEW.confirmed_by IS DISTINCT FROM OLD.confirmed_by THEN
      RAISE EXCEPTION 'confirmed_by can only be set during initial order confirmation or rejection';
    END IF;

    -- Enforce US08-AC3 & cash payment rule before marking order Selesai
    IF NEW.status = 'Selesai' THEN
      IF NOT EXISTS (
        SELECT 1 FROM public.handover_proofs hp WHERE hp.order_id = NEW.id
      ) THEN
        RAISE EXCEPTION 'Order cannot be marked Selesai without a handover proof photo';
      END IF;

      IF NOT EXISTS (
        SELECT 1
        FROM public.payments p
        WHERE p.order_id = NEW.id AND p.status = 'Sudah Dibayar'
      ) THEN
        RAISE EXCEPTION 'Order cannot be marked Selesai before cash payment is confirmed';
      END IF;
    END IF;
  ELSIF auth.uid() IS NOT NULL AND NOT v_internal AND NEW.confirmed_by IS DISTINCT FROM OLD.confirmed_by THEN
    RAISE EXCEPTION 'confirmed_by cannot be modified directly';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_guard_order_update
  BEFORE UPDATE ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.guard_order_update();

-- Sync unpaid payment amount when final_total is updated directly on orders
CREATE OR REPLACE FUNCTION public.sync_unpaid_payment_amount()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_prev_sync text;
  v_target_amount numeric(12, 2);
BEGIN
  IF NEW.final_total IS DISTINCT FROM OLD.final_total THEN
    v_target_amount := COALESCE(NEW.final_total, NEW.estimated_total);
    v_prev_sync := current_setting('app.internal_sync', true);
    PERFORM set_config('app.internal_sync', 'true', true);

    UPDATE public.payments
    SET amount = v_target_amount
    WHERE order_id = NEW.id
      AND status = 'Belum Dibayar'
      AND amount IS DISTINCT FROM v_target_amount;

    PERFORM set_config('app.internal_sync', COALESCE(NULLIF(v_prev_sync, ''), 'false'), true);
  END IF;
  RETURN NEW;
EXCEPTION
  WHEN OTHERS THEN
    PERFORM set_config('app.internal_sync', COALESCE(NULLIF(v_prev_sync, ''), 'false'), true);
    RAISE;
END;
$$;

CREATE TRIGGER trg_orders_sync_payment_amount
  AFTER UPDATE OF final_total ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.sync_unpaid_payment_amount();

-- Allow deleting only empty orders in 'Menunggu Konfirmasi' without payment/proof.
-- Rejected ('Ditolak') orders are preserved so rejection reasons remain in history.
CREATE OR REPLACE FUNCTION public.guard_order_delete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NOT public.is_active_role(ARRAY['admin']) THEN
    RAISE EXCEPTION 'Only active admins may delete orders';
  END IF;

  IF OLD.status <> 'Menunggu Konfirmasi'
     OR EXISTS (SELECT 1 FROM public.order_items oi WHERE oi.order_id = OLD.id) THEN
    RAISE EXCEPTION 'Only empty orders with status Menunggu Konfirmasi may be deleted';
  END IF;

  IF EXISTS (SELECT 1 FROM public.handover_proofs hp WHERE hp.order_id = OLD.id) THEN
    RAISE EXCEPTION 'Cannot delete an order that has a handover proof';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.payments p
    WHERE p.order_id = OLD.id AND p.status = 'Sudah Dibayar'
  ) THEN
    RAISE EXCEPTION 'Cannot delete an order with confirmed payment history';
  END IF;

  RETURN OLD;
END;
$$;

CREATE TRIGGER trg_guard_order_delete
  BEFORE DELETE ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.guard_order_delete();

-- Guard handover_proofs inserts & updates
CREATE OR REPLACE FUNCTION public.guard_handover_proof_write()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order_status text;
BEGIN
  IF auth.uid() IS NOT NULL THEN
    IF NOT public.is_active_role(ARRAY['petugas']) THEN
      RAISE EXCEPTION 'Only active Petugas may upload or update handover proofs';
    END IF;
    NEW.uploaded_by := auth.uid();
  END IF;

  IF TG_OP = 'UPDATE' AND NEW.order_id IS DISTINCT FROM OLD.order_id THEN
    RAISE EXCEPTION 'handover_proofs.order_id cannot be changed';
  END IF;

  SELECT status INTO v_order_status
  FROM public.orders
  WHERE id = NEW.order_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target order does not exist';
  END IF;

  IF v_order_status IN ('Selesai', 'Ditolak') THEN
    RAISE EXCEPTION 'Cannot upload handover proof for completed or rejected orders';
  END IF;

  NEW.uploaded_at := now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_guard_handover_proof_write
  BEFORE INSERT OR UPDATE ON public.handover_proofs
  FOR EACH ROW EXECUTE FUNCTION public.guard_handover_proof_write();

-- Guard payments updates: Petugas can only confirm Belum Dibayar -> Sudah Dibayar,
-- cannot manipulate amount/method/order_id, and cannot re-confirm Sudah Dibayar.
CREATE OR REPLACE FUNCTION public.guard_payment_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF public.is_internal_sync() THEN
    IF OLD.status = 'Sudah Dibayar' THEN
      RAISE EXCEPTION 'Confirmed payment amount cannot be altered';
    END IF;
    RETURN NEW;
  END IF;

  IF auth.uid() IS NOT NULL AND NOT public.is_active_role(ARRAY['petugas']) THEN
    RAISE EXCEPTION 'Only active Petugas may confirm payments';
  END IF;

  IF OLD.status = 'Sudah Dibayar' THEN
    RAISE EXCEPTION 'Confirmed payment cannot be modified or re-confirmed';
  END IF;

  IF NEW.order_id IS DISTINCT FROM OLD.order_id
     OR NEW.amount IS DISTINCT FROM OLD.amount
     OR NEW.method IS DISTINCT FROM OLD.method THEN
    RAISE EXCEPTION 'Payment order, amount, and method cannot be modified manually';
  END IF;

  IF OLD.status <> 'Belum Dibayar' OR NEW.status <> 'Sudah Dibayar' THEN
    RAISE EXCEPTION 'Payment status can only change from Belum Dibayar to Sudah Dibayar';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.id = OLD.order_id AND o.status IN ('Ditolak', 'Selesai')
  ) THEN
    RAISE EXCEPTION 'Cannot confirm payment on a rejected or completed order';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.order_items oi WHERE oi.order_id = OLD.order_id
  ) THEN
    RAISE EXCEPTION 'Cannot confirm payment for an empty order without items';
  END IF;

  IF auth.uid() IS NOT NULL THEN
    NEW.confirmed_by := auth.uid();
  END IF;
  NEW.confirmed_at := now();

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_guard_payment_update
  BEFORE UPDATE ON public.payments
  FOR EACH ROW EXECUTE FUNCTION public.guard_payment_update();

-- ----------------------------------------------------------------------------
-- 4. ROW LEVEL SECURITY (RLS)
-- ----------------------------------------------------------------------------

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.handover_proofs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

-- 4.1 profiles policies
-- Users can read their own profile even if is_active = false so UI can show deactivation notice.
CREATE POLICY profiles_select_own
  ON public.profiles FOR SELECT
  TO authenticated
  USING (id = auth.uid());

CREATE POLICY profiles_select_admin
  ON public.profiles FOR SELECT
  TO authenticated
  USING (public.is_active_role(ARRAY['admin']));

CREATE POLICY profiles_select_petugas_customers
  ON public.profiles FOR SELECT
  TO authenticated
  USING (
    public.is_active_role(ARRAY['petugas'])
    AND EXISTS (
      SELECT 1 FROM public.orders o WHERE o.customer_id = profiles.id
    )
  );

CREATE POLICY profiles_update_own_active
  ON public.profiles FOR UPDATE
  TO authenticated
  USING (id = auth.uid() AND is_active = true)
  WITH CHECK (id = auth.uid() AND is_active = true);

CREATE POLICY profiles_update_admin
  ON public.profiles FOR UPDATE
  TO authenticated
  USING (public.is_active_role(ARRAY['admin']))
  WITH CHECK (public.is_active_role(ARRAY['admin']));

-- 4.2 services policies
CREATE POLICY services_select_customer
  ON public.services FOR SELECT
  TO authenticated
  USING (public.is_active_role(ARRAY['customer']) AND is_active = true);

CREATE POLICY services_select_staff_admin
  ON public.services FOR SELECT
  TO authenticated
  USING (public.is_active_role(ARRAY['admin', 'petugas']));

CREATE POLICY services_insert_admin
  ON public.services FOR INSERT
  TO authenticated
  WITH CHECK (public.is_active_role(ARRAY['admin']));

CREATE POLICY services_update_admin
  ON public.services FOR UPDATE
  TO authenticated
  USING (public.is_active_role(ARRAY['admin']))
  WITH CHECK (public.is_active_role(ARRAY['admin']));

-- 4.3 orders policies
CREATE POLICY orders_select_customer_own
  ON public.orders FOR SELECT
  TO authenticated
  USING (
    public.is_active_role(ARRAY['customer'])
    AND customer_id = auth.uid()
  );

CREATE POLICY orders_select_staff_admin
  ON public.orders FOR SELECT
  TO authenticated
  USING (public.is_active_role(ARRAY['admin', 'petugas']));

CREATE POLICY orders_insert_customer
  ON public.orders FOR INSERT
  TO authenticated
  WITH CHECK (
    public.is_active_role(ARRAY['customer'])
    AND customer_id = auth.uid()
    AND status = 'Menunggu Konfirmasi'
    AND confirmed_by IS NULL
    AND staff_notes IS NULL
    AND rejection_reason IS NULL
    AND final_total IS NULL
  );

CREATE POLICY orders_update_petugas
  ON public.orders FOR UPDATE
  TO authenticated
  USING (
    public.is_active_role(ARRAY['petugas'])
    AND status NOT IN ('Selesai', 'Ditolak')
  )
  WITH CHECK (public.is_active_role(ARRAY['petugas']));

-- Admin may delete only empty orders in 'Menunggu Konfirmasi' without payment/proof (PRD 7.2).
-- Rejected ('Ditolak') orders are retained as history.
CREATE POLICY orders_delete_admin_empty_unconfirmed
  ON public.orders FOR DELETE
  TO authenticated
  USING (
    public.is_active_role(ARRAY['admin'])
    AND status = 'Menunggu Konfirmasi'
    AND NOT EXISTS (
      SELECT 1 FROM public.order_items oi WHERE oi.order_id = orders.id
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.handover_proofs hp WHERE hp.order_id = orders.id
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.payments p
      WHERE p.order_id = orders.id AND p.status = 'Sudah Dibayar'
    )
  );

-- 4.4 order_items policies
CREATE POLICY order_items_select_customer_own
  ON public.order_items FOR SELECT
  TO authenticated
  USING (
    public.is_active_role(ARRAY['customer'])
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id AND o.customer_id = auth.uid()
    )
  );

CREATE POLICY order_items_select_staff_admin
  ON public.order_items FOR SELECT
  TO authenticated
  USING (public.is_active_role(ARRAY['admin', 'petugas']));

CREATE POLICY order_items_insert_customer_own
  ON public.order_items FOR INSERT
  TO authenticated
  WITH CHECK (
    public.is_active_role(ARRAY['customer'])
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id
        AND o.customer_id = auth.uid()
        AND o.status = 'Menunggu Konfirmasi'
    )
    AND EXISTS (
      SELECT 1 FROM public.services s
      WHERE s.id = order_items.service_id
        AND s.is_active = true
    )
  );

CREATE POLICY order_items_update_petugas_active
  ON public.order_items FOR UPDATE
  TO authenticated
  USING (
    public.is_active_role(ARRAY['petugas'])
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id
        AND o.status NOT IN ('Selesai', 'Ditolak')
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.payments p
      WHERE p.order_id = order_items.order_id
        AND p.status = 'Sudah Dibayar'
    )
  )
  WITH CHECK (
    public.is_active_role(ARRAY['petugas'])
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id
        AND o.status NOT IN ('Selesai', 'Ditolak')
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.payments p
      WHERE p.order_id = order_items.order_id
        AND p.status = 'Sudah Dibayar'
    )
  );

-- 4.5 handover_proofs policies
CREATE POLICY handover_proofs_select_customer_own
  ON public.handover_proofs FOR SELECT
  TO authenticated
  USING (
    public.is_active_role(ARRAY['customer'])
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = handover_proofs.order_id AND o.customer_id = auth.uid()
    )
  );

CREATE POLICY handover_proofs_select_staff_admin
  ON public.handover_proofs FOR SELECT
  TO authenticated
  USING (public.is_active_role(ARRAY['admin', 'petugas']));

CREATE POLICY handover_proofs_insert_petugas
  ON public.handover_proofs FOR INSERT
  TO authenticated
  WITH CHECK (
    public.is_active_role(ARRAY['petugas'])
    AND uploaded_by = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = handover_proofs.order_id
        AND o.status NOT IN ('Selesai', 'Ditolak')
    )
  );

CREATE POLICY handover_proofs_update_petugas
  ON public.handover_proofs FOR UPDATE
  TO authenticated
  USING (
    public.is_active_role(ARRAY['petugas'])
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = handover_proofs.order_id
        AND o.status NOT IN ('Selesai', 'Ditolak')
    )
  )
  WITH CHECK (
    public.is_active_role(ARRAY['petugas'])
    AND uploaded_by = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = handover_proofs.order_id
        AND o.status NOT IN ('Selesai', 'Ditolak')
    )
  );

-- 4.6 payments policies
CREATE POLICY payments_select_customer_own
  ON public.payments FOR SELECT
  TO authenticated
  USING (
    public.is_active_role(ARRAY['customer'])
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = payments.order_id AND o.customer_id = auth.uid()
    )
  );

CREATE POLICY payments_select_staff_admin
  ON public.payments FOR SELECT
  TO authenticated
  USING (public.is_active_role(ARRAY['admin', 'petugas']));

CREATE POLICY payments_update_petugas
  ON public.payments FOR UPDATE
  TO authenticated
  USING (
    public.is_active_role(ARRAY['petugas'])
    AND status = 'Belum Dibayar'
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = payments.order_id
        AND o.status NOT IN ('Ditolak', 'Selesai')
    )
  )
  WITH CHECK (
    public.is_active_role(ARRAY['petugas'])
    AND method = 'tunai'
    AND status = 'Sudah Dibayar'
    AND confirmed_by = auth.uid()
    AND confirmed_at IS NOT NULL
  );

-- ----------------------------------------------------------------------------
-- 5. SUPABASE STORAGE BUCKET & POLICIES (handover-proofs)
-- ----------------------------------------------------------------------------

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'handover-proofs',
  'handover-proofs',
  false,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO NOTHING;

-- Object path format strictly enforced: <order_id>/<filename>
CREATE POLICY storage_handover_select_staff_admin
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'handover-proofs'
    AND public.is_active_role(ARRAY['admin', 'petugas'])
  );

CREATE POLICY storage_handover_select_customer_own
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'handover-proofs'
    AND public.is_active_role(ARRAY['customer'])
    AND array_length(storage.foldername(name), 1) = 1
    AND (storage.foldername(name))[1] ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = ((storage.foldername(name))[1])::uuid
        AND o.customer_id = auth.uid()
    )
  );

CREATE POLICY storage_handover_insert_petugas
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'handover-proofs'
    AND public.is_active_role(ARRAY['petugas'])
    AND array_length(storage.foldername(name), 1) = 1
    AND (storage.foldername(name))[1] ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = ((storage.foldername(name))[1])::uuid
        AND o.status NOT IN ('Selesai', 'Ditolak')
    )
  );

CREATE POLICY storage_handover_update_petugas
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'handover-proofs'
    AND public.is_active_role(ARRAY['petugas'])
    AND array_length(storage.foldername(name), 1) = 1
    AND (storage.foldername(name))[1] ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = ((storage.foldername(name))[1])::uuid
        AND o.status NOT IN ('Selesai', 'Ditolak')
    )
  )
  WITH CHECK (
    bucket_id = 'handover-proofs'
    AND public.is_active_role(ARRAY['petugas'])
    AND array_length(storage.foldername(name), 1) = 1
    AND (storage.foldername(name))[1] ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
    AND EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = ((storage.foldername(name))[1])::uuid
        AND o.status NOT IN ('Selesai', 'Ditolak')
    )
  );

-- No DELETE policy on storage.objects for handover-proofs to prevent accidental
-- removal of handover evidence by any client role.
