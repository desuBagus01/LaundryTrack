import 'dart:async';

import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Exception saat Petugas mengelola pesanan laundry melalui Supabase.
class PetugasOrderFailureException implements Exception {
  const PetugasOrderFailureException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Informasi profil Customer (read-only) untuk kebutuhan operasional Petugas.
class PetugasCustomerInfo {
  const PetugasCustomerInfo({
    required this.id,
    required this.fullName,
    this.phone,
  });

  final String id;
  final String fullName;
  final String? phone;

  factory PetugasCustomerInfo.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final fullName = (json['full_name'] as String?)?.trim() ?? '';
    final rawPhone = (json['phone'] as String?)?.trim();

    if (id.isEmpty) {
      throw const FormatException('Data profil Customer tidak memiliki ID.');
    }

    return PetugasCustomerInfo(
      id: id,
      fullName: fullName.isNotEmpty ? fullName : 'Customer',
      phone: (rawPhone != null && rawPhone.isNotEmpty) ? rawPhone : null,
    );
  }
}

/// Ringkasan satu item antrean pesanan pada halaman [PetugasOrdersScreen].
class PetugasOrderSummary {
  const PetugasOrderSummary({
    required this.order,
    this.customer,
    required this.itemCount,
    required this.serviceNames,
    this.payment,
  });

  final Order order;
  final PetugasCustomerInfo? customer;
  final int itemCount;
  final List<String> serviceNames;
  final OrderPaymentSummary? payment;

  double get displayTotal => order.finalTotal ?? order.estimatedTotal;
  bool get hasFinalTotal => order.finalTotal != null;
}

/// Detail lengkap pesanan untuk kebutuhan operasional Petugas pada
/// [PetugasOrderDetailScreen].
class PetugasOrderDetail {
  const PetugasOrderDetail({
    required this.order,
    this.customer,
    required this.items,
    this.payment,
    this.handoverProof,
  });

  final Order order;
  final PetugasCustomerInfo? customer;
  final List<OrderItem> items;
  final OrderPaymentSummary? payment;
  final HandoverProofSummary? handoverProof;

  double get effectiveTotal => order.finalTotal ?? order.estimatedTotal;
  bool get hasFinalTotal => order.finalTotal != null;
  bool get isPaymentConfirmed => payment?.isPaid ?? false;
  bool get hasHandoverProof => handoverProof != null;

  /// Menilai apakah penimbangan `actual_qty` masih boleh dilakukan sesuai
  /// alur bisnis PRD dan trigger `guard_order_item_update()` di database.
  bool get canEditActualQuantities =>
      !isPaymentConfirmed &&
      order.status != OrderStatus.menungguKonfirmasi &&
      order.status != OrderStatus.dalamPengantaran &&
      order.status != OrderStatus.diserahkan &&
      order.status != OrderStatus.selesai &&
      order.status != OrderStatus.ditolak;

  bool get canEditStaffNotes =>
      order.status != OrderStatus.selesai &&
      order.status != OrderStatus.ditolak;

  bool get canConfirmOrReject =>
      order.status == OrderStatus.menungguKonfirmasi;

  /// Mengembalikan status lanjutan yang sah (selain aksi terima/tolak awal),
  /// atau `null` apabila status sudah terminal atau belum dikonfirmasi.
  OrderStatus? get nextOperationalStatus {
    if (order.status == OrderStatus.menungguKonfirmasi) {
      return null;
    }
    return OrderStatusStateMachine.nextStatusFor(
      order.status,
      order.deliveryMethod,
    );
  }

  /// Syarat penyelesaian pesanan (`Selesai`) sesuai trigger `guard_order_update()`:
  /// wajib memiliki bukti penyerahan (`handover_proofs`) DAN pembayaran lunas
  /// (`Sudah Dibayar`).
  bool get canCompleteOrder =>
      order.status == OrderStatus.diserahkan &&
      hasHandoverProof &&
      isPaymentConfirmed;
}

/// Helper aturan state machine status pesanan yang diselaraskan persis dengan
/// trigger PostgreSQL `guard_order_update()` pada `supabase/migrations/001_init.sql`.
class OrderStatusStateMachine {
  const OrderStatusStateMachine._();

  /// Mengembalikan status berikutnya dalam alur normal, atau `null` untuk
  /// status terminal (`Selesai`, `Ditolak`).
  static OrderStatus? nextStatusFor(
    OrderStatus currentStatus,
    DeliveryMethod deliveryMethod,
  ) {
    switch (currentStatus) {
      case OrderStatus.menungguKonfirmasi:
        return OrderStatus.dikonfirmasi;
      case OrderStatus.dikonfirmasi:
        return OrderStatus.menungguDiantarKeLaundry;
      case OrderStatus.menungguDiantarKeLaundry:
        return OrderStatus.diterimaLaundry;
      case OrderStatus.diterimaLaundry:
        return OrderStatus.sedangDiproses;
      case OrderStatus.sedangDiproses:
        return OrderStatus.siapDiambilAtauDiantar;
      case OrderStatus.siapDiambilAtauDiantar:
        return deliveryMethod == DeliveryMethod.diantarPetugas
            ? OrderStatus.dalamPengantaran
            : OrderStatus.diserahkan;
      case OrderStatus.dalamPengantaran:
        return deliveryMethod == DeliveryMethod.diantarPetugas
            ? OrderStatus.diserahkan
            : null;
      case OrderStatus.diserahkan:
        return OrderStatus.selesai;
      case OrderStatus.selesai:
      case OrderStatus.ditolak:
        return null;
    }
  }

  /// Memeriksa apakah transisi [from] → [to] sah untuk [deliveryMethod].
  static bool canTransition({
    required OrderStatus from,
    required OrderStatus to,
    required DeliveryMethod deliveryMethod,
  }) {
    if (from == OrderStatus.menungguKonfirmasi && to == OrderStatus.ditolak) {
      return true;
    }
    return nextStatusFor(from, deliveryMethod) == to;
  }

  /// Label tombol aksi ramah Petugas untuk transisi menuju [nextStatus].
  static String actionLabelForNextStatus(
    OrderStatus nextStatus,
    DeliveryMethod deliveryMethod,
  ) {
    switch (nextStatus) {
      case OrderStatus.dikonfirmasi:
        return 'Terima Pesanan';
      case OrderStatus.menungguDiantarKeLaundry:
        return 'Tandai Menunggu Diantar ke Laundry';
      case OrderStatus.diterimaLaundry:
        return 'Tandai Diterima Laundry';
      case OrderStatus.sedangDiproses:
        return 'Mulai Proses Laundry';
      case OrderStatus.siapDiambilAtauDiantar:
        return deliveryMethod == DeliveryMethod.ambilSendiri
            ? 'Tandai Siap Diambil'
            : 'Tandai Siap Diantar';
      case OrderStatus.dalamPengantaran:
        return 'Mulai Pengantaran';
      case OrderStatus.diserahkan:
        return 'Tandai Diserahkan';
      case OrderStatus.selesai:
        return 'Selesaikan Pesanan';
      case OrderStatus.menungguKonfirmasi:
      case OrderStatus.ditolak:
        return nextStatus.value;
    }
  }
}

/// Kontrak repository operasional pesanan untuk role Petugas Laundry sesuai
/// arsitektur Screen → Provider → Repository → Supabase.
abstract class PetugasOrderRepository {
  Future<List<PetugasOrderSummary>> fetchOrders();

  Future<PetugasOrderDetail?> fetchOrderDetail(String orderId);

  Future<PetugasOrderDetail> acceptOrder(String orderId);

  Future<PetugasOrderDetail> rejectOrder({
    required String orderId,
    required String reason,
  });

  Future<PetugasOrderDetail> updateStaffNotes({
    required String orderId,
    String? staffNotes,
  });

  Future<PetugasOrderDetail> updateActualQuantities({
    required String orderId,
    required Map<String, double> actualQuantitiesByItemId,
  });

  Future<PetugasOrderDetail> advanceOrderStatus({
    required String orderId,
    required OrderStatus expectedCurrentStatus,
    required OrderStatus nextStatus,
  });
}

/// Implementasi [PetugasOrderRepository] menggunakan `supabase_flutter`.
class SupabasePetugasOrderRepository implements PetugasOrderRepository {
  SupabasePetugasOrderRepository({
    this._client,
    this._requestTimeout = const Duration(seconds: 20),
  });

  final SupabaseClient? _client;
  final Duration _requestTimeout;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const String _orderColumns =
      'id, customer_id, confirmed_by, status, delivery_method, address, '
      'latitude, longitude, customer_notes, staff_notes, rejection_reason, '
      'estimated_total, final_total, created_at, updated_at';

  static const String _orderSummarySelect =
      '$_orderColumns, '
      'order_items(id, service_name), '
      'payments(id, order_id, amount, method, status, confirmed_at)';

  static const String _orderItemColumns =
      'id, order_id, service_id, service_name, unit_price, estimated_qty, '
      'actual_qty, subtotal, created_at, updated_at';

  static const String _paymentColumns =
      'id, order_id, amount, method, status, confirmed_at';

  static const String _handoverProofMetaColumns = 'id, order_id, uploaded_at';

  static const String _customerProfileColumns = 'id, full_name, phone';

  void _ensureAuthenticatedSession() {
    final currentUser =
        _supabase.auth.currentSession?.user ?? _supabase.auth.currentUser;
    if (currentUser == null) {
      throw const PetugasOrderFailureException(
        'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }
  }

  @override
  Future<List<PetugasOrderSummary>> fetchOrders() async {
    _ensureAuthenticatedSession();

    return _execute(
      () async {
        final rows = await _supabase
            .from('orders')
            .select(_orderSummarySelect)
            .order('created_at', ascending: false)
            .timeout(_requestTimeout);

        final parsedRows = rows
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();

        final customerIds = <String>{};
        final parsedOrders = <Order>[];
        for (final map in parsedRows) {
          final order = Order.fromJson(map);
          parsedOrders.add(order);
          customerIds.add(order.customerId);
        }

        final customersById = await _fetchCustomersByIds(customerIds.toList());

        final summaries = <PetugasOrderSummary>[];
        for (var i = 0; i < parsedRows.length; i++) {
          final map = parsedRows[i];
          final order = parsedOrders[i];

          final rawItems = map['order_items'];
          final serviceNames = <String>[];
          var itemCount = 0;
          if (rawItems is List) {
            itemCount = rawItems.length;
            for (final itemEntry in rawItems) {
              if (itemEntry is Map) {
                final name = (itemEntry['service_name'] as String?)?.trim();
                if (name != null &&
                    name.isNotEmpty &&
                    !serviceNames.contains(name)) {
                  serviceNames.add(name);
                }
              }
            }
          }

          final payment = _extractEmbeddedPayment(map['payments']);
          summaries.add(
            PetugasOrderSummary(
              order: order,
              customer: customersById[order.customerId],
              itemCount: itemCount,
              serviceNames: serviceNames,
              payment: payment,
            ),
          );
        }

        return summaries;
      },
      fallbackMessage:
          'Tidak dapat memuat antrean pesanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<PetugasOrderDetail?> fetchOrderDetail(String orderId) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      return null;
    }
    _ensureAuthenticatedSession();

    return _execute(
      () => _loadDetailByOrderId(trimmedId),
      fallbackMessage:
          'Tidak dapat memuat detail pesanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<PetugasOrderDetail> acceptOrder(String orderId) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      throw const PetugasOrderFailureException('ID pesanan tidak valid.');
    }
    _ensureAuthenticatedSession();

    return _execute(
      () async {
        final currentDetail = await _requireOrderDetail(trimmedId);
        if (currentDetail.order.status != OrderStatus.menungguKonfirmasi) {
          throw const PetugasOrderFailureException(
            'Pesanan tidak dapat diproses karena statusnya sudah berubah.',
          );
        }
        if (currentDetail.items.isEmpty) {
          throw const PetugasOrderFailureException(
            'Pesanan kosong tanpa item layanan tidak dapat dikonfirmasi.',
          );
        }

        final updatedRow = await _supabase
            .from('orders')
            .update(<String, dynamic>{'status': OrderStatus.dikonfirmasi.value})
            .eq('id', trimmedId)
            .eq('status', OrderStatus.menungguKonfirmasi.value)
            .select('id')
            .maybeSingle()
            .timeout(_requestTimeout);

        if (updatedRow == null) {
          throw const PetugasOrderFailureException(
            'Pesanan tidak dapat diproses karena statusnya sudah berubah.',
          );
        }

        return _requireOrderDetail(trimmedId);
      },
      fallbackMessage:
          'Gagal mengonfirmasi pesanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<PetugasOrderDetail> rejectOrder({
    required String orderId,
    required String reason,
  }) async {
    final trimmedId = orderId.trim();
    final trimmedReason = reason.trim();
    if (trimmedId.isEmpty) {
      throw const PetugasOrderFailureException('ID pesanan tidak valid.');
    }
    if (trimmedReason.isEmpty) {
      throw const PetugasOrderFailureException(
        'Alasan penolakan wajib diisi.',
      );
    }
    _ensureAuthenticatedSession();

    return _execute(
      () async {
        final currentDetail = await _requireOrderDetail(trimmedId);
        if (currentDetail.order.status != OrderStatus.menungguKonfirmasi) {
          throw const PetugasOrderFailureException(
            'Pesanan tidak dapat ditolak karena statusnya sudah berubah.',
          );
        }

        final updatedRow = await _supabase
            .from('orders')
            .update(<String, dynamic>{
              'status': OrderStatus.ditolak.value,
              'rejection_reason': trimmedReason,
            })
            .eq('id', trimmedId)
            .eq('status', OrderStatus.menungguKonfirmasi.value)
            .select('id')
            .maybeSingle()
            .timeout(_requestTimeout);

        if (updatedRow == null) {
          throw const PetugasOrderFailureException(
            'Pesanan tidak dapat ditolak karena statusnya sudah berubah.',
          );
        }

        return _requireOrderDetail(trimmedId);
      },
      fallbackMessage:
          'Gagal menolak pesanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<PetugasOrderDetail> updateStaffNotes({
    required String orderId,
    String? staffNotes,
  }) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      throw const PetugasOrderFailureException('ID pesanan tidak valid.');
    }
    _ensureAuthenticatedSession();

    final trimmedNotes = staffNotes?.trim();
    final normalizedNotes =
        (trimmedNotes != null && trimmedNotes.isNotEmpty) ? trimmedNotes : null;

    return _execute(
      () async {
        final currentDetail = await _requireOrderDetail(trimmedId);
        if (!currentDetail.canEditStaffNotes) {
          throw const PetugasOrderFailureException(
            'Catatan petugas tidak dapat diubah pada pesanan yang sudah Selesai atau Ditolak.',
          );
        }

        // Hanya mengirim kolom `staff_notes` agar detail inti Customer tetap terkunci.
        final updatedRow = await _supabase
            .from('orders')
            .update(<String, dynamic>{'staff_notes': normalizedNotes})
            .eq('id', trimmedId)
            .select('id')
            .maybeSingle()
            .timeout(_requestTimeout);

        if (updatedRow == null) {
          throw const PetugasOrderFailureException(
            'Pesanan tidak ditemukan atau tidak dapat diperbarui.',
          );
        }

        return _requireOrderDetail(trimmedId);
      },
      fallbackMessage:
          'Gagal menyimpan catatan petugas. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<PetugasOrderDetail> updateActualQuantities({
    required String orderId,
    required Map<String, double> actualQuantitiesByItemId,
  }) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      throw const PetugasOrderFailureException('ID pesanan tidak valid.');
    }
    if (actualQuantitiesByItemId.isEmpty) {
      throw const PetugasOrderFailureException(
        'Masukkan minimal satu jumlah aktual hasil penimbangan.',
      );
    }

    final normalizedQuantities = <String, double>{};
    for (final entry in actualQuantitiesByItemId.entries) {
      final itemId = entry.key.trim();
      final qty = entry.value;
      if (itemId.isEmpty) {
        throw const PetugasOrderFailureException('ID item pesanan tidak valid.');
      }
      if (!qty.isFinite || qty < 0) {
        throw const PetugasOrderFailureException(
          'Jumlah aktual tidak boleh bernilai negatif.',
        );
      }
      if (qty <= 0) {
        throw const PetugasOrderFailureException(
          'Jumlah aktual hasil penimbangan harus lebih besar dari 0.',
        );
      }
      normalizedQuantities[itemId] = double.parse(qty.toStringAsFixed(2));
    }

    _ensureAuthenticatedSession();

    return _execute(
      () async {
        final currentDetail = await _requireOrderDetail(trimmedId);
        if (!currentDetail.canEditActualQuantities) {
          if (currentDetail.isPaymentConfirmed) {
            throw const PetugasOrderFailureException(
              'Hasil penimbangan tidak dapat diubah setelah pembayaran tunai dikonfirmasi.',
            );
          }
          throw const PetugasOrderFailureException(
            'Hasil penimbangan hanya dapat diperbarui saat pesanan berada pada tahap operasional sebelum penyerahan.',
          );
        }

        final validItemIds = currentDetail.items.map((item) => item.id).toSet();
        for (final itemId in normalizedQuantities.keys) {
          if (!validItemIds.contains(itemId)) {
            throw const PetugasOrderFailureException(
              'Item layanan tidak cocok dengan pesanan yang dipilih.',
            );
          }
        }

        // Hanya mengirim `actual_qty` ke `order_items`.
        // Trigger `guard_order_item_update()` dan `sync_order_totals_from_items()`
        // akan menghitung `subtotal`, `orders.final_total`, serta `payments.amount`
        // secara otoritatif di PostgreSQL.
        for (final entry in normalizedQuantities.entries) {
          final updatedItem = await _supabase
              .from('order_items')
              .update(<String, dynamic>{'actual_qty': entry.value})
              .eq('id', entry.key)
              .eq('order_id', trimmedId)
              .select('id')
              .maybeSingle()
              .timeout(_requestTimeout);

          if (updatedItem == null) {
            throw const PetugasOrderFailureException(
              'Item pesanan tidak ditemukan atau tidak dapat diperbarui.',
            );
          }
        }

        return _requireOrderDetail(trimmedId);
      },
      fallbackMessage:
          'Gagal menyimpan hasil penimbangan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<PetugasOrderDetail> advanceOrderStatus({
    required String orderId,
    required OrderStatus expectedCurrentStatus,
    required OrderStatus nextStatus,
  }) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      throw const PetugasOrderFailureException('ID pesanan tidak valid.');
    }
    _ensureAuthenticatedSession();

    return _execute(
      () async {
        final currentDetail = await _requireOrderDetail(trimmedId);
        final currentOrder = currentDetail.order;

        if (currentOrder.status != expectedCurrentStatus) {
          throw const PetugasOrderFailureException(
            'Pesanan tidak dapat diproses karena statusnya sudah berubah.',
          );
        }

        final allowed = OrderStatusStateMachine.canTransition(
          from: currentOrder.status,
          to: nextStatus,
          deliveryMethod: currentOrder.deliveryMethod,
        );
        if (!allowed || nextStatus == OrderStatus.ditolak) {
          throw PetugasOrderFailureException(
            'Transisi status dari "${currentOrder.status.value}" ke "${nextStatus.value}" tidak diizinkan.',
          );
        }

        if (nextStatus == OrderStatus.selesai) {
          if (!currentDetail.hasHandoverProof) {
            throw const PetugasOrderFailureException(
              'Pesanan belum dapat diselesaikan karena foto bukti penyerahan (T14) belum tersedia.',
            );
          }
          if (!currentDetail.isPaymentConfirmed) {
            throw const PetugasOrderFailureException(
              'Pesanan belum dapat diselesaikan karena pembayaran tunai (T10) belum dikonfirmasi.',
            );
          }
        }

        final updatedRow = await _supabase
            .from('orders')
            .update(<String, dynamic>{'status': nextStatus.value})
            .eq('id', trimmedId)
            .eq('status', expectedCurrentStatus.value)
            .select('id')
            .maybeSingle()
            .timeout(_requestTimeout);

        if (updatedRow == null) {
          throw const PetugasOrderFailureException(
            'Pesanan tidak dapat diproses karena statusnya sudah berubah.',
          );
        }

        return _requireOrderDetail(trimmedId);
      },
      fallbackMessage:
          'Gagal memperbarui status pesanan. Periksa koneksi jaringan Anda.',
    );
  }

  Future<PetugasOrderDetail> _requireOrderDetail(String orderId) async {
    final detail = await _loadDetailByOrderId(orderId);
    if (detail == null) {
      throw const PetugasOrderFailureException(
        'Pesanan tidak ditemukan atau Anda tidak memiliki akses.',
      );
    }
    return detail;
  }

  Future<PetugasOrderDetail?> _loadDetailByOrderId(String orderId) async {
    final orderRow = await _supabase
        .from('orders')
        .select(_orderColumns)
        .eq('id', orderId)
        .maybeSingle()
        .timeout(_requestTimeout);

    if (orderRow == null) {
      return null;
    }

    final order = Order.fromJson(Map<String, dynamic>.from(orderRow));

    final customerMap = await _fetchCustomersByIds(<String>[order.customerId]);

    final itemRows = await _supabase
        .from('order_items')
        .select(_orderItemColumns)
        .eq('order_id', order.id)
        .order('created_at', ascending: true)
        .timeout(_requestTimeout);

    final items = itemRows
        .map((row) => OrderItem.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();

    final paymentRow = await _supabase
        .from('payments')
        .select(_paymentColumns)
        .eq('order_id', order.id)
        .maybeSingle()
        .timeout(_requestTimeout);

    final payment = paymentRow == null
        ? null
        : OrderPaymentSummary.fromJson(Map<String, dynamic>.from(paymentRow));

    final proofRow = await _supabase
        .from('handover_proofs')
        .select(_handoverProofMetaColumns)
        .eq('order_id', order.id)
        .maybeSingle()
        .timeout(_requestTimeout);

    final handoverProof = proofRow == null
        ? null
        : HandoverProofSummary.fromJson(Map<String, dynamic>.from(proofRow));

    return PetugasOrderDetail(
      order: order,
      customer: customerMap[order.customerId],
      items: items,
      payment: payment,
      handoverProof: handoverProof,
    );
  }

  Future<Map<String, PetugasCustomerInfo>> _fetchCustomersByIds(
    List<String> customerIds,
  ) async {
    if (customerIds.isEmpty) {
      return <String, PetugasCustomerInfo>{};
    }

    final rows = await _supabase
        .from('profiles')
        .select(_customerProfileColumns)
        .inFilter('id', customerIds)
        .timeout(_requestTimeout);

    final result = <String, PetugasCustomerInfo>{};
    for (final row in rows) {
      final info = PetugasCustomerInfo.fromJson(
        Map<String, dynamic>.from(row as Map),
      );
      result[info.id] = info;
    }
    return result;
  }

  OrderPaymentSummary? _extractEmbeddedPayment(Object? rawPayments) {
    if (rawPayments is Map) {
      return OrderPaymentSummary.fromJson(
        Map<String, dynamic>.from(rawPayments),
      );
    }
    if (rawPayments is List && rawPayments.isNotEmpty) {
      final first = rawPayments.first;
      if (first is Map) {
        return OrderPaymentSummary.fromJson(
          Map<String, dynamic>.from(first),
        );
      }
    }
    return null;
  }

  Future<T> _execute<T>(
    Future<T> Function() action, {
    required String fallbackMessage,
  }) async {
    try {
      return await action();
    } on PetugasOrderFailureException {
      rethrow;
    } on TimeoutException {
      throw const PetugasOrderFailureException(
        'Permintaan ke server melebihi batas waktu. Periksa koneksi internet Anda dan coba lagi.',
      );
    } on FormatException catch (error) {
      throw PetugasOrderFailureException(error.message);
    } on PostgrestException catch (error) {
      throw PetugasOrderFailureException(_mapPostgrestError(error));
    } catch (_) {
      throw PetugasOrderFailureException(fallbackMessage);
    }
  }

  String _mapPostgrestError(PostgrestException error) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();

    if (code == '42501' ||
        message.contains('row-level security') ||
        message.contains('permission denied') ||
        message.contains('only active petugas')) {
      return 'Akses ditolak. Pastikan Anda login dengan akun Petugas aktif.';
    }
    if (message.contains('invalid order status transition')) {
      return 'Transisi status pesanan tidak valid menurut aturan sistem.';
    }
    if (message.contains('handover proof photo')) {
      return 'Pesanan belum dapat diselesaikan sebelum foto bukti penyerahan diunggah.';
    }
    if (message.contains('cash payment is confirmed') ||
        message.contains('after cash payment is confirmed') ||
        message.contains('after payment is confirmed')) {
      return 'Operasi ditolak karena aturan konfirmasi pembayaran tunai belum terpenuhi atau pembayaran sudah lunas.';
    }
    if (message.contains('cannot confirm an order without order items')) {
      return 'Pesanan kosong tanpa item layanan tidak dapat dikonfirmasi.';
    }
    if (message.contains('completed or rejected')) {
      return 'Pesanan yang sudah Selesai atau Ditolak tidak dapat diubah lagi.';
    }
    if (message.contains('core order details cannot be modified')) {
      return 'Detail inti pesanan milik Customer tidak dapat diubah.';
    }
    if (code == '23514' || message.contains('check constraint')) {
      return 'Data yang dimasukkan tidak memenuhi ketentuan validasi sistem.';
    }
    if (code == '23503' || message.contains('foreign key')) {
      return 'Referensi data pesanan tidak ditemukan.';
    }
    if (code == '22P02' ||
        message.contains('invalid input syntax for type uuid')) {
      return 'Format ID pesanan tidak valid.';
    }
    if (code == 'PGRST301' ||
        message.contains('jwt') ||
        message.contains('expired')) {
      return 'Sesi login Anda telah kedaluwarsa. Silakan masuk kembali.';
    }
    if (message.contains('network') || message.contains('socket')) {
      return 'Koneksi jaringan bermasalah. Periksa internet Anda dan coba lagi.';
    }
    return 'Perubahan gagal disimpan. Silakan coba kembali.';
  }
}
