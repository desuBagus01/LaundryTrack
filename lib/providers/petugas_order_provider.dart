import 'package:flutter/foundation.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/repositories/petugas_order_repository.dart';

/// Provider operasional Petugas Laundry untuk mengelola antrean pesanan,
/// detail pesanan, konfirmasi/penolakan, catatan petugas, penimbangan, dan
/// transisi status sesuai pola Screen → Provider → Repository → Supabase.
class PetugasOrderProvider extends ChangeNotifier {
  PetugasOrderProvider({required this._repository});

  final PetugasOrderRepository _repository;

  List<PetugasOrderSummary> _orders = <PetugasOrderSummary>[];
  PetugasOrderDetail? _selectedOrder;
  OrderStatus? _statusFilter;

  bool _isLoadingOrders = false;
  bool _isRefreshingOrders = false;
  bool _isLoadingDetail = false;
  bool _isOperating = false;
  bool _hasLoadedOrders = false;
  bool _detailNotFound = false;

  String? _ordersErrorMessage;
  String? _detailErrorMessage;
  String? _actionErrorMessage;
  String? _actionSuccessMessage;
  bool _isDisposed = false;

  List<PetugasOrderSummary> get orders => List.unmodifiable(_orders);

  List<PetugasOrderSummary> get filteredOrders {
    if (_statusFilter == null) {
      return List.unmodifiable(_orders);
    }
    return List.unmodifiable(
      _orders.where((summary) => summary.order.status == _statusFilter),
    );
  }

  PetugasOrderDetail? get selectedOrder => _selectedOrder;
  OrderStatus? get statusFilter => _statusFilter;

  bool get isLoadingOrders => _isLoadingOrders;
  bool get isRefreshingOrders => _isRefreshingOrders;
  bool get isLoadingDetail => _isLoadingDetail;
  bool get isOperating => _isOperating;
  bool get hasLoadedOrders => _hasLoadedOrders;
  bool get detailNotFound => _detailNotFound;

  String? get ordersErrorMessage => _ordersErrorMessage;
  String? get detailErrorMessage => _detailErrorMessage;
  String? get actionErrorMessage => _actionErrorMessage;
  String? get actionSuccessMessage => _actionSuccessMessage;

  bool get hasOrdersError => _ordersErrorMessage != null;
  bool get hasDetailError => _detailErrorMessage != null;

  int get pendingConfirmationCount => _orders
      .where((item) => item.order.status == OrderStatus.menungguKonfirmasi)
      .length;

  int get activeProcessingCount => _orders
      .where(
        (item) =>
            item.order.status != OrderStatus.menungguKonfirmasi &&
            item.order.status != OrderStatus.selesai &&
            item.order.status != OrderStatus.ditolak,
      )
      .length;

  /// Mengambil daftar antrean pesanan untuk halaman [PetugasOrdersScreen].
  Future<bool> loadOrders() {
    return _fetchOrders(isRefresh: false);
  }

  /// Memuat ulang daftar antrean pesanan (pull-to-refresh atau tombol refresh).
  Future<bool> refreshOrders() {
    return _fetchOrders(isRefresh: true);
  }

  Future<bool> _fetchOrders({required bool isRefresh}) async {
    if (_isDisposed || _isLoadingOrders || _isRefreshingOrders) return false;

    if (isRefresh && _hasLoadedOrders) {
      _isRefreshingOrders = true;
    } else {
      _isLoadingOrders = true;
    }
    _ordersErrorMessage = null;
    _safeNotifyListeners();

    try {
      final result = await _repository.fetchOrders();
      if (_isDisposed) return false;

      _orders = List<PetugasOrderSummary>.from(result);
      _hasLoadedOrders = true;
      return true;
    } on PetugasOrderFailureException catch (error) {
      if (_isDisposed) return false;
      _ordersErrorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _ordersErrorMessage = 'Gagal memuat antrean pesanan. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoadingOrders = false;
        _isRefreshingOrders = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Mengambil detail lengkap satu pesanan untuk [PetugasOrderDetailScreen].
  Future<bool> loadOrderDetail(String orderId) async {
    if (_isDisposed || _isLoadingDetail) return false;

    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      _selectedOrder = null;
      _detailNotFound = true;
      _detailErrorMessage = null;
      _safeNotifyListeners();
      return false;
    }

    _isLoadingDetail = true;
    _detailErrorMessage = null;
    _detailNotFound = false;
    _actionErrorMessage = null;
    _actionSuccessMessage = null;
    if (_selectedOrder?.order.id != trimmedId) {
      _selectedOrder = null;
    }
    _safeNotifyListeners();

    try {
      final detail = await _repository.fetchOrderDetail(trimmedId);
      if (_isDisposed) return false;

      if (detail == null) {
        _selectedOrder = null;
        _detailNotFound = true;
        return false;
      }

      _selectedOrder = detail;
      _detailNotFound = false;
      _syncSummaryFromDetail(detail);
      return true;
    } on PetugasOrderFailureException catch (error) {
      if (_isDisposed) return false;
      _detailErrorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _detailErrorMessage = 'Gagal memuat detail pesanan. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoadingDetail = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Menerima pesanan (`Menunggu Konfirmasi` → `Dikonfirmasi`).
  Future<bool> acceptOrder(String orderId) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      _setActionError('ID pesanan tidak valid.');
      return false;
    }

    final current = _selectedOrder;
    if (current != null &&
        current.order.id == trimmedId &&
        current.order.status != OrderStatus.menungguKonfirmasi) {
      _setActionError(
        'Pesanan tidak dapat diproses karena statusnya sudah berubah.',
      );
      return false;
    }

    return _runOperation(
      action: () async {
        final updated = await _repository.acceptOrder(trimmedId);
        if (_isDisposed) return false;
        _applyUpdatedDetail(updated);
        _actionSuccessMessage = 'Pesanan berhasil dikonfirmasi.';
        return true;
      },
      fallbackErrorMessage: 'Gagal mengonfirmasi pesanan. Silakan coba kembali.',
    );
  }

  /// Menolak pesanan (`Menunggu Konfirmasi` → `Ditolak`) dengan alasan wajib.
  Future<bool> rejectOrder(String orderId, String reason) async {
    final trimmedId = orderId.trim();
    final trimmedReason = reason.trim();

    if (trimmedId.isEmpty) {
      _setActionError('ID pesanan tidak valid.');
      return false;
    }
    if (trimmedReason.isEmpty) {
      _setActionError('Alasan penolakan wajib diisi.');
      return false;
    }

    final current = _selectedOrder;
    if (current != null &&
        current.order.id == trimmedId &&
        current.order.status != OrderStatus.menungguKonfirmasi) {
      _setActionError(
        'Pesanan tidak dapat ditolak karena statusnya sudah berubah.',
      );
      return false;
    }

    return _runOperation(
      action: () async {
        final updated = await _repository.rejectOrder(
          orderId: trimmedId,
          reason: trimmedReason,
        );
        if (_isDisposed) return false;
        _applyUpdatedDetail(updated);
        _actionSuccessMessage = 'Pesanan berhasil ditolak.';
        return true;
      },
      fallbackErrorMessage: 'Gagal menolak pesanan. Silakan coba kembali.',
    );
  }

  /// Memperbarui catatan internal petugas (`staff_notes`) tanpa menimpa `customer_notes`.
  Future<bool> updateStaffNotes(String orderId, String? notes) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      _setActionError('ID pesanan tidak valid.');
      return false;
    }

    final current = _selectedOrder;
    if (current != null &&
        current.order.id == trimmedId &&
        !current.canEditStaffNotes) {
      _setActionError(
        'Catatan petugas tidak dapat diubah pada pesanan yang sudah Selesai atau Ditolak.',
      );
      return false;
    }

    return _runOperation(
      action: () async {
        final updated = await _repository.updateStaffNotes(
          orderId: trimmedId,
          staffNotes: notes,
        );
        if (_isDisposed) return false;
        _applyUpdatedDetail(updated);
        _actionSuccessMessage = 'Catatan petugas berhasil disimpan.';
        return true;
      },
      fallbackErrorMessage:
          'Gagal menyimpan catatan petugas. Silakan coba kembali.',
    );
  }

  /// Menyimpan hasil penimbangan (`actual_qty` per item) lalu memuat ulang
  /// `subtotal` dan `final_total` hasil kalkulasi trigger database.
  Future<bool> updateActualQuantities(
    String orderId,
    Map<String, double> quantities,
  ) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      _setActionError('ID pesanan tidak valid.');
      return false;
    }
    if (quantities.isEmpty) {
      _setActionError('Masukkan minimal satu jumlah aktual hasil penimbangan.');
      return false;
    }

    for (final qty in quantities.values) {
      if (!qty.isFinite || qty < 0) {
        _setActionError('Jumlah aktual tidak boleh bernilai negatif.');
        return false;
      }
      if (qty <= 0) {
        _setActionError(
          'Jumlah aktual hasil penimbangan harus lebih besar dari 0.',
        );
        return false;
      }
    }

    final current = _selectedOrder;
    if (current != null &&
        current.order.id == trimmedId &&
        !current.canEditActualQuantities) {
      _setActionError(
        current.isPaymentConfirmed
            ? 'Hasil penimbangan tidak dapat diubah setelah pembayaran dikonfirmasi.'
            : 'Hasil penimbangan tidak dapat diubah pada tahap pesanan ini.',
      );
      return false;
    }

    return _runOperation(
      action: () async {
        final updated = await _repository.updateActualQuantities(
          orderId: trimmedId,
          actualQuantitiesByItemId: quantities,
        );
        if (_isDisposed) return false;
        _applyUpdatedDetail(updated);
        _actionSuccessMessage =
            'Hasil penimbangan berhasil disimpan dan total diperbarui.';
        return true;
      },
      fallbackErrorMessage:
          'Gagal menyimpan hasil penimbangan. Silakan coba kembali.',
    );
  }

  /// Memajukan status pesanan satu langkah mengikuti state machine resmi.
  ///
  /// Jika [explicitNextStatus] diberikan, status tersebut divalidasi harus
  /// merupakan transisi tunggal yang sah dari status saat ini.
  Future<bool> advanceOrderStatus(
    String orderId, {
    OrderStatus? explicitNextStatus,
  }) async {
    final trimmedId = orderId.trim();
    if (trimmedId.isEmpty) {
      _setActionError('ID pesanan tidak valid.');
      return false;
    }

    var current = _selectedOrder;
    if (current == null || current.order.id != trimmedId) {
      final loaded = await loadOrderDetail(trimmedId);
      if (!loaded || _isDisposed) return false;
      current = _selectedOrder;
    }

    if (current == null) {
      _setActionError('Detail pesanan tidak ditemukan.');
      return false;
    }

    if (current.order.status == OrderStatus.menungguKonfirmasi) {
      _setActionError(
        'Gunakan tombol Terima Pesanan atau Tolak Pesanan untuk pesanan baru.',
      );
      return false;
    }

    final expectedNext = OrderStatusStateMachine.nextStatusFor(
      current.order.status,
      current.order.deliveryMethod,
    );

    if (expectedNext == null) {
      _setActionError(
        'Pesanan sudah berada pada status akhir (${current.order.status.value}).',
      );
      return false;
    }

    if (explicitNextStatus != null && explicitNextStatus != expectedNext) {
      _setActionError(
        'Transisi status dari "${current.order.status.value}" ke "${explicitNextStatus.value}" tidak diizinkan.',
      );
      return false;
    }

    if (expectedNext == OrderStatus.selesai && !current.canCompleteOrder) {
      if (!current.hasHandoverProof) {
        _setActionError(
          'Pesanan belum dapat diselesaikan sebelum foto bukti penyerahan (T14) diunggah.',
        );
      } else {
        _setActionError(
          'Pesanan belum dapat diselesaikan sebelum pembayaran tunai (T10) dikonfirmasi.',
        );
      }
      return false;
    }

    final fromStatus = current.order.status;
    return _runOperation(
      action: () async {
        final updated = await _repository.advanceOrderStatus(
          orderId: trimmedId,
          expectedCurrentStatus: fromStatus,
          nextStatus: expectedNext,
        );
        if (_isDisposed) return false;
        _applyUpdatedDetail(updated);
        _actionSuccessMessage =
            'Status pesanan berhasil diperbarui ke "${updated.order.status.value}".';
        return true;
      },
      fallbackErrorMessage:
          'Gagal memperbarui status pesanan. Silakan coba kembali.',
    );
  }

  void setStatusFilter(OrderStatus? status) {
    if (_isDisposed || _statusFilter == status) return;
    _statusFilter = status;
    _safeNotifyListeners();
  }

  void clearActionMessages() {
    if (_isDisposed ||
        (_actionErrorMessage == null && _actionSuccessMessage == null)) {
      return;
    }
    _actionErrorMessage = null;
    _actionSuccessMessage = null;
    _safeNotifyListeners();
  }

  /// Mengosongkan seluruh state antrean & detail Petugas saat logout atau ganti akun.
  void reset() {
    if (_isDisposed) return;
    _orders = <PetugasOrderSummary>[];
    _selectedOrder = null;
    _statusFilter = null;
    _isLoadingOrders = false;
    _isRefreshingOrders = false;
    _isLoadingDetail = false;
    _isOperating = false;
    _hasLoadedOrders = false;
    _detailNotFound = false;
    _ordersErrorMessage = null;
    _detailErrorMessage = null;
    _actionErrorMessage = null;
    _actionSuccessMessage = null;
    _safeNotifyListeners();
  }

  Future<bool> _runOperation({
    required Future<bool> Function() action,
    required String fallbackErrorMessage,
  }) async {
    if (_isDisposed || _isOperating) return false;

    _isOperating = true;
    _actionErrorMessage = null;
    _actionSuccessMessage = null;
    _safeNotifyListeners();

    try {
      return await action();
    } on PetugasOrderFailureException catch (error) {
      if (_isDisposed) return false;
      _actionErrorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _actionErrorMessage = fallbackErrorMessage;
      return false;
    } finally {
      if (!_isDisposed) {
        _isOperating = false;
        _safeNotifyListeners();
      }
    }
  }

  void _applyUpdatedDetail(PetugasOrderDetail updated) {
    _selectedOrder = updated;
    _detailNotFound = false;
    _detailErrorMessage = null;
    _syncSummaryFromDetail(updated);
  }

  void _syncSummaryFromDetail(PetugasOrderDetail detail) {
    final index = _orders.indexWhere((item) => item.order.id == detail.order.id);
    if (index == -1) return;

    final serviceNames = <String>[];
    for (final item in detail.items) {
      if (!serviceNames.contains(item.serviceName)) {
        serviceNames.add(item.serviceName);
      }
    }

    final updatedSummary = PetugasOrderSummary(
      order: detail.order,
      customer: detail.customer ?? _orders[index].customer,
      itemCount: detail.items.length,
      serviceNames: serviceNames,
      payment: detail.payment ?? _orders[index].payment,
    );

    final nextOrders = List<PetugasOrderSummary>.from(_orders);
    nextOrders[index] = updatedSummary;
    _orders = nextOrders;
  }

  void _setActionError(String message) {
    if (_isDisposed) return;
    _actionSuccessMessage = null;
    _actionErrorMessage = message;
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
