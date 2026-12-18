import 'dart:async';

import 'package:laundry_track/models/payment.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Exception operasi pembayaran tunai dengan pesan ramah pengguna tanpa
/// mengekspos detail kredensial atau error internal mentah.
class PaymentFailureException implements Exception {
  const PaymentFailureException(
    this.message, {
    this.isPermissionDenied = false,
  });

  final String message;
  final bool isPermissionDenied;

  @override
  String toString() => message;
}

/// Kontrak repository pembayaran tunai sesuai pola
/// Screen/Widget → Provider → Repository → Supabase.
abstract class PaymentRepository {
  /// Mengambil data pembayaran berdasarkan [orderId]. Mengembalikan `null` bila
  /// record pembayaran belum tersedia atau ditolak oleh RLS.
  Future<Payment?> fetchPaymentByOrderId(String orderId);

  /// Mengambil status pembayaran terbaru untuk [orderId].
  Future<PaymentStatus> fetchPaymentStatus(String orderId);

  /// Mengonfirmasi pembayaran tunai satu arah (`Belum Dibayar` → `Sudah Dibayar`)
  /// oleh Petugas Laundry aktif tanpa mengubah status proses pesanan maupun
  /// nominal pembayaran dari klien.
  Future<Payment> confirmCashPayment(String orderId);
}

/// Implementasi [PaymentRepository] menggunakan `supabase_flutter`.
class SupabasePaymentRepository implements PaymentRepository {
  SupabasePaymentRepository({
    this._client,
    this._requestTimeout = const Duration(seconds: 20),
  });

  final SupabaseClient? _client;
  final Duration _requestTimeout;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const String _paymentColumns =
      'id, order_id, amount, method, status, confirmed_by, confirmed_at, '
      'created_at, updated_at';

  String _requireAuthenticatedUserId() {
    final currentUser =
        _supabase.auth.currentSession?.user ?? _supabase.auth.currentUser;
    if (currentUser == null) {
      throw const PaymentFailureException(
        'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }
    return currentUser.id;
  }

  @override
  Future<Payment?> fetchPaymentByOrderId(String orderId) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      throw const PaymentFailureException('ID pesanan tidak valid.');
    }

    return _execute(
      () async {
        _requireAuthenticatedUserId();
        return _queryPaymentByOrderId(trimmedId);
      },
      fallbackMessage:
          'Tidak dapat memuat informasi pembayaran. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<PaymentStatus> fetchPaymentStatus(String orderId) async {
    final payment = await fetchPaymentByOrderId(orderId);
    return payment?.status ?? PaymentStatus.belumDibayar;
  }

  @override
  Future<Payment> confirmCashPayment(String orderId) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      throw const PaymentFailureException('ID pesanan tidak valid.');
    }

    return _execute(
      () async {
        final userId = _requireAuthenticatedUserId();
        // Pastikan hanya Petugas aktif yang dapat memicu konfirmasi.
        // Penegakan utama tetap dilakukan oleh RLS `payments_update_petugas`
        // dan trigger PostgreSQL `guard_payment_update()`.
        final profile = await _supabase
            .from('profiles')
            .select('role, is_active')
            .eq('id', userId)
            .maybeSingle()
            .timeout(_requestTimeout);

        final role = (profile?['role'] as String?)?.trim().toLowerCase();
        final isActive = profile?['is_active'] == true;
        if (role != 'petugas' || !isActive) {
          throw const PaymentFailureException(
            'Akses ditolak. Hanya Petugas Laundry aktif yang dapat mengonfirmasi pembayaran tunai.',
            isPermissionDenied: true,
          );
        }

        final existing = await _queryPaymentByOrderId(trimmedId);
        if (existing == null) {
          throw const PaymentFailureException(
            'Data pembayaran untuk pesanan ini belum tersedia atau akses ditolak.',
          );
        }
        if (existing.isPaid) {
          throw const PaymentFailureException(
            'Pembayaran tunai sudah dikonfirmasi sebelumnya dan tidak dapat dikonfirmasi ulang.',
          );
        }

        // Hanya mengirim `status = 'Sudah Dibayar'`.
        // Trigger `guard_payment_update()` mengunci `amount`, `method`, dan
        // `order_id`, serta mengisi `confirmed_by = auth.uid()` dan
        // `confirmed_at = now()` di server database.
        final updatedRow = await _supabase
            .from('payments')
            .update(<String, dynamic>{
              'status': PaymentStatus.sudahDibayar.value,
            })
            .eq('order_id', trimmedId)
            .eq('status', PaymentStatus.belumDibayar.value)
            .select(_paymentColumns)
            .maybeSingle()
            .timeout(_requestTimeout);

        if (updatedRow == null) {
          final latest = await _queryPaymentByOrderId(trimmedId);
          if (latest != null && latest.isPaid) {
            throw const PaymentFailureException(
              'Pembayaran tunai sudah dikonfirmasi sebelumnya.',
            );
          }
          throw const PaymentFailureException(
            'Pembayaran tidak dapat dikonfirmasi karena status pesanan atau hak akses tidak memenuhi syarat.',
            isPermissionDenied: true,
          );
        }

        return Payment.fromJson(Map<String, dynamic>.from(updatedRow));
      },
      fallbackMessage:
          'Gagal mengonfirmasi pembayaran tunai. Periksa koneksi jaringan Anda.',
    );
  }

  Future<Payment?> _queryPaymentByOrderId(String orderId) async {
    final row = await _supabase
        .from('payments')
        .select(_paymentColumns)
        .eq('order_id', orderId)
        .maybeSingle()
        .timeout(_requestTimeout);

    if (row == null) {
      return null;
    }
    return Payment.fromJson(Map<String, dynamic>.from(row));
  }

  Future<T> _execute<T>(
    Future<T> Function() action, {
    required String fallbackMessage,
  }) async {
    try {
      return await action();
    } on PaymentFailureException {
      rethrow;
    } on TimeoutException {
      throw const PaymentFailureException(
        'Permintaan ke server melebihi batas waktu. Periksa koneksi internet Anda dan coba lagi.',
      );
    } on FormatException catch (error) {
      throw PaymentFailureException(error.message);
    } on PostgrestException catch (error) {
      throw PaymentFailureException(
        _mapPostgrestError(error),
        isPermissionDenied: _isPermissionPostgrestError(error),
      );
    } catch (_) {
      throw PaymentFailureException(fallbackMessage);
    }
  }

  bool _isPermissionPostgrestError(PostgrestException error) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();
    return code == '42501' ||
        message.contains('row-level security') ||
        message.contains('permission denied') ||
        message.contains('only active petugas');
  }

  String _mapPostgrestError(PostgrestException error) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();

    if (_isPermissionPostgrestError(error)) {
      return 'Akses ditolak. Anda tidak memiliki izin untuk operasi pembayaran ini.';
    }
    if (message.contains('already') ||
        message.contains('cannot be modified or re-confirmed')) {
      return 'Pembayaran tunai sudah dikonfirmasi dan tidak dapat diubah lagi.';
    }
    if (message.contains('rejected or completed order')) {
      return 'Pembayaran tidak dapat dikonfirmasi pada pesanan yang sudah Ditolak atau Selesai.';
    }
    if (message.contains('empty order without items')) {
      return 'Pembayaran tidak dapat dikonfirmasi untuk pesanan tanpa item layanan.';
    }
    if (message.contains('amount, and method cannot be modified')) {
      return 'Nominal dan metode pembayaran tidak dapat diubah dari aplikasi.';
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
    return 'Gagal memproses data pembayaran di server. Silakan coba lagi.';
  }
}
