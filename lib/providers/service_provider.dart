import 'package:flutter/foundation.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/repositories/service_repository.dart';

/// Provider untuk mengelola katalog layanan Customer serta operasi CRUD dan
/// soft-delete layanan oleh Admin sesuai pola Screen → Provider → Repository.
class ServiceProvider extends ChangeNotifier {
  ServiceProvider({required this._serviceRepository});

  final ServiceRepository _serviceRepository;

  List<LaundryService> _services = <LaundryService>[];
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _hasLoaded = false;
  String? _updatingServiceId;
  String? _errorMessage;
  bool _isDisposed = false;

  /// Daftar seluruh layanan yang saat ini dimuat di state.
  List<LaundryService> get services => List.unmodifiable(_services);

  /// Daftar layanan aktif (`isActive == true`), aman untuk katalog Customer.
  List<LaundryService> get activeServices =>
      List.unmodifiable(_services.where((service) => service.isActive));

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  bool get hasLoaded => _hasLoaded;
  String? get updatingServiceId => _updatingServiceId;
  String? get errorMessage => _errorMessage;
  bool get hasError => _errorMessage != null;

  bool isUpdatingService(String id) =>
      _isSubmitting && _updatingServiceId == id;

  /// Mengambil daftar layanan aktif untuk halaman katalog Customer.
  Future<bool> loadActiveServices() {
    return _loadServices(
      _serviceRepository.fetchActiveServices,
      fallbackErrorMessage: 'Gagal memuat katalog layanan. Silakan coba lagi.',
    );
  }

  /// Mengambil seluruh layanan (aktif dan nonaktif) untuk halaman Admin.
  Future<bool> loadAllServices() {
    return _loadServices(
      _serviceRepository.fetchAllServices,
      fallbackErrorMessage: 'Gagal memuat daftar layanan. Silakan coba lagi.',
    );
  }

  Future<bool> _loadServices(
    Future<List<LaundryService>> Function() loader, {
    required String fallbackErrorMessage,
  }) async {
    if (_isDisposed || _isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final result = await loader();
      if (_isDisposed) return false;

      _services = _sortedServices(result);
      _hasLoaded = true;
      return true;
    } on ServiceFailureException catch (error) {
      if (_isDisposed) return false;
      _errorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage = fallbackErrorMessage;
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Menambahkan layanan baru dan langsung memperbarui daftar layanan di state.
  Future<bool> createService({
    required String name,
    String? description,
    required String unit,
    required double price,
    bool isActive = true,
  }) async {
    return _runMutation(
      action: () async {
        final created = await _serviceRepository.createService(
          name: name,
          description: description,
          unit: unit,
          price: price,
          isActive: isActive,
        );
        if (_isDisposed) return false;
        _services = _sortedServices(<LaundryService>[..._services, created]);
        return true;
      },
      fallbackErrorMessage: 'Gagal menambahkan layanan. Silakan coba lagi.',
    );
  }

  /// Memperbarui data layanan dan langsung merefleksikan perubahan di state.
  Future<bool> updateService({
    required String id,
    required String name,
    String? description,
    required String unit,
    required double price,
    required bool isActive,
  }) async {
    return _runMutation(
      targetId: id,
      action: () async {
        final updated = await _serviceRepository.updateService(
          id: id,
          name: name,
          description: description,
          unit: unit,
          price: price,
          isActive: isActive,
        );
        if (_isDisposed) return false;
        _replaceServiceInState(updated);
        return true;
      },
      fallbackErrorMessage: 'Gagal memperbarui layanan. Silakan coba lagi.',
    );
  }

  /// Mengaktifkan atau menonaktifkan layanan (soft delete melalui `is_active`).
  Future<bool> toggleServiceStatus({
    required String id,
    required bool isActive,
  }) async {
    return _runMutation(
      targetId: id,
      action: () async {
        final updated = await _serviceRepository.toggleServiceStatus(
          id: id,
          isActive: isActive,
        );
        if (_isDisposed) return false;
        _replaceServiceInState(updated);
        return true;
      },
      fallbackErrorMessage: 'Gagal mengubah status layanan. Silakan coba lagi.',
    );
  }

  Future<bool> _runMutation({
    String? targetId,
    required Future<bool> Function() action,
    required String fallbackErrorMessage,
  }) async {
    if (_isDisposed || _isSubmitting) return false;

    _isSubmitting = true;
    _updatingServiceId = targetId;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      return await action();
    } on ServiceFailureException catch (error) {
      if (_isDisposed) return false;
      _errorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage = fallbackErrorMessage;
      return false;
    } finally {
      if (!_isDisposed) {
        _isSubmitting = false;
        _updatingServiceId = null;
        _safeNotifyListeners();
      }
    }
  }

  void _replaceServiceInState(LaundryService updated) {
    final index = _services.indexWhere((item) => item.id == updated.id);
    if (index == -1) {
      _services = _sortedServices(<LaundryService>[..._services, updated]);
    } else {
      final next = List<LaundryService>.from(_services);
      next[index] = updated;
      _services = _sortedServices(next);
    }
  }

  List<LaundryService> _sortedServices(List<LaundryService> items) {
    final sorted = List<LaundryService>.from(items);
    sorted.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return sorted;
  }

  /// Menghapus pesan error terakhir pada state.
  void clearError() {
    if (_isDisposed || _errorMessage == null) return;
    _errorMessage = null;
    _safeNotifyListeners();
  }

  /// Mengosongkan seluruh state layanan saat pengguna logout atau berganti akun.
  void reset() {
    if (_isDisposed) return;
    _services = <LaundryService>[];
    _isLoading = false;
    _isSubmitting = false;
    _hasLoaded = false;
    _updatingServiceId = null;
    _errorMessage = null;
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
