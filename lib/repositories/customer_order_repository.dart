import 'dart:async';

import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Memformat tanggal pesanan menjadi format lokal ringkas (contoh: `18 Des 2026, 14:30`).
String formatOrderDateTime(DateTime? dateTime) {
  if (dateTime == null) return 'Tanggal belum tersedia';
  final local = dateTime.toLocal();
  const months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final day = local.day.toString().padLeft(2, '0');
  final month = months[local.month - 1];
  final year = local.year;
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day $month $year, $hour:$minute';
}

/// Exception saat membaca riwayat atau detail pesanan Customer dari Supabase.
class CustomerOrderFailureException implements Exception {
  const CustomerOrderFailureException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Ringkasan status pembayaran tunai pesanan dari tabel `public.payments`
/// untuk kebutuhan baca T05 dan slot integrasi T10.
class OrderPaymentSummary {
  const OrderPaymentSummary({
    required this.id,
    required this.orderId,
    required this.amount,
    required this.method,
    required this.status,
    this.confirmedAt,
  });

  final String id;
  final String orderId;
  final double amount;
  final String method;
  final String status;
  final DateTime? confirmedAt;

  bool get isPaid => status == 'Sudah Dibayar';

  factory OrderPaymentSummary.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final orderId = (json['order_id'] as String?)?.trim() ?? '';
    final amount = _parseDouble(json['amount']);
    final method = (json['method'] as String?)?.trim() ?? 'tunai';
    final status = (json['status'] as String?)?.trim() ?? 'Belum Dibayar';

    if (id.isEmpty || orderId.isEmpty || amount == null || amount < 0) {
      throw const FormatException('Data pembayaran pesanan tidak valid.');
    }

    return OrderPaymentSummary(
      id: id,
      orderId: orderId,
      amount: amount,
      method: method.isEmpty ? 'tunai' : method,
      status: status.isEmpty ? 'Belum Dibayar' : status,
      confirmedAt: _parseDateTime(json['confirmed_at']),
    );
  }

  static double? _parseDouble(Object? value) {
    if (value is num) {
      final parsed = value.toDouble();
      return parsed.isFinite ? parsed : null;
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      final parsed = double.tryParse(trimmed);
      return (parsed != null && parsed.isFinite) ? parsed : null;
    }
    return null;
  }

  static DateTime? _parseDateTime(Object? value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }
}

/// Metadata non-sensitif bukti penyerahan dari tabel `public.handover_proofs`
/// untuk slot integrasi T14 (tanpa mengekspos `storage_path` ke UI).
class HandoverProofSummary {
  const HandoverProofSummary({
    required this.id,
    required this.orderId,
    this.uploadedAt,
  });

  final String id;
  final String orderId;
  final DateTime? uploadedAt;

  factory HandoverProofSummary.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final orderId = (json['order_id'] as String?)?.trim() ?? '';
    if (id.isEmpty || orderId.isEmpty) {
      throw const FormatException('Metadata bukti penyerahan tidak valid.');
    }

    final rawUploadedAt = json['uploaded_at'];
    return HandoverProofSummary(
      id: id,
      orderId: orderId,
      uploadedAt: (rawUploadedAt is String && rawUploadedAt.isNotEmpty)
          ? DateTime.tryParse(rawUploadedAt)
          : null,
    );
  }
}

/// Ringkasan satu pesanan untuk daftar riwayat Customer (`CustomerOrdersScreen`).
class CustomerOrderSummary {
  const CustomerOrderSummary({
    required this.order,
    required this.itemCount,
    required this.serviceNames,
    this.payment,
  });

  final Order order;
  final int itemCount;
  final List<String> serviceNames;
  final OrderPaymentSummary? payment;

  /// Biaya efektif yang ditampilkan: `finalTotal` jika tersedia, selain itu
  /// `estimatedTotal`.
  double get displayTotal => order.finalTotal ?? order.estimatedTotal;

  bool get hasFinalTotal => order.finalTotal != null;
}

/// Detail lengkap satu pesanan milik Customer (`CustomerOrderDetailScreen`).
class CustomerOrderDetail {
  const CustomerOrderDetail({
    required this.order,
    required this.items,
    this.payment,
    this.handoverProof,
  });

  final Order order;
  final List<OrderItem> items;
  final OrderPaymentSummary? payment;
  final HandoverProofSummary? handoverProof;

  double get effectiveTotal => order.finalTotal ?? order.estimatedTotal;
  bool get hasFinalTotal => order.finalTotal != null;
}

/// Kontrak repository baca riwayat dan detail pesanan milik Customer aktif.
abstract class CustomerOrderRepository {
  /// ID Customer yang sedang aktif di session saat ini, atau `null` jika tidak ada.
  String? get currentCustomerId;

  /// Mengambil daftar pesanan milik Customer yang sedang login.
  Future<List<CustomerOrderSummary>> fetchCustomerOrders();

  /// Mengambil detail lengkap satu pesanan milik Customer yang sedang login.
  ///
  /// Mengembalikan `null` apabila pesanan tidak ditemukan atau tidak dapat
  /// diakses berdasarkan kebijakan RLS.
  Future<CustomerOrderDetail?> fetchCustomerOrderDetail(String orderId);
}

/// Implementasi [CustomerOrderRepository] menggunakan `supabase_flutter`.
class SupabaseCustomerOrderRepository implements CustomerOrderRepository {
  SupabaseCustomerOrderRepository({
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

  @override
  String? get currentCustomerId =>
      (_supabase.auth.currentSession?.user ?? _supabase.auth.currentUser)?.id;

  @override
  Future<List<CustomerOrderSummary>> fetchCustomerOrders() async {
    final customerId = currentCustomerId;
    if (customerId == null || customerId.isEmpty) {
      throw const CustomerOrderFailureException(
        'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }

    return _execute(
      () async {
        final rows = await _supabase
            .from('orders')
            .select(_orderSummarySelect)
            .eq('customer_id', customerId)
            .order('created_at', ascending: false)
            .timeout(_requestTimeout);

        final summaries = <CustomerOrderSummary>[];
        for (final rawRow in rows) {
          final map = Map<String, dynamic>.from(rawRow);
          final order = Order.fromJson(map);
          if (order.customerId != customerId) {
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
            CustomerOrderSummary(
              order: order,
              itemCount: itemCount,
              serviceNames: serviceNames,
              payment: payment,
            ),
          );
        }
        return summaries;
      },
      fallbackMessage:
          'Tidak dapat memuat riwayat pesanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<CustomerOrderDetail?> fetchCustomerOrderDetail(String orderId) async {
    final trimmedOrderId = orderId.trim();
    if (trimmedOrderId.isEmpty) {
      return null;
    }

    final customerId = currentCustomerId;
    if (customerId == null || customerId.isEmpty) {
      throw const CustomerOrderFailureException(
        'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }

    return _execute(
      () async {
        final orderRow = await _supabase
            .from('orders')
            .select(_orderColumns)
            .eq('id', trimmedOrderId)
            .eq('customer_id', customerId)
            .maybeSingle()
            .timeout(_requestTimeout);

        if (orderRow == null) {
          return null;
        }

        final order = Order.fromJson(Map<String, dynamic>.from(orderRow));
        if (order.customerId != customerId) {
          return null;
        }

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
            : OrderPaymentSummary.fromJson(
                Map<String, dynamic>.from(paymentRow),
              );

        final proofRow = await _supabase
            .from('handover_proofs')
            .select(_handoverProofMetaColumns)
            .eq('order_id', order.id)
            .maybeSingle()
            .timeout(_requestTimeout);

        final handoverProof = proofRow == null
            ? null
            : HandoverProofSummary.fromJson(
                Map<String, dynamic>.from(proofRow),
              );

        return CustomerOrderDetail(
          order: order,
          items: items,
          payment: payment,
          handoverProof: handoverProof,
        );
      },
      fallbackMessage:
          'Tidak dapat memuat detail pesanan. Periksa koneksi jaringan Anda.',
    );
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
    } on CustomerOrderFailureException {
      rethrow;
    } on TimeoutException {
      throw const CustomerOrderFailureException(
        'Permintaan ke server melebihi batas waktu. Periksa koneksi internet Anda dan coba lagi.',
      );
    } on FormatException catch (error) {
      throw CustomerOrderFailureException(error.message);
    } on PostgrestException catch (error) {
      throw CustomerOrderFailureException(_mapPostgrestError(error));
    } catch (_) {
      throw CustomerOrderFailureException(fallbackMessage);
    }
  }

  String _mapPostgrestError(PostgrestException error) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();

    if (code == '42501' ||
        message.contains('row-level security') ||
        message.contains('permission denied')) {
      return 'Anda tidak memiliki izin untuk mengakses data pesanan ini.';
    }
    if (code == '22P02' || message.contains('invalid input syntax for type uuid')) {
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
    return 'Gagal memproses data pesanan dari server.';
  }
}
