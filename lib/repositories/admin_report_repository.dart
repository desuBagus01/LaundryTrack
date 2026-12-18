import 'dart:async';

import 'package:laundry_track/models/handover_proof.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/models/payment.dart';
import 'package:laundry_track/repositories/storage_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide SignedUrlResult;

/// Exception saat membaca laporan, memantau pesanan, atau menghapus pesanan
/// kosong oleh Admin.
class AdminReportFailureException implements Exception {
  const AdminReportFailureException(
    this.message, {
    this.isPermissionDenied = false,
  });

  final String message;
  final bool isPermissionDenied;

  @override
  String toString() => message;
}

/// Informasi profil Customer (read-only) untuk tampilan pemantauan Admin.
class AdminCustomerInfo {
  const AdminCustomerInfo({
    required this.id,
    required this.fullName,
    this.email,
    this.phone,
  });

  final String id;
  final String fullName;
  final String? email;
  final String? phone;

  factory AdminCustomerInfo.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final fullName = (json['full_name'] as String?)?.trim() ?? '';
    final rawEmail = (json['email'] as String?)?.trim();
    final rawPhone = (json['phone'] as String?)?.trim();

    if (id.isEmpty) {
      throw const FormatException('Data profil Customer tidak memiliki ID.');
    }

    return AdminCustomerInfo(
      id: id,
      fullName: fullName.isNotEmpty
          ? fullName
          : ((rawEmail != null && rawEmail.isNotEmpty) ? rawEmail : 'Customer'),
      email: (rawEmail != null && rawEmail.isNotEmpty) ? rawEmail : null,
      phone: (rawPhone != null && rawPhone.isNotEmpty) ? rawPhone : null,
    );
  }
}

/// Rekapitulasi operasional pesanan per status dan transaksi pembayaran tunai
/// untuk [AdminDashboardScreen].
class AdminDashboardSummary {
  const AdminDashboardSummary({
    required this.statusCounts,
    required this.totalOrders,
    required this.paidCount,
    required this.paidTotalAmount,
    required this.unpaidCount,
    required this.unpaidTotalAmount,
  });

  /// Jumlah pesanan untuk setiap [OrderStatus] resmi di database, termasuk
  /// status yang bernilai `0`.
  final Map<OrderStatus, int> statusCounts;

  /// Jumlah seluruh pesanan unik pada tabel `public.orders`.
  final int totalOrders;

  /// Jumlah transaksi berstatus `Sudah Dibayar` pada tabel `public.payments`.
  final int paidCount;

  /// Total nominal transaksi `Sudah Dibayar` langsung dari `payments.amount`.
  final double paidTotalAmount;

  /// Jumlah transaksi berstatus `Belum Dibayar` pada tabel `public.payments`.
  final int unpaidCount;

  /// Total nominal transaksi `Belum Dibayar` langsung dari `payments.amount`.
  final double unpaidTotalAmount;

  int countForStatus(OrderStatus status) => statusCounts[status] ?? 0;

  int get totalTransactions => paidCount + unpaidCount;

  bool get isEmpty => totalOrders == 0 && totalTransactions == 0;
}

/// Ringkasan satu pesanan pada daftar pemantauan [AdminOrdersScreen].
class AdminOrderSummary {
  const AdminOrderSummary({
    required this.order,
    this.customer,
    required this.itemCount,
    required this.serviceNames,
    this.payment,
  });

  final Order order;
  final AdminCustomerInfo? customer;
  final int itemCount;
  final List<String> serviceNames;
  final Payment? payment;

  double get displayTotal => order.finalTotal ?? order.estimatedTotal;
  bool get hasFinalTotal => order.finalTotal != null;

  /// Kondisi awal UI untuk menampilkan tombol hapus pesanan kosong
  /// sesuai PRD 7.2; validasi final tetap dilakukan ulang pada repository dan
  /// backend RLS + trigger `guard_order_delete()`.
  bool get canDeleteEmptyOrder =>
      order.status == OrderStatus.menungguKonfirmasi &&
      itemCount == 0 &&
      !(payment?.isPaid ?? false);
}

/// Detail lengkap satu pesanan untuk pemantauan read-only oleh Admin
/// (plus penghapusan khusus jika pesanan kosong & `Menunggu Konfirmasi`).
class AdminOrderDetail {
  const AdminOrderDetail({
    required this.order,
    this.customer,
    required this.items,
    this.payment,
    this.handoverProof,
  });

  final Order order;
  final AdminCustomerInfo? customer;
  final List<OrderItem> items;
  final Payment? payment;
  final HandoverProof? handoverProof;

  double get effectiveTotal => order.finalTotal ?? order.estimatedTotal;
  bool get hasFinalTotal => order.finalTotal != null;
  bool get hasHandoverProof => handoverProof != null;

  bool get canDeleteEmptyOrder =>
      order.status == OrderStatus.menungguKonfirmasi &&
      items.isEmpty &&
      handoverProof == null &&
      !(payment?.isPaid ?? false);
}

/// Kontrak repository laporan dan pemantauan Admin sesuai pola arsitektur
/// Screen → Provider → Repository → Supabase.
abstract class AdminReportRepository {
  /// Mengambil rekapitulasi jumlah pesanan per status dan transaksi pembayaran
  /// langsung dari tabel `public.orders` dan `public.payments`.
  Future<AdminDashboardSummary> fetchDashboardSummary();

  /// Mengambil seluruh pesanan beserta identitas Customer, jumlah item, dan
  /// status pembayaran.
  Future<List<AdminOrderSummary>> fetchAllOrders();

  /// Mengambil detail lengkap satu pesanan (pesanan, Customer, item layanan,
  /// pembayaran, dan metadata bukti penyerahan).
  Future<AdminOrderDetail?> fetchOrderDetail(String orderId);

  /// Membuat Signed URL sementara untuk melihat bukti penyerahan dari bucket
  /// privat `handover-proofs` (hanya lihat).
  Future<SignedUrlResult> createHandoverProofSignedUrl(String storagePath);

  /// Menghapus pesanan kosong yang berstatus `Menunggu Konfirmasi` setelah
  /// memvalidasi ulang status, item, bukti serah terima, dan pembayaran di
  /// database serta menegakkan role Admin.
  Future<void> deleteEmptyOrder(String orderId);
}

/// Implementasi [AdminReportRepository] menggunakan `supabase_flutter` dan
/// [StorageRepository] dari T14.
class SupabaseAdminReportRepository implements AdminReportRepository {
  SupabaseAdminReportRepository({
    this._client,
    StorageRepository? storageRepository,
    this._requestTimeout = const Duration(seconds: 20),
  }) : _storageRepository =
           storageRepository ?? SupabaseStorageRepository(client: _client);

  final SupabaseClient? _client;
  final StorageRepository _storageRepository;
  final Duration _requestTimeout;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const String _orderColumns =
      'id, customer_id, confirmed_by, status, delivery_method, address, '
      'latitude, longitude, customer_notes, staff_notes, rejection_reason, '
      'estimated_total, final_total, created_at, updated_at';

  static const String _paymentColumns =
      'id, order_id, amount, method, status, confirmed_by, confirmed_at, '
      'created_at, updated_at';

  static const String _orderSummarySelect =
      '$_orderColumns, '
      'order_items(id, service_name), '
      'payments($_paymentColumns)';

  static const String _orderItemColumns =
      'id, order_id, service_id, service_name, unit_price, estimated_qty, '
      'actual_qty, subtotal, created_at, updated_at';

  static const String _handoverProofColumns =
      'id, order_id, uploaded_by, storage_path, uploaded_at';

  static const String _customerProfileColumns = 'id, email, full_name, phone';

  String _requireAuthenticatedUserId() {
    final user =
        _supabase.auth.currentSession?.user ?? _supabase.auth.currentUser;
    if (user == null || user.id.isEmpty) {
      throw const AdminReportFailureException(
        'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }
    return user.id;
  }

  Future<void> _requireActiveAdminRole() async {
    final userId = _requireAuthenticatedUserId();
    final profile = await _supabase
        .from('profiles')
        .select('role, is_active')
        .eq('id', userId)
        .maybeSingle()
        .timeout(_requestTimeout);

    final role = (profile?['role'] as String?)?.trim().toLowerCase();
    final isActive = profile?['is_active'] == true;
    if (role != 'admin' || !isActive) {
      throw const AdminReportFailureException(
        'Akses ditolak. Hanya Admin aktif yang memiliki izin mengakses laporan atau menghapus pesanan kosong.',
        isPermissionDenied: true,
      );
    }
  }

  @override
  Future<AdminDashboardSummary> fetchDashboardSummary() async {
    _requireAuthenticatedUserId();

    return _execute(
      () async {
        // Query langsung pada tabel `orders` dan `payments` tanpa join multi-baris
        // agar tidak terjadi penghitungan ganda akibat relasi `order_items`.
        final orderRows = await _supabase
            .from('orders')
            .select('id, status')
            .timeout(_requestTimeout);

        final paymentRows = await _supabase
            .from('payments')
            .select(_paymentColumns)
            .timeout(_requestTimeout);

        final statusCounts = <OrderStatus, int>{
          for (final status in OrderStatus.values) status: 0,
        };
        final seenOrderIds = <String>{};

        for (final rawRow in orderRows) {
          final map = Map<String, dynamic>.from(rawRow);
          final id = (map['id'] as String?)?.trim() ?? '';
          if (id.isEmpty || !seenOrderIds.add(id)) {
            continue;
          }
          final status = OrderStatus.tryParse(map['status'] as String?);
          if (status != null) {
            statusCounts[status] = (statusCounts[status] ?? 0) + 1;
          }
        }

        var paidCount = 0;
        var paidCents = 0;
        var unpaidCount = 0;
        var unpaidCents = 0;
        final seenPaymentIds = <String>{};

        for (final rawRow in paymentRows) {
          final payment = Payment.fromJson(Map<String, dynamic>.from(rawRow));
          if (!seenPaymentIds.add(payment.id)) {
            continue;
          }
          if (payment.isPaid) {
            paidCount++;
            paidCents += payment.amountInCents;
          } else {
            unpaidCount++;
            unpaidCents += payment.amountInCents;
          }
        }

        return AdminDashboardSummary(
          statusCounts: Map<OrderStatus, int>.unmodifiable(statusCounts),
          totalOrders: seenOrderIds.length,
          paidCount: paidCount,
          paidTotalAmount: paidCents / 100.0,
          unpaidCount: unpaidCount,
          unpaidTotalAmount: unpaidCents / 100.0,
        );
      },
      fallbackMessage:
          'Tidak dapat memuat ringkasan dashboard. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<List<AdminOrderSummary>> fetchAllOrders() async {
    _requireAuthenticatedUserId();

    return _execute(
      () async {
        final rows = await _supabase
            .from('orders')
            .select(_orderSummarySelect)
            .order('created_at', ascending: false)
            .timeout(_requestTimeout);

        final parsedRows = rows
            .map((row) => Map<String, dynamic>.from(row))
            .toList();

        final customerIds = <String>{};
        final parsedOrders = <Order>[];
        for (final map in parsedRows) {
          final order = Order.fromJson(map);
          parsedOrders.add(order);
          customerIds.add(order.customerId);
        }

        final customersById = await _fetchCustomersByIds(customerIds.toList());

        final summaries = <AdminOrderSummary>[];
        final seenOrderIds = <String>{};
        for (var i = 0; i < parsedRows.length; i++) {
          final map = parsedRows[i];
          final order = parsedOrders[i];
          if (!seenOrderIds.add(order.id)) {
            continue;
          }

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
            AdminOrderSummary(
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
          'Tidak dapat memuat daftar pesanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<AdminOrderDetail?> fetchOrderDetail(String orderId) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      return null;
    }
    _requireAuthenticatedUserId();

    return _execute(
      () => _loadDetailByOrderId(trimmedId),
      fallbackMessage:
          'Tidak dapat memuat detail pesanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<SignedUrlResult> createHandoverProofSignedUrl(
    String storagePath,
  ) async {
    _requireAuthenticatedUserId();
    try {
      return await _storageRepository.createSignedUrl(storagePath);
    } on StorageFailureException catch (error) {
      throw AdminReportFailureException(
        error.message,
        isPermissionDenied: error.isPermissionDenied,
      );
    } catch (_) {
      throw const AdminReportFailureException(
        'Gagal membuat tautan aman untuk foto bukti penyerahan.',
      );
    }
  }

  @override
  Future<void> deleteEmptyOrder(String orderId) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      throw const AdminReportFailureException('ID pesanan tidak valid.');
    }

    return _execute(
      () async {
        // 1. Verifikasi peran Admin aktif sebelum menyentuh tabel `orders`.
        await _requireActiveAdminRole();

        // 2. Ambil ulang kondisi terbaru langsung dari database agar tidak
        // mengandalkan status tombol UI semata.
        final orderRow = await _supabase
            .from('orders')
            .select('id, status')
            .eq('id', trimmedId)
            .maybeSingle()
            .timeout(_requestTimeout);

        if (orderRow == null) {
          throw const AdminReportFailureException(
            'Pesanan tidak ditemukan atau sudah dihapus sebelumnya.',
          );
        }

        final currentStatus = OrderStatus.tryParse(
          orderRow['status'] as String?,
        );
        if (currentStatus == OrderStatus.ditolak) {
          throw const AdminReportFailureException(
            'Pesanan berstatus Ditolak wajib disimpan sebagai riwayat dan tidak dapat dihapus.',
          );
        }
        if (currentStatus != OrderStatus.menungguKonfirmasi) {
          throw AdminReportFailureException(
            'Pesanan tidak dapat dihapus karena statusnya sudah berubah menjadi "${currentStatus?.value ?? orderRow['status']}".',
          );
        }

        final itemRows = await _supabase
            .from('order_items')
            .select('id')
            .eq('order_id', trimmedId)
            .limit(1)
            .timeout(_requestTimeout);

        if (itemRows.isNotEmpty) {
          throw const AdminReportFailureException(
            'Pesanan yang sudah memiliki item layanan tidak dapat dihapus.',
          );
        }

        final proofRow = await _supabase
            .from('handover_proofs')
            .select('id')
            .eq('order_id', trimmedId)
            .maybeSingle()
            .timeout(_requestTimeout);

        if (proofRow != null) {
          throw const AdminReportFailureException(
            'Pesanan yang memiliki bukti penyerahan tidak dapat dihapus.',
          );
        }

        final paidPaymentRow = await _supabase
            .from('payments')
            .select('id, status')
            .eq('order_id', trimmedId)
            .eq('status', PaymentStatus.sudahDibayar.value)
            .maybeSingle()
            .timeout(_requestTimeout);

        if (paidPaymentRow != null) {
          throw const AdminReportFailureException(
            'Pesanan dengan riwayat pembayaran Sudah Dibayar tidak dapat dihapus.',
          );
        }

        // 3. Jalankan DELETE dengan kondisi `status = Menunggu Konfirmasi`.
        // RLS `orders_delete_admin_empty_unconfirmed` & trigger PostgreSQL
        // `guard_order_delete()` kembali memverifikasi seluruh syarat secara atomik.
        final deletedRow = await _supabase
            .from('orders')
            .delete()
            .eq('id', trimmedId)
            .eq('status', OrderStatus.menungguKonfirmasi.value)
            .select('id')
            .maybeSingle()
            .timeout(_requestTimeout);

        if (deletedRow == null) {
          throw const AdminReportFailureException(
            'Penghapusan ditolak karena kondisi pesanan telah berubah atau tidak memenuhi syarat PRD 7.2.',
          );
        }
      },
      fallbackMessage:
          'Gagal menghapus pesanan kosong. Periksa koneksi jaringan Anda.',
    );
  }

  Future<AdminOrderDetail?> _loadDetailByOrderId(String orderId) async {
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
        .map((row) => OrderItem.fromJson(Map<String, dynamic>.from(row)))
        .toList();

    final paymentRow = await _supabase
        .from('payments')
        .select(_paymentColumns)
        .eq('order_id', order.id)
        .maybeSingle()
        .timeout(_requestTimeout);

    final payment = paymentRow == null
        ? null
        : Payment.fromJson(Map<String, dynamic>.from(paymentRow));

    final proofRow = await _supabase
        .from('handover_proofs')
        .select(_handoverProofColumns)
        .eq('order_id', order.id)
        .maybeSingle()
        .timeout(_requestTimeout);

    final handoverProof = proofRow == null
        ? null
        : HandoverProof.fromJson(Map<String, dynamic>.from(proofRow));

    return AdminOrderDetail(
      order: order,
      customer: customerMap[order.customerId],
      items: items,
      payment: payment,
      handoverProof: handoverProof,
    );
  }

  Future<Map<String, AdminCustomerInfo>> _fetchCustomersByIds(
    List<String> customerIds,
  ) async {
    if (customerIds.isEmpty) {
      return <String, AdminCustomerInfo>{};
    }

    final rows = await _supabase
        .from('profiles')
        .select(_customerProfileColumns)
        .inFilter('id', customerIds)
        .timeout(_requestTimeout);

    final result = <String, AdminCustomerInfo>{};
    for (final row in rows) {
      final info = AdminCustomerInfo.fromJson(Map<String, dynamic>.from(row));
      result[info.id] = info;
    }
    return result;
  }

  Payment? _extractEmbeddedPayment(Object? rawPayments) {
    if (rawPayments is Map) {
      return Payment.fromJson(Map<String, dynamic>.from(rawPayments));
    }
    if (rawPayments is List && rawPayments.isNotEmpty) {
      final first = rawPayments.first;
      if (first is Map) {
        return Payment.fromJson(Map<String, dynamic>.from(first));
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
    } on AdminReportFailureException {
      rethrow;
    } on TimeoutException {
      throw const AdminReportFailureException(
        'Permintaan ke server melebihi batas waktu. Periksa koneksi internet Anda dan coba lagi.',
      );
    } on FormatException catch (error) {
      throw AdminReportFailureException(error.message);
    } on PostgrestException catch (error) {
      throw AdminReportFailureException(
        _mapPostgrestError(error),
        isPermissionDenied: _isPermissionError(error),
      );
    } catch (_) {
      throw AdminReportFailureException(fallbackMessage);
    }
  }

  bool _isPermissionError(PostgrestException error) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();
    return code == '42501' ||
        message.contains('row-level security') ||
        message.contains('permission denied') ||
        message.contains('only active admins');
  }

  String _mapPostgrestError(PostgrestException error) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();

    if (_isPermissionError(error)) {
      return 'Akses ditolak. Pastikan Anda login menggunakan akun Admin aktif.';
    }
    if (message.contains('only empty orders with status menunggu konfirmasi')) {
      return 'Hanya pesanan kosong berstatus Menunggu Konfirmasi yang boleh dihapus.';
    }
    if (message.contains('handover proof')) {
      return 'Pesanan yang memiliki bukti penyerahan tidak dapat dihapus.';
    }
    if (message.contains('confirmed payment history')) {
      return 'Pesanan dengan riwayat pembayaran terkonfirmasi tidak dapat dihapus.';
    }
    if (code == '23503' || message.contains('foreign key')) {
      return 'Pesanan masih terhubung dengan data terkait dan tidak dapat dihapus.';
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
    return 'Gagal memproses data laporan Admin pada server.';
  }
}
