import 'package:flutter/foundation.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/repositories/admin_report_repository.dart';

/// Provider pusat pemantauan Admin untuk mengelola state rekapitulasi
/// dashboard, daftar seluruh pesanan, detail read-only, serta penghapusan
/// pesanan kosong `Menunggu Konfirmasi` sesuai pola
/// Screen → Provider → Repository → Supabase.
///
/// Tidak menyediakan aksi perubahan status operasional maupun konfirmasi
/// pembayaran (kewenangan khusus Petugas Laundry).
class AdminDashboardProvider extends ChangeNotifier {
  AdminDashboardProvider({required this._repository});

  final AdminReportRepository _repository;

  AdminDashboardSummary? _summary;
  List<AdminOrderSummary> _orders = <AdminOrderSummary>[];
  AdminOrderDetail? _selectedOrder;
  OrderStatus? _selectedStatusFilter;

  bool _isLoadingDashboard = false;
  bool _isRefreshingDashboard = false;
  bool _hasLoadedDashboard = false;
  String? _dashboardErrorMessage;

  bool _isLoadingOrders = false;
  bool _isRefreshingOrders = false;
  bool _hasLoadedOrders = false;
  String? _ordersErrorMessage;

  bool _isLoadingDetail = false;
  bool _detailNotFound = false;
  String? _detailErrorMessage;

  bool _isDeletingOrder = false;
  String? _deletingOrderId;
  String? _actionErrorMessage;
  String? _actionSuccessMessage;

  int _detailRequestToken = 0;
  bool _isDisposed = false;

  AdminDashboardSummary? get summary => _summary;
  List<AdminOrderSummary> get orders => List.unmodifiable(_orders);

  List<AdminOrderSummary> get filteredOrders {
    final filter = _selectedStatusFilter;
    if (filter == null) {
      return List.unmodifiable(_orders);
    }
    return List.unmodifiable(
      _orders.where((summary) => summary.order.status == filter),
    );
  }

  AdminOrderDetail? get selectedOrder => _selectedOrder;
  OrderStatus? get selectedStatusFilter => _selectedStatusFilter;

  bool get isLoadingDashboard => _isLoadingDashboard;
  bool get isRefreshingDashboard => _isRefreshingDashboard;
  bool get hasLoadedDashboard => _hasLoadedDashboard;
  String? get dashboardErrorMessage => _dashboardErrorMessage;
  bool get hasDashboardError => _dashboardErrorMessage != null;

  bool get isLoadingOrders => _isLoadingOrders;
  bool get isRefreshingOrders => _isRefreshingOrders;
  bool get hasLoadedOrders => _hasLoadedOrders;
  String? get ordersErrorMessage => _ordersErrorMessage;
  bool get hasOrdersError => _ordersErrorMessage != null;

  bool get isLoadingDetail => _isLoadingDetail;
  bool get detailNotFound => _detailNotFound;
  String? get detailErrorMessage => _detailErrorMessage;
  bool get hasDetailError => _detailErrorMessage != null;

  bool get isDeletingOrder => _isDeletingOrder;
  String? get deletingOrderId => _deletingOrderId;
  String? get actionErrorMessage => _actionErrorMessage;
  String? get actionSuccessMessage => _actionSuccessMessage;

  bool get isDashboardEmpty => _summary?.isEmpty ?? false;

  /// Memuat rekapitulasi jumlah pesanan per status dan ringkasan pembayaran.
  Future<bool> loadDashboard() async {
    if (_isDisposed || _isLoadingDashboard) return false;

    _isLoadingDashboard = true;
    _dashboardErrorMessage = null;
    _safeNotifyListeners();

    try {
      final fetched = await _repository.fetchDashboardSummary();
      if (_isDisposed) return false;

      _summary = fetched;
      _hasLoadedDashboard = true;
      return true;
    } on AdminReportFailureException catch (error) {
      if (_isDisposed) return false;
      _dashboardErrorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _dashboardErrorMessage =
          'Gagal memuat ringkasan dashboard. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoadingDashboard = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Memuat ulang rekapitulasi dashboard tanpa menghapus data lama bila gagal.
  Future<bool> refreshDashboard() async {
    if (_isDisposed || _isRefreshingDashboard || _isLoadingDashboard) {
      return false;
    }

    _isRefreshingDashboard = true;
    _dashboardErrorMessage = null;
    _safeNotifyListeners();

    try {
      final fetched = await _repository.fetchDashboardSummary();
      if (_isDisposed) return false;

      _summary = fetched;
      _hasLoadedDashboard = true;
      return true;
    } on AdminReportFailureException catch (error) {
      if (_isDisposed) return false;
      _dashboardErrorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _dashboardErrorMessage =
          'Gagal memperbarui ringkasan dashboard. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isRefreshingDashboard = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Memuat seluruh daftar pesanan untuk pemantauan Admin.
  Future<bool> loadOrders() async {
    if (_isDisposed || _isLoadingOrders) return false;

    _isLoadingOrders = true;
    _ordersErrorMessage = null;
    _safeNotifyListeners();

    try {
      final fetched = await _repository.fetchAllOrders();
      if (_isDisposed) return false;

      _orders = fetched;
      _hasLoadedOrders = true;
      return true;
    } on AdminReportFailureException catch (error) {
      if (_isDisposed) return false;
      _ordersErrorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _ordersErrorMessage = 'Gagal memuat daftar pesanan. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoadingOrders = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Memuat ulang daftar pesanan tanpa menghapus data lama apabila gagal.
  Future<bool> refreshOrders() async {
    if (_isDisposed || _isRefreshingOrders || _isLoadingOrders) return false;

    _isRefreshingOrders = true;
    _ordersErrorMessage = null;
    _safeNotifyListeners();

    try {
      final fetched = await _repository.fetchAllOrders();
      if (_isDisposed) return false;

      _orders = fetched;
      _hasLoadedOrders = true;
      return true;
    } on AdminReportFailureException catch (error) {
      if (_isDisposed) return false;
      _ordersErrorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _ordersErrorMessage =
          'Gagal memperbarui daftar pesanan. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isRefreshingOrders = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Memuat detail lengkap satu pesanan untuk tampilan read-only Admin.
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
      final detail = await _repository.fetchOrderDetail(trimmedId);
      if (_isDisposed || requestToken != _detailRequestToken) return false;

      if (detail == null) {
        _selectedOrder = null;
        _detailNotFound = true;
        return false;
      }

      _selectedOrder = detail;
      _detailNotFound = false;
      return true;
    } on AdminReportFailureException catch (error) {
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

  /// Menghapus pesanan kosong yang masih berstatus `Menunggu Konfirmasi`
  /// sesuai PRD 7.2 melalui validasi ulang pada [AdminReportRepository], lalu
  /// memperbarui daftar pesanan dan rekapitulasi dashboard.
  Future<bool> deleteEmptyOrder(String orderId) async {
    if (_isDisposed || _isDeletingOrder) return false;

    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      _actionErrorMessage = 'ID pesanan tidak valid.';
      _actionSuccessMessage = null;
      _safeNotifyListeners();
      return false;
    }

    _isDeletingOrder = true;
    _deletingOrderId = trimmedId;
    _actionErrorMessage = null;
    _actionSuccessMessage = null;
    _safeNotifyListeners();

    try {
      await _repository.deleteEmptyOrder(trimmedId);
      if (_isDisposed) return false;

      _orders = _orders
          .where((summary) => summary.order.id != trimmedId)
          .toList();
      if (_selectedOrder?.order.id == trimmedId) {
        _selectedOrder = null;
      }

      // Sinkronkan ulang daftar pesanan & rekapitulasi dashboard dari server.
      await _syncAfterOrderDeletion();
      if (_isDisposed) return false;

      _actionSuccessMessage = 'Pesanan kosong berhasil dihapus.';
      return true;
    } on AdminReportFailureException catch (error) {
      if (_isDisposed) return false;
      _actionErrorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _actionErrorMessage =
          'Gagal menghapus pesanan kosong. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isDeletingOrder = false;
        _deletingOrderId = null;
        _safeNotifyListeners();
      }
    }
  }

  Future<void> _syncAfterOrderDeletion() async {
    try {
      final latestOrders = await _repository.fetchAllOrders();
      if (_isDisposed) return;
      _orders = latestOrders;
      _hasLoadedOrders = true;
      _ordersErrorMessage = null;
    } catch (_) {
      // Tetap pertahankan daftar yang sudah dihapus secara lokal bila refresh gagal.
    }

    try {
      final latestSummary = await _repository.fetchDashboardSummary();
      if (_isDisposed) return;
      _summary = latestSummary;
      _hasLoadedDashboard = true;
      _dashboardErrorMessage = null;
    } catch (_) {
      // Rekapitulasi akan dimuat ulang saat dashboard dibuka kembali.
    }
  }

  void filterOrders(OrderStatus? status) {
    if (_isDisposed || _selectedStatusFilter == status) return;
    _selectedStatusFilter = status;
    _safeNotifyListeners();
  }

  void clearSelectedOrder() {
    if (_isDisposed) return;
    _detailRequestToken++;
    _selectedOrder = null;
    _detailNotFound = false;
    _detailErrorMessage = null;
    _isLoadingDetail = false;
    _safeNotifyListeners();
  }

  void clearMessages() {
    if (_isDisposed) return;
    if (_actionErrorMessage == null &&
        _actionSuccessMessage == null &&
        _dashboardErrorMessage == null &&
        _ordersErrorMessage == null &&
        _detailErrorMessage == null) {
      return;
    }
    _actionErrorMessage = null;
    _actionSuccessMessage = null;
    _dashboardErrorMessage = null;
    _ordersErrorMessage = null;
    _detailErrorMessage = null;
    _safeNotifyListeners();
  }

  /// Mengosongkan seluruh state laporan dan pesanan Admin saat logout atau ganti akun.
  void reset() {
    if (_isDisposed) return;
    _detailRequestToken++;
    _summary = null;
    _orders = <AdminOrderSummary>[];
    _selectedOrder = null;
    _selectedStatusFilter = null;
    _isLoadingDashboard = false;
    _isRefreshingDashboard = false;
    _hasLoadedDashboard = false;
    _dashboardErrorMessage = null;
    _isLoadingOrders = false;
    _isRefreshingOrders = false;
    _hasLoadedOrders = false;
    _ordersErrorMessage = null;
    _isLoadingDetail = false;
    _detailNotFound = false;
    _detailErrorMessage = null;
    _isDeletingOrder = false;
    _deletingOrderId = null;
    _actionErrorMessage = null;
    _actionSuccessMessage = null;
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
