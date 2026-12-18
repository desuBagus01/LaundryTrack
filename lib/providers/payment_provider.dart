import 'package:flutter/foundation.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/payment.dart';
import 'package:laundry_track/repositories/payment_repository.dart';

/// Provider terdedikasi untuk mengelola state pembayaran tunai (pembacaan status
/// bagi Customer/Petugas dan konfirmasi satu arah bagi Petugas) sesuai pola
/// Screen/Widget → Provider → Repository → Supabase.
class PaymentProvider extends ChangeNotifier {
  PaymentProvider({required this._repository});

  final PaymentRepository _repository;

  String? _activeOrderId;
  Payment? _payment;
  bool _isLoading = false;
  bool _isConfirming = false;
  bool _hasLoaded = false;
  bool _isPermissionDenied = false;
  String? _errorMessage;
  String? _successMessage;
  int _loadRequestToken = 0;
  bool _isDisposed = false;

  String? get activeOrderId => _activeOrderId;
  Payment? get payment => _payment;
  bool get isLoading => _isLoading;
  bool get isConfirming => _isConfirming;
  bool get hasLoaded => _hasLoaded;
  bool get isPermissionDenied => _isPermissionDenied;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  bool get hasError => _errorMessage != null;
  bool get hasSuccess => _successMessage != null;

  /// Bernilai `true` hanya apabila data pembayaran di database benar-benar
  /// berstatus `Sudah Dibayar`.
  bool get isPaid => _payment?.isPaid ?? false;

  /// Status pembayaran efektif untuk ditampilkan di UI (`Belum Dibayar` bila
  /// record pembayaran belum tersedia/belum dibayar).
  PaymentStatus get effectiveStatus =>
      _payment?.status ?? PaymentStatus.belumDibayar;

  /// Menentukan apakah kondisi pesanan saat ini memperbolehkan konfirmasi
  /// pembayaran tunai oleh Petugas sesuai state machine T09 dan trigger DB.
  static bool isOrderEligibleForConfirmation(OrderStatus orderStatus) {
    return orderStatus != OrderStatus.menungguKonfirmasi &&
        orderStatus != OrderStatus.ditolak &&
        orderStatus != OrderStatus.selesai;
  }

  /// Memuat informasi pembayaran terbaru untuk [orderId].
  Future<bool> loadPayment(String orderId) async {
    if (_isDisposed) return false;

    final trimmedOrderId = orderId.trim();
    final requestToken = ++_loadRequestToken;

    if (_activeOrderId != trimmedOrderId) {
      _activeOrderId = trimmedOrderId;
      _payment = null;
      _hasLoaded = false;
      _errorMessage = null;
      _successMessage = null;
      _isPermissionDenied = false;
    }

    if (trimmedOrderId.isEmpty) {
      _isLoading = false;
      _hasLoaded = true;
      _errorMessage = 'ID pesanan tidak valid.';
      _safeNotifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _isPermissionDenied = false;
    _safeNotifyListeners();

    try {
      final fetched = await _repository.fetchPaymentByOrderId(trimmedOrderId);
      if (_isDisposed || requestToken != _loadRequestToken) return false;

      _payment = fetched;
      _hasLoaded = true;
      return true;
    } on PaymentFailureException catch (error) {
      if (_isDisposed || requestToken != _loadRequestToken) return false;
      _errorMessage = error.message;
      _isPermissionDenied = error.isPermissionDenied;
      return false;
    } catch (_) {
      if (_isDisposed || requestToken != _loadRequestToken) return false;
      _errorMessage = 'Gagal memuat informasi pembayaran. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed && requestToken == _loadRequestToken) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Memuat ulang status pembayaran terbaru dari database.
  Future<bool> refreshPayment(String orderId) => loadPayment(orderId);

  /// Mengonfirmasi pembayaran tunai satu arah (`Belum Dibayar` → `Sudah Dibayar`).
  ///
  /// Tidak mengubah status pembayaran secara optimistis; state hanya diperbarui
  /// setelah database mengembalikan transaksi yang telah terkonfirmasi.
  Future<bool> confirmCashPayment(
    String orderId, {
    OrderStatus? currentOrderStatus,
    bool allowConfirmAction = true,
  }) async {
    if (_isDisposed || _isConfirming) return false;

    final trimmedOrderId = orderId.trim();
    if (!allowConfirmAction) {
      _setError(
        'Akses ditolak. Customer tidak memiliki izin mengonfirmasi pembayaran.',
        isPermissionDenied: true,
      );
      return false;
    }

    if (trimmedOrderId.isEmpty) {
      _setError('ID pesanan tidak valid.');
      return false;
    }

    if (_activeOrderId == trimmedOrderId && isPaid) {
      _setError(
        'Pembayaran tunai sudah dikonfirmasi dan tidak dapat dikonfirmasi ulang.',
      );
      return false;
    }

    if (currentOrderStatus != null &&
        !isOrderEligibleForConfirmation(currentOrderStatus)) {
      _setError(
        'Pembayaran tunai belum atau tidak dapat dikonfirmasi pada status pesanan "${currentOrderStatus.value}".',
      );
      return false;
    }

    _isConfirming = true;
    _errorMessage = null;
    _successMessage = null;
    _isPermissionDenied = false;
    _safeNotifyListeners();

    try {
      final confirmed = await _repository.confirmCashPayment(trimmedOrderId);
      if (_isDisposed) return false;

      if (!confirmed.isPaid) {
        _errorMessage =
            'Status pembayaran dari server belum terkonfirmasi sebagai Sudah Dibayar.';
        return false;
      }

      _activeOrderId = trimmedOrderId;
      _payment = confirmed;
      _hasLoaded = true;
      _successMessage = 'Pembayaran tunai berhasil dikonfirmasi.';
      return true;
    } on PaymentFailureException catch (error) {
      if (_isDisposed) return false;
      _errorMessage = error.message;
      _isPermissionDenied = error.isPermissionDenied;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage =
          'Gagal mengonfirmasi pembayaran tunai. Silakan coba kembali.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isConfirming = false;
        _safeNotifyListeners();
      }
    }
  }

  void clearMessages() {
    if (_isDisposed || (_errorMessage == null && _successMessage == null)) {
      return;
    }
    _errorMessage = null;
    _successMessage = null;
    _safeNotifyListeners();
  }

  /// Mengosongkan seluruh state pembayaran saat logout atau berganti akun.
  void reset() {
    if (_isDisposed) return;
    _loadRequestToken++;
    _activeOrderId = null;
    _payment = null;
    _isLoading = false;
    _isConfirming = false;
    _hasLoaded = false;
    _isPermissionDenied = false;
    _errorMessage = null;
    _successMessage = null;
    _safeNotifyListeners();
  }

  void _setError(String message, {bool isPermissionDenied = false}) {
    if (_isDisposed) return;
    _successMessage = null;
    _errorMessage = message;
    _isPermissionDenied = isPermissionDenied;
    _safeNotifyListeners();
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
