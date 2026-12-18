import 'package:flutter/foundation.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';

/// Provider untuk mengelola riwayat pesanan, filter status, serta detail
/// pesanan milik Customer aktif sesuai pola Screen → Provider → Repository.
class CustomerOrderProvider extends ChangeNotifier {
  CustomerOrderProvider({required this._repository});

  final CustomerOrderRepository _repository;

  List<CustomerOrderSummary> _orders = <CustomerOrderSummary>[];
  CustomerOrderDetail? _selectedOrder;
  OrderStatus? _selectedStatusFilter;
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _isLoadingDetail = false;
  bool _hasLoaded = false;
  bool _detailNotFound = false;
  String? _errorMessage;
  String? _detailErrorMessage;
  int _detailRequestToken = 0;
  bool _isDisposed = false;

  /// Seluruh daftar pesanan Customer yang telah dimuat.
  List<CustomerOrderSummary> get orders => List.unmodifiable(_orders);

  /// Daftar pesanan setelah menerapkan [selectedStatusFilter] di sisi tampilan.
  List<CustomerOrderSummary> get filteredOrders {
    final filter = _selectedStatusFilter;
    if (filter == null) {
      return List.unmodifiable(_orders);
    }
    return List.unmodifiable(
      _orders.where((summary) => summary.order.status == filter),
    );
  }

  CustomerOrderDetail? get selectedOrder => _selectedOrder;
  OrderStatus? get selectedStatusFilter => _selectedStatusFilter;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  bool get isLoadingDetail => _isLoadingDetail;
  bool get hasLoaded => _hasLoaded;
  bool get detailNotFound => _detailNotFound;
  String? get errorMessage => _errorMessage;
  String? get detailErrorMessage => _detailErrorMessage;
  bool get hasError => _errorMessage != null;
  bool get hasDetailError => _detailErrorMessage != null;

  /// Memuat daftar pesanan milik Customer yang sedang login.
  Future<bool> loadOrders() async {
    if (_isDisposed || _isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final fetched = await _repository.fetchCustomerOrders();
      if (_isDisposed) return false;

      _orders = _filterOwnedSummaries(fetched);
      _hasLoaded = true;
      return true;
    } on CustomerOrderFailureException catch (error) {
      if (_isDisposed) return false;
      _errorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage = 'Gagal memuat riwayat pesanan. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Memuat ulang daftar pesanan tanpa menghapus data lama apabila gagal.
  Future<bool> refreshOrders() async {
    if (_isDisposed || _isRefreshing || _isLoading) return false;

    _isRefreshing = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final fetched = await _repository.fetchCustomerOrders();
      if (_isDisposed) return false;

      _orders = _filterOwnedSummaries(fetched);
      _hasLoaded = true;
      return true;
    } on CustomerOrderFailureException catch (error) {
      if (_isDisposed) return false;
      _errorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage = 'Gagal memperbarui riwayat pesanan. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isRefreshing = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Memuat detail pesanan berdasarkan [orderId] sambil mencegah race condition
  /// jika Customer berpindah antar pesanan dengan cepat.
  Future<bool> loadOrderDetail(String orderId) async {
    if (_isDisposed) return false;

    final trimmedId = orderId.trim();
    final requestToken = ++_detailRequestToken;

    _isLoadingDetail = true;
    _detailErrorMessage = null;
    _detailNotFound = false;
    if (_selectedOrder?.order.id != trimmedId) {
      _selectedOrder = null;
    }
    _safeNotifyListeners();

    if (trimmedId.isEmpty) {
      _isLoadingDetail = false;
      _detailNotFound = true;
      _safeNotifyListeners();
      return false;
    }

    try {
      final detail = await _repository.fetchCustomerOrderDetail(trimmedId);
      if (_isDisposed || requestToken != _detailRequestToken) return false;

      if (detail == null) {
        _selectedOrder = null;
        _detailNotFound = true;
        return false;
      }

      final activeCustomerId = _repository.currentCustomerId;
      if (activeCustomerId != null &&
          activeCustomerId.isNotEmpty &&
          detail.order.customerId != activeCustomerId) {
        _selectedOrder = null;
        _detailNotFound = true;
        return false;
      }

      _selectedOrder = detail;
      _detailNotFound = false;
      return true;
    } on CustomerOrderFailureException catch (error) {
      if (_isDisposed || requestToken != _detailRequestToken) return false;
      _detailErrorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed || requestToken != _detailRequestToken) return false;
      _detailErrorMessage = 'Gagal memuat detail pesanan. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed && requestToken == _detailRequestToken) {
        _isLoadingDetail = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Mengubah filter status tampilan tanpa memodifikasi data asli [orders].
  void filterOrders(OrderStatus? status) {
    if (_isDisposed || _selectedStatusFilter == status) return;
    _selectedStatusFilter = status;
    _safeNotifyListeners();
  }

  void clearError() {
    if (_isDisposed) return;
    if (_errorMessage == null && _detailErrorMessage == null) return;
    _errorMessage = null;
    _detailErrorMessage = null;
    _safeNotifyListeners();
  }

  void clearSelectedOrder() {
    if (_isDisposed) return;
    _detailRequestToken++;
    _selectedOrder = null;
    _detailErrorMessage = null;
    _detailNotFound = false;
    _isLoadingDetail = false;
    _safeNotifyListeners();
  }

  /// Mengosongkan seluruh state riwayat & detail pesanan saat logout atau ganti akun.
  void reset() {
    if (_isDisposed) return;
    _detailRequestToken++;
    _orders = <CustomerOrderSummary>[];
    _selectedOrder = null;
    _selectedStatusFilter = null;
    _isLoading = false;
    _isRefreshing = false;
    _isLoadingDetail = false;
    _hasLoaded = false;
    _detailNotFound = false;
    _errorMessage = null;
    _detailErrorMessage = null;
    _safeNotifyListeners();
  }

  List<CustomerOrderSummary> _filterOwnedSummaries(
    List<CustomerOrderSummary> items,
  ) {
    final activeCustomerId = _repository.currentCustomerId;
    if (activeCustomerId == null || activeCustomerId.isEmpty) {
      return List<CustomerOrderSummary>.from(items);
    }
    return items
        .where((item) => item.order.customerId == activeCustomerId)
        .toList();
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
