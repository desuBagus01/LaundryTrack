import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:laundry_track/main.dart';
import 'package:laundry_track/models/handover_proof.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/models/payment.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/admin_dashboard_provider.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/customer_order_provider.dart';
import 'package:laundry_track/providers/handover_proof_provider.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/providers/order_draft_provider.dart';
import 'package:laundry_track/providers/payment_provider.dart';
import 'package:laundry_track/providers/petugas_order_provider.dart';
import 'package:laundry_track/providers/service_provider.dart';
import 'package:laundry_track/providers/user_management_provider.dart';
import 'package:laundry_track/repositories/admin_report_repository.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/repositories/location_repository.dart';
import 'package:laundry_track/repositories/order_repository.dart';
import 'package:laundry_track/repositories/payment_repository.dart';
import 'package:laundry_track/repositories/petugas_order_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/repositories/service_repository.dart';
import 'package:laundry_track/repositories/storage_repository.dart';
import 'package:laundry_track/repositories/user_management_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/screens/admin/admin_dashboard_screen.dart';
import 'package:laundry_track/screens/admin/admin_orders_screen.dart';
import 'package:laundry_track/screens/admin/admin_services_screen.dart';
import 'package:laundry_track/screens/admin/admin_users_screen.dart';
import 'package:laundry_track/screens/auth/login_screen.dart';
import 'package:laundry_track/screens/customer/create_order_screen.dart';
import 'package:laundry_track/screens/customer/customer_home_screen.dart';
import 'package:laundry_track/screens/customer/customer_order_detail_screen.dart';
import 'package:laundry_track/screens/customer/customer_orders_screen.dart';
import 'package:laundry_track/screens/petugas/petugas_order_detail_screen.dart';
import 'package:laundry_track/screens/petugas/petugas_orders_screen.dart';
import 'package:laundry_track/widgets/handover_proof_upload_section.dart';
import 'package:laundry_track/widgets/handover_proof_viewer.dart';
import 'package:laundry_track/widgets/payment_status_section.dart';

final Uint8List _testPngBytes = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

/// Store in-memory bersama untuk mensimulasikan integrasi lintas modul
/// Customer ↔ Petugas ↔ Admin sesuai aturan trigger PostgreSQL & RLS.
class _InMemoryBackend {
  final Map<String, UserProfile> profilesById = <String, UserProfile>{
    'cust-a': const UserProfile(
      id: 'cust-a',
      email: 'cust.a@laundrytrack.id',
      fullName: 'Sinta Customer',
      phone: '081234567890',
      role: UserRole.customer,
      isActive: true,
    ),
    'cust-b': const UserProfile(
      id: 'cust-b',
      email: 'cust.b@laundrytrack.id',
      fullName: 'Budi Customer',
      role: UserRole.customer,
      isActive: true,
    ),
    'petugas-1': const UserProfile(
      id: 'petugas-1',
      email: 'petugas@laundrytrack.id',
      fullName: 'Made Petugas',
      role: UserRole.petugas,
      isActive: true,
    ),
    'admin-1': const UserProfile(
      id: 'admin-1',
      email: 'admin@laundrytrack.id',
      fullName: 'Admin Utama',
      role: UserRole.admin,
      isActive: true,
    ),
  };

  final Map<String, LaundryService> servicesById = <String, LaundryService>{
    'svc-1': const LaundryService(
      id: 'svc-1',
      name: 'Cuci Setrika',
      description: 'Cuci bersih dan setrika wangi.',
      unit: 'kg',
      price: 8000,
      isActive: true,
    ),
    'svc-inactive': const LaundryService(
      id: 'svc-inactive',
      name: 'Layanan Nonaktif',
      unit: 'pcs',
      price: 20000,
      isActive: false,
    ),
  };

  final Map<String, Order> ordersById = <String, Order>{};
  final Map<String, List<OrderItem>> itemsByOrderId =
      <String, List<OrderItem>>{};
  final Map<String, Payment> paymentsByOrderId = <String, Payment>{};
  final Map<String, HandoverProof> proofsByOrderId = <String, HandoverProof>{};

  String? currentUserId;
  int _orderSeq = 0;

  UserProfile? get currentProfile =>
      currentUserId == null ? null : profilesById[currentUserId];

  String nextOrderId() => '11111111-1111-1111-1111-00000000000${++_orderSeq}';
}

class _InMemoryAuthRepository implements AuthRepository {
  _InMemoryAuthRepository(this.backend);

  final _InMemoryBackend backend;
  final StreamController<AuthSessionEvent> _controller =
      StreamController<AuthSessionEvent>.broadcast();

  @override
  AuthSessionUser? get currentUser {
    final profile = backend.currentProfile;
    if (profile == null) return null;
    return AuthSessionUser(id: profile.id, email: profile.email);
  }

  @override
  Stream<AuthSessionEvent> get onAuthStateChange => _controller.stream;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    for (final profile in backend.profilesById.values) {
      if (profile.email.toLowerCase() == normalized && password == 'secret123') {
        backend.currentUserId = profile.id;
        return AuthSessionUser(id: profile.id, email: profile.email);
      }
    }
    throw const AuthFailureException('Email atau password tidak sesuai.');
  }

  @override
  Future<SignUpResult> signUpCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async {
    return const SignUpResult(hasActiveSession: false);
  }

  @override
  Future<void> signOut() async {
    backend.currentUserId = null;
  }

  void emitExternalSignOut() {
    backend.currentUserId = null;
    _controller.add(const AuthSessionEvent(kind: AuthChangeKind.signedOut));
  }

  Future<void> close() => _controller.close();
}

class _InMemoryProfileRepository implements ProfileRepository {
  _InMemoryProfileRepository(this.backend);

  final _InMemoryBackend backend;

  @override
  Future<UserProfile?> fetchCurrentUserProfile() async => backend.currentProfile;

  @override
  bool isAccountActive(UserProfile profile) => profile.isActive;
}

class _InMemoryServiceRepository implements ServiceRepository {
  _InMemoryServiceRepository(this.backend);

  final _InMemoryBackend backend;

  @override
  Future<List<LaundryService>> fetchActiveServices() async {
    return backend.servicesById.values.where((s) => s.isActive).toList();
  }

  @override
  Future<List<LaundryService>> fetchAllServices() async {
    return backend.servicesById.values.toList();
  }

  @override
  Future<LaundryService> createService({
    required String name,
    String? description,
    required String unit,
    required double price,
    bool isActive = true,
  }) async {
    final svc = LaundryService(
      id: 'svc-${backend.servicesById.length + 1}',
      name: name,
      description: description,
      unit: unit,
      price: price,
      isActive: isActive,
    );
    backend.servicesById[svc.id] = svc;
    return svc;
  }

  @override
  Future<LaundryService> updateService({
    required String id,
    required String name,
    String? description,
    required String unit,
    required double price,
    required bool isActive,
  }) async {
    final updated = LaundryService(
      id: id,
      name: name,
      description: description,
      unit: unit,
      price: price,
      isActive: isActive,
    );
    backend.servicesById[id] = updated;
    return updated;
  }

  @override
  Future<LaundryService> toggleServiceStatus({
    required String id,
    required bool isActive,
  }) async {
    final existing = backend.servicesById[id]!;
    final updated = existing.copyWith(isActive: isActive);
    backend.servicesById[id] = updated;
    return updated;
  }
}

class _InMemoryOrderRepository implements OrderRepository {
  _InMemoryOrderRepository(this.backend);

  final _InMemoryBackend backend;

  @override
  Future<List<LaundryService>> fetchActiveServices() async =>
      backend.servicesById.values.where((s) => s.isActive).toList();

  @override
  Future<OrderSubmissionResult> createOrder(CreateOrderRequest request) async {
    final user = backend.currentProfile!;
    final orderId = backend.nextOrderId();
    final items = <OrderItem>[];
    var estimatedTotal = 0.0;

    for (var i = 0; i < request.items.length; i++) {
      final req = request.items[i];
      final svc = backend.servicesById[req.serviceId]!;
      final subtotal = double.parse(
        (svc.price * req.estimatedQty).toStringAsFixed(2),
      );
      estimatedTotal += subtotal;
      items.add(
        OrderItem(
          id: '$orderId-item-${i + 1}',
          orderId: orderId,
          serviceId: svc.id,
          serviceName: svc.name,
          unitPrice: svc.price,
          estimatedQty: req.estimatedQty,
          subtotal: subtotal,
        ),
      );
    }
    estimatedTotal = double.parse(estimatedTotal.toStringAsFixed(2));

    final isDelivery =
        request.deliveryMethod == DeliveryMethod.diantarPetugas;
    final order = Order(
      id: orderId,
      customerId: user.id,
      status: OrderStatus.menungguKonfirmasi,
      deliveryMethod: request.deliveryMethod,
      address: isDelivery ? request.location.normalizedAddress : null,
      latitude: isDelivery ? request.location.latitude : null,
      longitude: isDelivery ? request.location.longitude : null,
      customerNotes: request.customerNotes?.trim().isEmpty == true
          ? null
          : request.customerNotes?.trim(),
      estimatedTotal: estimatedTotal,
      createdAt: DateTime.utc(2026, 12, 18, 10, 0),
    );

    backend.ordersById[orderId] = order;
    backend.itemsByOrderId[orderId] = items;
    backend.paymentsByOrderId[orderId] = Payment(
      id: 'pay-$orderId',
      orderId: orderId,
      amount: estimatedTotal,
      method: PaymentMethod.tunai,
      status: PaymentStatus.belumDibayar,
    );

    return OrderSubmissionResult(order: order, items: items);
  }
}

class _InMemoryCustomerOrderRepository implements CustomerOrderRepository {
  _InMemoryCustomerOrderRepository(this.backend);

  final _InMemoryBackend backend;

  @override
  String? get currentCustomerId => backend.currentUserId;

  @override
  Future<List<CustomerOrderSummary>> fetchCustomerOrders() async {
    final customerId = currentCustomerId;
    if (customerId == null) return const <CustomerOrderSummary>[];

    return backend.ordersById.values
        .where((o) => o.customerId == customerId)
        .map((order) {
          final items = backend.itemsByOrderId[order.id] ?? const <OrderItem>[];
          final payment = backend.paymentsByOrderId[order.id];
          return CustomerOrderSummary(
            order: order,
            itemCount: items.length,
            serviceNames: items.map((e) => e.serviceName).toList(),
            payment: payment == null
                ? null
                : OrderPaymentSummary(
                    id: payment.id,
                    orderId: payment.orderId,
                    amount: payment.amount,
                    method: payment.method.value,
                    status: payment.status.value,
                    confirmedAt: payment.confirmedAt,
                  ),
          );
        })
        .toList();
  }

  @override
  Future<CustomerOrderDetail?> fetchCustomerOrderDetail(String orderId) async {
    final customerId = currentCustomerId;
    final order = backend.ordersById[orderId];
    if (order == null || order.customerId != customerId) {
      return null;
    }
    final items = backend.itemsByOrderId[orderId] ?? const <OrderItem>[];
    final payment = backend.paymentsByOrderId[orderId];
    final proof = backend.proofsByOrderId[orderId];
    return CustomerOrderDetail(
      order: order,
      items: items,
      payment: payment == null
          ? null
          : OrderPaymentSummary(
              id: payment.id,
              orderId: payment.orderId,
              amount: payment.amount,
              method: payment.method.value,
              status: payment.status.value,
              confirmedAt: payment.confirmedAt,
            ),
      handoverProof: proof == null
          ? null
          : HandoverProofSummary(
              id: proof.id,
              orderId: proof.orderId,
              uploadedAt: proof.uploadedAt,
            ),
    );
  }
}

class _InMemoryPetugasOrderRepository implements PetugasOrderRepository {
  _InMemoryPetugasOrderRepository(this.backend);

  final _InMemoryBackend backend;

  @override
  Future<List<PetugasOrderSummary>> fetchOrders() async {
    return backend.ordersById.values.map((order) {
      final profile = backend.profilesById[order.customerId];
      final items = backend.itemsByOrderId[order.id] ?? const <OrderItem>[];
      final payment = backend.paymentsByOrderId[order.id];
      return PetugasOrderSummary(
        order: order,
        customer: profile == null
            ? null
            : PetugasCustomerInfo(
                id: profile.id,
                fullName: profile.fullName,
                phone: profile.phone,
              ),
        itemCount: items.length,
        serviceNames: items.map((e) => e.serviceName).toList(),
        payment: payment == null
            ? null
            : OrderPaymentSummary(
                id: payment.id,
                orderId: payment.orderId,
                amount: payment.amount,
                method: payment.method.value,
                status: payment.status.value,
                confirmedAt: payment.confirmedAt,
              ),
      );
    }).toList();
  }

  @override
  Future<PetugasOrderDetail?> fetchOrderDetail(String orderId) async {
    final order = backend.ordersById[orderId];
    if (order == null) return null;
    final profile = backend.profilesById[order.customerId];
    final items = backend.itemsByOrderId[orderId] ?? const <OrderItem>[];
    final payment = backend.paymentsByOrderId[orderId];
    final proof = backend.proofsByOrderId[orderId];
    return PetugasOrderDetail(
      order: order,
      customer: profile == null
          ? null
          : PetugasCustomerInfo(
              id: profile.id,
              fullName: profile.fullName,
              phone: profile.phone,
            ),
      items: items,
      payment: payment == null
          ? null
          : OrderPaymentSummary(
              id: payment.id,
              orderId: payment.orderId,
              amount: payment.amount,
              method: payment.method.value,
              status: payment.status.value,
              confirmedAt: payment.confirmedAt,
            ),
      handoverProof: proof == null
          ? null
          : HandoverProofSummary(
              id: proof.id,
              orderId: proof.orderId,
              uploadedAt: proof.uploadedAt,
            ),
    );
  }

  @override
  Future<PetugasOrderDetail> acceptOrder(String orderId) async {
    final order = backend.ordersById[orderId]!;
    backend.ordersById[orderId] = order.copyWith(
      status: OrderStatus.dikonfirmasi,
      confirmedBy: backend.currentUserId,
    );
    return (await fetchOrderDetail(orderId))!;
  }

  @override
  Future<PetugasOrderDetail> rejectOrder({
    required String orderId,
    required String reason,
  }) async {
    final order = backend.ordersById[orderId]!;
    backend.ordersById[orderId] = order.copyWith(
      status: OrderStatus.ditolak,
      confirmedBy: backend.currentUserId,
      rejectionReason: reason,
    );
    return (await fetchOrderDetail(orderId))!;
  }

  @override
  Future<PetugasOrderDetail> updateStaffNotes({
    required String orderId,
    String? staffNotes,
  }) async {
    final order = backend.ordersById[orderId]!;
    backend.ordersById[orderId] = order.copyWith(
      staffNotes: staffNotes,
      clearStaffNotes: staffNotes == null || staffNotes.trim().isEmpty,
    );
    return (await fetchOrderDetail(orderId))!;
  }

  @override
  Future<PetugasOrderDetail> updateActualQuantities({
    required String orderId,
    required Map<String, double> actualQuantitiesByItemId,
  }) async {
    final existingItems = backend.itemsByOrderId[orderId]!;
    final updatedItems = <OrderItem>[];
    var finalTotal = 0.0;

    for (final item in existingItems) {
      final qty = actualQuantitiesByItemId[item.id] ?? item.actualQty;
      final subtotal = double.parse(
        (item.unitPrice * (qty ?? item.estimatedQty)).toStringAsFixed(2),
      );
      finalTotal += subtotal;
      updatedItems.add(
        OrderItem(
          id: item.id,
          orderId: item.orderId,
          serviceId: item.serviceId,
          serviceName: item.serviceName,
          unitPrice: item.unitPrice,
          estimatedQty: item.estimatedQty,
          actualQty: qty,
          subtotal: subtotal,
        ),
      );
    }
    finalTotal = double.parse(finalTotal.toStringAsFixed(2));
    backend.itemsByOrderId[orderId] = updatedItems;

    final order = backend.ordersById[orderId]!;
    backend.ordersById[orderId] = order.copyWith(finalTotal: finalTotal);

    final payment = backend.paymentsByOrderId[orderId]!;
    if (!payment.isPaid) {
      backend.paymentsByOrderId[orderId] = payment.copyWith(amount: finalTotal);
    }
    return (await fetchOrderDetail(orderId))!;
  }

  @override
  Future<PetugasOrderDetail> advanceOrderStatus({
    required String orderId,
    required OrderStatus expectedCurrentStatus,
    required OrderStatus nextStatus,
  }) async {
    final detail = (await fetchOrderDetail(orderId))!;
    if (nextStatus == OrderStatus.selesai) {
      if (!detail.hasHandoverProof) {
        throw const PetugasOrderFailureException(
          'Bukti penyerahan wajib tersedia sebelum menyelesaikan pesanan.',
        );
      }
      if (!detail.isPaymentConfirmed) {
        throw const PetugasOrderFailureException(
          'Pembayaran tunai wajib Sudah Dibayar sebelum menyelesaikan pesanan.',
        );
      }
    }
    backend.ordersById[orderId] = detail.order.copyWith(status: nextStatus);
    return (await fetchOrderDetail(orderId))!;
  }
}

class _InMemoryPaymentRepository implements PaymentRepository {
  _InMemoryPaymentRepository(this.backend);

  final _InMemoryBackend backend;

  @override
  Future<Payment?> fetchPaymentByOrderId(String orderId) async =>
      backend.paymentsByOrderId[orderId];

  @override
  Future<PaymentStatus> fetchPaymentStatus(String orderId) async =>
      backend.paymentsByOrderId[orderId]?.status ?? PaymentStatus.belumDibayar;

  @override
  Future<Payment> confirmCashPayment(String orderId) async {
    final payment = backend.paymentsByOrderId[orderId]!;
    if (payment.isPaid) {
      throw const PaymentFailureException(
        'Pembayaran sudah dikonfirmasi sebelumnya.',
      );
    }
    final confirmed = payment.copyWith(
      status: PaymentStatus.sudahDibayar,
      confirmedBy: backend.currentUserId,
      confirmedAt: DateTime.utc(2026, 12, 18, 12, 30),
    );
    backend.paymentsByOrderId[orderId] = confirmed;
    return confirmed;
  }
}

class _InMemoryStorageRepository implements StorageRepository {
  _InMemoryStorageRepository(this.backend);

  final _InMemoryBackend backend;

  @override
  String buildStoragePath({
    required String orderId,
    required String mimeType,
    int? timestampMs,
  }) => '$orderId/${timestampMs ?? 1734500000000}_proof.png';

  @override
  Future<ImagePickResult> pickImageFromCamera() async => ImagePickResult(
    status: ImagePickStatus.picked,
    image: PickedImageFile(
      fileName: 'proof.png',
      mimeType: 'image/png',
      bytes: _testPngBytes,
      source: ImageSource.camera,
    ),
  );

  @override
  Future<ImagePickResult> pickImageFromGallery() => pickImageFromCamera();

  @override
  Future<ImagePickResult?> retrieveLostImage() async => null;

  @override
  Future<HandoverProof?> fetchHandoverProof(String orderId) async {
    final caller = backend.currentProfile;
    final order = backend.ordersById[orderId];
    if (caller != null &&
        caller.role == UserRole.customer &&
        order != null &&
        order.customerId != caller.id) {
      throw const StorageFailureException(
        'Akses ditolak.',
        isPermissionDenied: true,
      );
    }
    return backend.proofsByOrderId[orderId];
  }

  @override
  Future<HandoverProof> uploadHandoverProof({
    required String orderId,
    required PickedImageFile image,
    String? targetStoragePath,
    bool storageAlreadyUploaded = false,
  }) async {
    final path =
        targetStoragePath ??
        buildStoragePath(orderId: orderId, mimeType: 'image/png');
    final proof = HandoverProof(
      id: 'proof-$orderId',
      orderId: orderId,
      uploadedBy: backend.currentUserId ?? 'petugas-1',
      storagePath: path,
      uploadedAt: DateTime.utc(2026, 12, 18, 12, 45),
    );
    backend.proofsByOrderId[orderId] = proof;
    return proof;
  }

  @override
  Future<SignedUrlResult> createSignedUrl(
    String storagePath, {
    int expiresInSeconds = StorageValidation.defaultSignedUrlExpirySeconds,
  }) async {
    return SignedUrlResult(
      url: 'https://storage.example.supabase.co/sign/$storagePath?token=ok',
      expiresAt: DateTime.now().add(Duration(seconds: expiresInSeconds)),
    );
  }
}

class _InMemoryAdminReportRepository implements AdminReportRepository {
  _InMemoryAdminReportRepository(this.backend);

  final _InMemoryBackend backend;

  @override
  Future<AdminDashboardSummary> fetchDashboardSummary() async {
    final counts = <OrderStatus, int>{
      for (final status in OrderStatus.values) status: 0,
    };
    var paidCount = 0;
    var paidCents = 0;
    var unpaidCount = 0;
    var unpaidCents = 0;

    for (final order in backend.ordersById.values) {
      counts[order.status] = (counts[order.status] ?? 0) + 1;
      final payment = backend.paymentsByOrderId[order.id];
      if (payment != null) {
        if (payment.isPaid) {
          paidCount++;
          paidCents += payment.amountInCents;
        } else {
          unpaidCount++;
          unpaidCents += payment.amountInCents;
        }
      }
    }

    return AdminDashboardSummary(
      statusCounts: Map<OrderStatus, int>.unmodifiable(counts),
      totalOrders: backend.ordersById.length,
      paidCount: paidCount,
      paidTotalAmount: paidCents / 100.0,
      unpaidCount: unpaidCount,
      unpaidTotalAmount: unpaidCents / 100.0,
    );
  }

  @override
  Future<List<AdminOrderSummary>> fetchAllOrders() async {
    return backend.ordersById.values.map((order) {
      final profile = backend.profilesById[order.customerId];
      final items = backend.itemsByOrderId[order.id] ?? const <OrderItem>[];
      final payment = backend.paymentsByOrderId[order.id];
      return AdminOrderSummary(
        order: order,
        customer: profile == null
            ? null
            : AdminCustomerInfo(
                id: profile.id,
                fullName: profile.fullName,
                email: profile.email,
                phone: profile.phone,
              ),
        itemCount: items.length,
        serviceNames: items.map((e) => e.serviceName).toList(),
        payment: payment,
      );
    }).toList();
  }

  @override
  Future<AdminOrderDetail?> fetchOrderDetail(String orderId) async {
    final order = backend.ordersById[orderId];
    if (order == null) return null;
    final profile = backend.profilesById[order.customerId];
    final items = backend.itemsByOrderId[orderId] ?? const <OrderItem>[];
    final payment = backend.paymentsByOrderId[orderId];
    final proof = backend.proofsByOrderId[orderId];
    return AdminOrderDetail(
      order: order,
      customer: profile == null
          ? null
          : AdminCustomerInfo(
              id: profile.id,
              fullName: profile.fullName,
              email: profile.email,
              phone: profile.phone,
            ),
      items: items,
      payment: payment,
      handoverProof: proof,
    );
  }

  @override
  Future<SignedUrlResult> createHandoverProofSignedUrl(
    String storagePath,
  ) async {
    final trimmedPath = storagePath.trim();
    if (trimmedPath.isEmpty) {
      throw const AdminReportFailureException(
        'Path foto bukti penyerahan tidak valid.',
      );
    }
    return SignedUrlResult(
      url: 'https://storage.example.supabase.co/sign/$trimmedPath?token=test-admin',
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
  }

  @override
  Future<void> deleteEmptyOrder(String orderId) async {
    backend.ordersById.remove(orderId);
    backend.paymentsByOrderId.remove(orderId);
  }
}

class _InMemoryUserManagementRepository implements UserManagementRepository {
  _InMemoryUserManagementRepository(this.backend);

  final _InMemoryBackend backend;

  @override
  Future<List<UserProfile>> fetchManagedUsers() async => backend
      .profilesById
      .values
      .where((u) => u.role != UserRole.admin)
      .toList();

  @override
  Future<UserProfile?> fetchUserById(String userId) async =>
      backend.profilesById[userId];

  @override
  Future<UserProfile> createPetugasAccount({
    required String fullName,
    required String email,
    String? phone,
    required String password,
  }) async {
    final created = UserProfile(
      id: 'petugas-new-${backend.profilesById.length + 1}',
      email: email,
      fullName: fullName,
      phone: phone,
      role: UserRole.petugas,
      isActive: true,
    );
    backend.profilesById[created.id] = created;
    return created;
  }

  @override
  Future<UserProfile> updateUserProfile({
    required String userId,
    required String fullName,
    String? phone,
    required UserRole role,
  }) async {
    final updated = backend.profilesById[userId]!.copyWith(
      fullName: fullName,
      phone: phone,
      role: role,
    );
    backend.profilesById[userId] = updated;
    return updated;
  }

  @override
  Future<UserProfile> setUserActiveStatus({
    required String userId,
    required bool isActive,
  }) async {
    final updated = backend.profilesById[userId]!.copyWith(isActive: isActive);
    backend.profilesById[userId] = updated;
    return updated;
  }
}

class _FakeLocationRepository implements LocationRepository {
  @override
  Future<LocationPermissionStatus> checkPermission() async =>
      LocationPermissionStatus.granted;

  @override
  Future<LocationFetchResult> getCurrentLocation() async =>
      const LocationFetchResult(
        status: LocationFetchOutcomeStatus.success,
        isServiceEnabled: true,
        permissionStatus: LocationPermissionStatus.granted,
        coordinates: LocationCoordinates(
          latitude: -8.65,
          longitude: 115.216667,
        ),
      );

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<void> openExternalMaps(LocationPoint location) async {}

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<LocationPermissionStatus> requestPermission() async =>
      LocationPermissionStatus.granted;
}

Future<Widget> _buildIntegratedApp(_InMemoryBackend backend) async {
  final authRepo = _InMemoryAuthRepository(backend);
  final connectivityProvider = ConnectivityProvider(
    autoInitialize: false,
    checkConnectivity: () async => const <ConnectivityResult>[
      ConnectivityResult.wifi,
    ],
    onConnectivityChanged: () => const Stream.empty(),
  );
  await connectivityProvider.initialize();

  final authProvider = AuthProvider(
    authRepository: authRepo,
    profileRepository: _InMemoryProfileRepository(backend),
  );

  addTearDown(authRepo.close);
  addTearDown(connectivityProvider.dispose);
  addTearDown(authProvider.dispose);

  return LaundryTrackApp(
    supabaseInitialized: true,
    connectivityProvider: connectivityProvider,
    authProvider: authProvider,
    serviceProvider: ServiceProvider(
      serviceRepository: _InMemoryServiceRepository(backend),
    ),
    customerOrderProvider: CustomerOrderProvider(
      repository: _InMemoryCustomerOrderRepository(backend),
    ),
    userManagementProvider: UserManagementProvider(
      userManagementRepository: _InMemoryUserManagementRepository(backend),
    ),
    locationProvider: LocationProvider(
      locationRepository: _FakeLocationRepository(),
    ),
    orderDraftProvider: OrderDraftProvider(
      orderRepository: _InMemoryOrderRepository(backend),
    ),
    petugasOrderProvider: PetugasOrderProvider(
      repository: _InMemoryPetugasOrderRepository(backend),
    ),
    paymentProvider: PaymentProvider(
      repository: _InMemoryPaymentRepository(backend),
    ),
    handoverProofProvider: HandoverProofProvider(
      storageRepository: _InMemoryStorageRepository(backend),
    ),
    adminDashboardProvider: AdminDashboardProvider(
      repository: _InMemoryAdminReportRepository(backend),
    ),
  );
}

void main() {
  group('T03 — Integrasi Penuh Lintas Modul', () {
    testWidgets(
      'Alur utuh Customer -> Petugas -> Admin & pembersihan state saat logout/ganti akun',
      (WidgetTester tester) async {
        await HttpOverrides.runZoned(
          () async {
            final backend = _InMemoryBackend();
            final app = await _buildIntegratedApp(backend);

            Future<void> pumpAndSettleWithMedia() async {
              // Jalankan dua frame awal beserta runAsync agar post-frame
              // callback, load metadata bukti, dan ImageChunkEvent sempat
              // diproses sebelum kondisi selesai diperiksa.
              await tester.pump(const Duration(milliseconds: 50));
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 20)),
              );
              await tester.pump(const Duration(milliseconds: 50));

              for (var i = 0; i < 60; i++) {
                final hasSpinner = find
                    .byType(CircularProgressIndicator)
                    .evaluate()
                    .isNotEmpty;
                final hasUndecodedNetworkImage = find
                    .byType(Image)
                    .evaluate()
                    .any((element) {
                      final widget = element.widget;
                      if (widget is! Image || widget.image is! NetworkImage) {
                        return false;
                      }
                      final rawImages = find
                          .descendant(
                            of: find.byElementPredicate(
                              (candidate) => identical(candidate, element),
                            ),
                            matching: find.byType(RawImage),
                          )
                          .evaluate();
                      if (rawImages.isEmpty) return true;
                      return (rawImages.first.widget as RawImage).image == null;
                    });

                if (!hasSpinner &&
                    !hasUndecodedNetworkImage &&
                    !tester.binding.hasScheduledFrame) {
                  break;
                }

                await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 20)),
                );
                await tester.pump(const Duration(milliseconds: 50));
              }

              // Hindari memanggil pumpAndSettle jika indikator loading berulang
              // masih aktif di widget tree.
              if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
                await tester.pumpAndSettle();
              }
            }

            Future<void> scrollIntoView(Finder finder, {double dy = 220}) async {
              if (finder.evaluate().isEmpty) {
                final scrollable = find
                    .descendant(
                      of: find.byType(ListView),
                      matching: find.byType(Scrollable),
                    )
                    .first;
                await tester.scrollUntilVisible(
                  finder,
                  dy,
                  scrollable: scrollable,
                );
              }
              await tester.ensureVisible(finder);
              await pumpAndSettleWithMedia();
              await Scrollable.ensureVisible(
                tester.element(finder),
                alignment: 0.4,
              );
              await pumpAndSettleWithMedia();
            }

            Future<void> waitForSnackBarToDismiss() async {
              await tester.pump(const Duration(seconds: 5));
              await pumpAndSettleWithMedia();
            }

            Future<void> pumpLoginScreenFrames() async {
              for (var i = 0; i < 12; i++) {
                await tester.pump(const Duration(milliseconds: 100));
              }
            }

            await tester.pumpWidget(app);
            await pumpLoginScreenFrames();

            // 1. Login sebagai Customer A
            expect(find.byType(LoginScreen), findsOneWidget);
            await tester.enterText(
              find.byType(TextFormField).at(0),
              'cust.a@laundrytrack.id',
            );
            await tester.enterText(
              find.byType(TextFormField).at(1),
              'secret123',
            );
            await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
            await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
            await tester.pumpAndSettle();

            expect(find.byType(CustomerHomeScreen), findsOneWidget);
            expect(find.text('Cuci Setrika'), findsOneWidget);
            expect(find.text('Layanan Nonaktif'), findsNothing);

            // 2. Customer A membuka Riwayat Pesanan dari CustomerHomeScreen (kosong),
            //    lalu membuat pesanan dari sana.
            await tester.tap(
              find.widgetWithText(OutlinedButton, 'Riwayat Pesanan'),
            );
            await tester.pumpAndSettle();
            expect(find.byType(CustomerOrdersScreen), findsOneWidget);
            expect(find.text('Belum Ada Pesanan'), findsOneWidget);

            await tester.tap(find.widgetWithText(FilledButton, 'Buat Pesanan'));
            await tester.pumpAndSettle();
            expect(find.byType(CreateOrderScreen), findsOneWidget);

            await tester.tap(find.text('Tambah').first);
            await tester.pumpAndSettle();
            await scrollIntoView(find.text('Kirim Pesanan'));
            await tester.tap(find.text('Kirim Pesanan'));
            await tester.pumpAndSettle();
            await waitForSnackBarToDismiss();

            expect(find.text('Pesanan Berhasil Dikirim'), findsOneWidget);
            final createdOrderId = backend.ordersById.keys.single;

            // Buka detail pesanan yang baru dibuat
            await scrollIntoView(find.text('Lihat Detail Pesanan'));
            await tester.tap(find.text('Lihat Detail Pesanan'));
            await tester.pumpAndSettle();
            expect(find.byType(CustomerOrderDetailScreen), findsOneWidget);
            expect(find.text(createdOrderId), findsOneWidget);
            await scrollIntoView(find.byType(PaymentStatusSection));
            expect(find.text('Belum Dibayar'), findsOneWidget);
            expect(find.text('Konfirmasi Pembayaran Tunai'), findsNothing);

            // Kembali ke Riwayat Pesanan -> daftar langsung ter-refresh
            await tester.pageBack();
            await tester.pumpAndSettle();
            expect(find.byType(CustomerOrdersScreen), findsOneWidget);
            expect(find.text('Belum Ada Pesanan'), findsNothing);

            // Logout Customer A
            await tester.tap(find.byIcon(Icons.logout_rounded));
            await pumpLoginScreenFrames();
            expect(find.byType(LoginScreen), findsOneWidget);

            // 3. Login sebagai Customer B -> pastikan data pesanan Customer A TIDAK bocor!
            await tester.enterText(
              find.byType(TextFormField).at(0),
              'cust.b@laundrytrack.id',
            );
            await tester.enterText(
              find.byType(TextFormField).at(1),
              'secret123',
            );
            await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
            await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
            await tester.pumpAndSettle();

            expect(find.byType(CustomerHomeScreen), findsOneWidget);
            await tester.tap(
              find.descendant(
                of: find.byType(AppBar),
                matching: find.byTooltip('Riwayat Pesanan'),
              ),
            );
            await tester.pumpAndSettle();
            expect(find.byType(CustomerOrdersScreen), findsOneWidget);
            expect(find.text('Belum Ada Pesanan'), findsOneWidget);

            await tester.tap(find.byIcon(Icons.logout_rounded));
            await pumpLoginScreenFrames();

            // 4. Login sebagai Petugas -> proses pesanan Customer A sampai Selesai
            await tester.enterText(
              find.byType(TextFormField).at(0),
              'petugas@laundrytrack.id',
            );
            await tester.enterText(
              find.byType(TextFormField).at(1),
              'secret123',
            );
            await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
            await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
            await tester.pumpAndSettle();

            expect(find.byType(PetugasOrdersScreen), findsOneWidget);
            await scrollIntoView(find.text('Sinta Customer'));
            await tester.tap(find.text('Sinta Customer'));
            await tester.pumpAndSettle();
            expect(find.byType(PetugasOrderDetailScreen), findsOneWidget);

            // Terima pesanan
            await scrollIntoView(find.text('Terima Pesanan'));
            await tester.tap(find.text('Terima Pesanan'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Ya, Terima'));
            await tester.pumpAndSettle();

            // Majukan status hingga Diserahkan
            for (final actionText in <String>[
              'Tandai Menunggu Diantar ke Laundry',
              'Tandai Diterima Laundry',
              'Mulai Proses Laundry',
              'Tandai Siap Diambil',
              'Tandai Diserahkan',
            ]) {
              await scrollIntoView(find.text(actionText), dy: -220);
              await tester.tap(find.text(actionText));
              await tester.pumpAndSettle();
              await tester.tap(
                find.descendant(
                  of: find.byType(AlertDialog),
                  matching: find.widgetWithText(FilledButton, actionText),
                ),
              );
              await tester.pumpAndSettle();
            }

            // Konfirmasi pembayaran tunai (T10)
            final confirmPaymentButton = find.widgetWithText(
              FilledButton,
              'Konfirmasi Pembayaran Tunai',
            );
            await scrollIntoView(confirmPaymentButton);
            await tester.tap(confirmPaymentButton);
            await tester.pumpAndSettle();
            await tester.tap(find.widgetWithText(FilledButton, 'Ya, Konfirmasi'));
            await tester.pumpAndSettle();
            await waitForSnackBarToDismiss();

            // Unggah bukti penyerahan foto (T14)
            final takePhotoButton = find.widgetWithText(
              FilledButton,
              'Ambil Foto',
            );
            await scrollIntoView(takePhotoButton);
            await tester.tap(takePhotoButton);
            await tester.pumpAndSettle();

            final uploadProofButton = find.widgetWithText(
              FilledButton,
              'Unggah Bukti',
            );
            await scrollIntoView(uploadProofButton);
            await tester.tap(uploadProofButton);
            await pumpAndSettleWithMedia();
            expect(find.byType(CircularProgressIndicator), findsNothing);
            expect(find.text('Bukti Penyerahan Tersimpan'), findsOneWidget);
            final uploadedProofImage = find.descendant(
              of: find.byType(HandoverProofUploadSection),
              matching: find.byType(Image),
            );
            expect(uploadedProofImage, findsOneWidget);
            final uploadedRawImage = tester.widget<RawImage>(
              find.descendant(
                of: uploadedProofImage,
                matching: find.byType(RawImage),
              ),
            );
            expect(uploadedRawImage.image, isNotNull);
            await waitForSnackBarToDismiss();

            // Selesaikan pesanan
            final completeOrderButton = find.widgetWithText(
              FilledButton,
              'Selesaikan Pesanan',
            );
            await scrollIntoView(completeOrderButton, dy: -220);
            await tester.tap(completeOrderButton);
            await pumpAndSettleWithMedia();
            await tester.tap(
              find.descendant(
                of: find.byType(AlertDialog),
                matching: find.widgetWithText(
                  FilledButton,
                  'Selesaikan Pesanan',
                ),
              ),
            );
            await pumpAndSettleWithMedia();
            expect(
              backend.ordersById[createdOrderId]!.status,
              OrderStatus.selesai,
            );

            await tester.pageBack();
            await tester.pumpAndSettle();
            await tester.tap(find.byIcon(Icons.logout_rounded));
            await pumpLoginScreenFrames();

            // 5. Login kembali sebagai Customer A -> cek status Selesai, Sudah Dibayar, & Bukti Foto
            await tester.enterText(
              find.byType(TextFormField).at(0),
              'cust.a@laundrytrack.id',
            );
            await tester.enterText(
              find.byType(TextFormField).at(1),
              'secret123',
            );
            await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
            await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
            await tester.pumpAndSettle();
            await tester.tap(
              find.widgetWithText(OutlinedButton, 'Riwayat Pesanan'),
            );
            await tester.pumpAndSettle();
            await scrollIntoView(find.textContaining('Cuci Setrika'));
            await tester.tap(find.textContaining('Cuci Setrika'));
            await tester.pumpAndSettle();

            await scrollIntoView(find.byType(PaymentStatusSection));
            expect(find.text('Sudah Dibayar'), findsOneWidget);
            expect(find.text('Konfirmasi Pembayaran Tunai'), findsNothing);
            await scrollIntoView(find.byType(HandoverProofViewer));
            await pumpAndSettleWithMedia();
            expect(find.byType(CircularProgressIndicator), findsNothing);
            final customerProofImage = find.descendant(
              of: find.byType(HandoverProofViewer),
              matching: find.byType(Image),
            );
            expect(customerProofImage, findsOneWidget);

            await tester.pageBack();
            await tester.pumpAndSettle();
            await tester.tap(find.byIcon(Icons.logout_rounded));
            await pumpLoginScreenFrames();

            // 6. Login sebagai Admin -> Dashboard, Layanan, Pengguna, & Pemantauan Pesanan
            await tester.enterText(
              find.byType(TextFormField).at(0),
              'admin@laundrytrack.id',
            );
            await tester.enterText(
              find.byType(TextFormField).at(1),
              'secret123',
            );
            await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
            await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
            await tester.pumpAndSettle();

            expect(find.byType(AdminDashboardScreen), findsOneWidget);
            expect(find.text('Total 1 pesanan tercatat di sistem.'), findsOneWidget);

            await scrollIntoView(find.text('Kelola Layanan'));
            await tester.tap(find.text('Kelola Layanan'));
            await tester.pumpAndSettle();
            expect(find.byType(AdminServicesScreen), findsOneWidget);
            await tester.pageBack();
            await tester.pumpAndSettle();

            await scrollIntoView(find.text('Kelola Akun'));
            await tester.tap(find.text('Kelola Akun'));
            await tester.pumpAndSettle();
            expect(find.byType(AdminUsersScreen), findsOneWidget);
            await tester.pageBack();
            await tester.pumpAndSettle();

            await scrollIntoView(find.text('Pantau Semua Pesanan'));
            await tester.tap(find.text('Pantau Semua Pesanan'));
            await tester.pumpAndSettle();
            expect(find.byType(AdminOrdersScreen), findsOneWidget);
            await scrollIntoView(find.text('Sinta Customer'));
            expect(find.text('Sinta Customer'), findsOneWidget);
          },
          createHttpClient: (_) => _TestHttpClient(_testPngBytes),
        );
      },
    );

    test('AppRouter menormalisasi prefix route dan menolak akses lintas role', () async {
      final backend = _InMemoryBackend();
      final authRepo = _InMemoryAuthRepository(backend);
      addTearDown(authRepo.close);

      backend.currentUserId = 'cust-a';
      final customerAuth = AuthProvider(
        authRepository: authRepo,
        profileRepository: _InMemoryProfileRepository(backend),
      );
      await customerAuth.initialize();
      addTearDown(customerAuth.dispose);

      expect(AppRoutes.normalize('/customer/'), AppRoutes.customerHome);
      expect(AppRoutes.normalize('/customer/orders/'), AppRoutes.customerOrders);
      expect(AppRoutes.normalize('/petugas/'), AppRoutes.petugasOrders);
      expect(AppRoutes.normalize('/admin/'), AppRoutes.adminDashboard);

      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.petugasOrders,
          auth: customerAuth,
        ),
        AppRoutes.customerHome,
      );
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.adminDashboard,
          auth: customerAuth,
        ),
        AppRoutes.customerHome,
      );
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.customerOrders,
          auth: customerAuth,
        ),
        AppRoutes.customerOrders,
      );

      // Logout / external signOut mengarahkan ulang ke /login
      authRepo.emitExternalSignOut();
      await Future<void>.delayed(Duration.zero);
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.customerOrders,
          auth: customerAuth,
        ),
        AppRoutes.login,
      );
    });
  });
}

class _TestHttpClient implements HttpClient {
  _TestHttpClient(this._bytes);

  final Uint8List _bytes;

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _TestHttpClientRequest(_bytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestHttpClientRequest implements HttpClientRequest {
  _TestHttpClientRequest(this._bytes);

  final Uint8List _bytes;
  final HttpHeaders _headers = _TestHttpHeaders();

  @override
  HttpHeaders get headers => _headers;

  @override
  Future<HttpClientResponse> close() async => _TestHttpClientResponse(_bytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _TestHttpClientResponse(this._bytes);

  final Uint8List _bytes;

  @override
  int get statusCode => HttpStatus.ok;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_bytes).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
