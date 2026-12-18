import 'package:flutter/foundation.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/repositories/order_repository.dart';

/// Item sementara pada draft lokal pesanan Customer sebelum dikirim ke Supabase.
class OrderDraftItem {
  const OrderDraftItem({
    required this.service,
    required this.estimatedQty,
  });

  final LaundryService service;
  final double estimatedQty;

  /// Estimasi subtotal berdasarkan harga layanan dari database dan jumlah/berat.
  double get estimatedSubtotal =>
      double.parse((service.price * estimatedQty).toStringAsFixed(2));

  OrderDraftItem copyWith({
    LaundryService? service,
    double? estimatedQty,
  }) {
    return OrderDraftItem(
      service: service ?? this.service,
      estimatedQty: estimatedQty ?? this.estimatedQty,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is OrderDraftItem &&
        other.service == service &&
        other.estimatedQty == estimatedQty;
  }

  @override
  int get hashCode => Object.hash(service, estimatedQty);
}

/// Provider untuk mengelola draft pesanan lokal Customer, metode pengambilan,
/// informasi lokasi (T12), validasi sebelum kirim, pencegahan submit ganda,
/// serta penguncian draft setelah pesanan berhasil dikirim (US04-AC1..AC3).
class OrderDraftProvider extends ChangeNotifier {
  OrderDraftProvider({required OrderRepository orderRepository})
    : _orderRepository = orderRepository;

  final OrderRepository _orderRepository;

  List<OrderDraftItem> _items = <OrderDraftItem>[];
  DeliveryMethod _deliveryMethod = DeliveryMethod.ambilSendiri;
  LocationPoint _location = LocationPoint.empty;
  String _customerNotes = '';
  bool _isSubmitting = false;
  bool _isDraftLocked = false;
  OrderSubmissionResult? _submittedOrder;
  String? _errorMessage;
  String? _infoMessage;
  bool _isDisposed = false;

  /// Daftar item layanan pada draft lokal saat ini.
  List<OrderDraftItem> get items => List.unmodifiable(_items);

  int get itemCount => _items.length;

  bool get isEmpty => _items.isEmpty;

  double get totalQuantity => _items.fold<double>(
    0,
    (sum, item) => double.parse((sum + item.estimatedQty).toStringAsFixed(2)),
  );

  /// Estimasi total biaya seluruh item pada draft lokal.
  double get estimatedTotal {
    final total = _items.fold<double>(
      0,
      (sum, item) => sum + item.estimatedSubtotal,
    );
    return double.parse(total.toStringAsFixed(2));
  }

  DeliveryMethod get deliveryMethod => _deliveryMethod;

  bool get requiresAddress => _deliveryMethod == DeliveryMethod.diantarPetugas;

  LocationPoint get location => _location;

  String get customerNotes => _customerNotes;

  bool get isSubmitting => _isSubmitting;

  /// Bernilai `true` setelah pesanan berhasil dikirim ke Supabase sehingga
  /// draft tidak dapat diubah atau dikirim ulang (US04-AC3).
  bool get isDraftLocked => _isDraftLocked;

  bool get isSubmitted => _isDraftLocked && _submittedOrder != null;

  OrderSubmissionResult? get submittedOrder => _submittedOrder;

  String? get errorMessage => _errorMessage;

  String? get infoMessage => _infoMessage;

  bool get hasError => _errorMessage != null;

  bool containsService(String serviceId) =>
      _items.any((item) => item.service.id == serviceId);

  double quantityForService(String serviceId) {
    final index = _items.indexWhere((item) => item.service.id == serviceId);
    if (index == -1) return 0;
    return _items[index].estimatedQty;
  }

  /// Menambahkan layanan ke draft lokal.
  ///
  /// Jika layanan dengan `id` yang sama sudah ada di draft, jumlah estimasi
  /// ditambahkan secara akumulatif (tanpa membuat baris duplikat).
  bool addService(LaundryService service, {double quantity = 1.0}) {
    if (!_canMutateDraft()) return false;

    if (!service.isActive) {
      _setError('Layanan "${service.name}" sedang tidak aktif.');
      return false;
    }

    final normalizedQty = _normalizeQuantity(quantity);
    if (normalizedQty == null) {
      _setError('Jumlah atau estimasi berat harus lebih besar dari 0.');
      return false;
    }

    final existingIndex = _items.indexWhere(
      (item) => item.service.id == service.id,
    );
    final nextItems = List<OrderDraftItem>.from(_items);
    if (existingIndex == -1) {
      nextItems.add(
        OrderDraftItem(service: service, estimatedQty: normalizedQty),
      );
    } else {
      final current = nextItems[existingIndex];
      final combinedQty = _normalizeQuantity(
        current.estimatedQty + normalizedQty,
      );
      if (combinedQty == null) {
        _setError('Jumlah layanan tidak valid.');
        return false;
      }
      nextItems[existingIndex] = current.copyWith(
        service: service,
        estimatedQty: combinedQty,
      );
    }

    _items = nextItems;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();
    return true;
  }

  /// Memperbarui jumlah atau estimasi berat untuk layanan tertentu di draft.
  bool updateItemQuantity(String serviceId, double quantity) {
    if (!_canMutateDraft()) return false;

    final normalizedQty = _normalizeQuantity(quantity);
    if (normalizedQty == null) {
      _setError('Jumlah atau estimasi berat harus lebih besar dari 0.');
      return false;
    }

    final index = _items.indexWhere((item) => item.service.id == serviceId);
    if (index == -1) {
      _setError('Layanan tidak ditemukan dalam draft pesanan.');
      return false;
    }

    final nextItems = List<OrderDraftItem>.from(_items);
    nextItems[index] = nextItems[index].copyWith(estimatedQty: normalizedQty);
    _items = nextItems;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();
    return true;
  }

  /// Menambah jumlah/berat item pada draft sebesar [step].
  bool incrementItem(String serviceId, {double step = 1.0}) {
    final current = quantityForService(serviceId);
    if (current <= 0) return false;
    return updateItemQuantity(serviceId, current + step);
  }

  /// Mengurangi jumlah/berat item sebesar [step]; bila hasil `<= 0`, item
  /// dihapus dari draft.
  bool decrementItem(String serviceId, {double step = 1.0}) {
    if (!_canMutateDraft()) return false;
    final current = quantityForService(serviceId);
    if (current <= 0) return false;

    final nextQty = double.parse((current - step).toStringAsFixed(2));
    if (nextQty <= 0) {
      return removeItem(serviceId);
    }
    return updateItemQuantity(serviceId, nextQty);
  }

  /// Menghapus satu layanan dari draft lokal.
  bool removeItem(String serviceId) {
    if (!_canMutateDraft()) return false;

    final nextItems = _items
        .where((item) => item.service.id != serviceId)
        .toList();
    if (nextItems.length == _items.length) {
      return false;
    }

    _items = nextItems;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();
    return true;
  }

  /// Mengosongkan seluruh item pada draft lokal (tidak berlaku jika terkunci).
  bool clearDraft() {
    if (!_canMutateDraft()) return false;

    _items = <OrderDraftItem>[];
    _customerNotes = '';
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();
    return true;
  }

  /// Memilih metode pengambilan (`ambil_sendiri` atau `diantar_petugas`).
  bool setDeliveryMethod(DeliveryMethod method) {
    if (!_canMutateDraft()) return false;
    if (_deliveryMethod == method) return true;

    _deliveryMethod = method;
    _errorMessage = null;
    _safeNotifyListeners();
    return true;
  }

  /// Memperbarui data lokasi dari modul T12 (`LocationPickerSection`).
  bool updateLocation(LocationPoint point) {
    if (!_canMutateDraft()) return false;

    final sanitized = point.hasValidCoordinates
        ? LocationPoint(
            latitude: point.latitude,
            longitude: point.longitude,
            address: point.normalizedAddress,
          )
        : LocationPoint(address: point.normalizedAddress);

    if (_location == sanitized) return true;
    _location = sanitized;
    _errorMessage = null;
    _safeNotifyListeners();
    return true;
  }

  /// Memperbarui catatan opsional pelanggan untuk pesanan.
  bool updateCustomerNotes(String notes) {
    if (!_canMutateDraft()) return false;
    if (_customerNotes == notes) return true;

    _customerNotes = notes;
    _safeNotifyListeners();
    return true;
  }

  /// Menyinkronkan data layanan di draft bila katalog T04 diperbarui.
  void syncServicesFromCatalog(List<LaundryService> activeServices) {
    if (_isDisposed || _isDraftLocked || _isSubmitting || _items.isEmpty) {
      return;
    }

    final byId = <String, LaundryService>{
      for (final service in activeServices) service.id: service,
    };

    var changed = false;
    final updated = _items.map((item) {
      final fresh = byId[item.service.id];
      if (fresh != null && fresh != item.service) {
        changed = true;
        return item.copyWith(service: fresh);
      }
      return item;
    }).toList();

    if (changed) {
      _items = updated;
      _safeNotifyListeners();
    }
  }

  /// Memvalidasi seluruh syarat draft sebelum dikirim ke Supabase.
  String? validateBeforeSubmit({bool hasNetworkConnection = true}) {
    if (_isDraftLocked) {
      return 'Pesanan sudah berhasil dikirim dan tidak dapat diubah lagi.';
    }
    if (!hasNetworkConnection) {
      return 'Tidak ada koneksi internet. Periksa Wi-Fi atau data seluler Anda sebelum mengirim pesanan.';
    }
    if (_items.isEmpty) {
      return 'Pilih minimal satu layanan laundry sebelum mengirim pesanan.';
    }
    for (final item in _items) {
      if (!item.service.isActive) {
        return 'Layanan "${item.service.name}" sudah tidak aktif. Hapus atau ganti layanan tersebut.';
      }
      if (!item.estimatedQty.isFinite || item.estimatedQty <= 0) {
        return 'Jumlah atau estimasi berat untuk "${item.service.name}" tidak valid.';
      }
    }
    if (_deliveryMethod == DeliveryMethod.diantarPetugas &&
        !_location.hasAddress) {
      return 'Alamat pengantaran wajib diisi untuk metode Diantar oleh Petugas.';
    }
    return null;
  }

  /// Mengirim draft pesanan lokal ke Supabase melalui [OrderRepository].
  ///
  /// Mencegah pengiriman ganda saat [_isSubmitting] bernilai `true` dan
  /// mengunci serta membersihkan draft setelah server mengonfirmasi sukses.
  Future<bool> submitOrder({bool hasNetworkConnection = true}) async {
    if (_isDisposed || _isSubmitting) return false;
    if (_isDraftLocked) {
      _setError(
        'Pesanan sudah dikirim dan dikunci. Tidak dapat mengirim atau mengubah draft pesanan ini.',
      );
      return false;
    }

    final validationError = validateBeforeSubmit(
      hasNetworkConnection: hasNetworkConnection,
    );
    if (validationError != null) {
      _setError(validationError);
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();

    try {
      final isDelivery = _deliveryMethod == DeliveryMethod.diantarPetugas;
      final request = CreateOrderRequest(
        items: _items
            .map(
              (item) => OrderItemRequest(
                serviceId: item.service.id,
                estimatedQty: item.estimatedQty,
              ),
            )
            .toList(),
        deliveryMethod: _deliveryMethod,
        location: isDelivery ? _location : LocationPoint.empty,
        customerNotes: _customerNotes,
      );

      final result = await _orderRepository.createOrder(request);
      if (_isDisposed) return false;

      _submittedOrder = result;
      _items = <OrderDraftItem>[];
      _customerNotes = '';
      _location = LocationPoint.empty;
      _isDraftLocked = true;
      _errorMessage = null;
      _infoMessage =
          'Pesanan berhasil dikirim dengan status ${result.order.status.value}.';
      return true;
    } on OrderFailureException catch (error) {
      if (_isDisposed) return false;
      _errorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage = 'Gagal mengirim pesanan. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isSubmitting = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Membuka sesi draft baru yang terpisah apabila pengguna ingin membuat
  /// pesanan baru setelah pesanan sebelumnya selesai dikirim.
  void startNewOrder() {
    if (_isDisposed || _isSubmitting) return;

    _items = <OrderDraftItem>[];
    _deliveryMethod = DeliveryMethod.ambilSendiri;
    _location = LocationPoint.empty;
    _customerNotes = '';
    _isDraftLocked = false;
    _submittedOrder = null;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();
  }

  void clearMessages() {
    if (_isDisposed || (_errorMessage == null && _infoMessage == null)) return;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();
  }

  bool _canMutateDraft() {
    if (_isDisposed || _isSubmitting) return false;
    if (_isDraftLocked) {
      _setError(
        'Pesanan sudah dikirim dan dikunci. Draft tidak dapat diubah lagi.',
      );
      return false;
    }
    return true;
  }

  double? _normalizeQuantity(double value) {
    if (!value.isFinite || value <= 0) return null;
    final rounded = double.parse(value.toStringAsFixed(2));
    return rounded > 0 ? rounded : null;
  }

  void _setError(String message) {
    if (_isDisposed) return;
    _errorMessage = message;
    _infoMessage = null;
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

