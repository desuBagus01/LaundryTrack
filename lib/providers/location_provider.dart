import 'package:flutter/foundation.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/repositories/location_repository.dart';

/// Provider lintas peran untuk mengelola pengambilan koordinat GPS, fallback
/// alamat manual, validasi alamat pengantaran, dan pembukaan Maps eksternal
/// sesuai arsitektur Screen/Widget → Provider → Repository → Device API.
class LocationProvider extends ChangeNotifier {
  LocationProvider({
    required LocationRepository locationRepository,
    LocationPoint? initialLocation,
  }) : _locationRepository = locationRepository,
       _location = _sanitizeInitialLocation(initialLocation),
       _useManualAddress =
           initialLocation != null &&
           !initialLocation.hasValidCoordinates &&
           initialLocation.hasAddress;

  final LocationRepository _locationRepository;

  LocationPoint _location;
  bool _isLoading = false;
  bool _isOpeningMaps = false;
  bool _isGpsAvailable = true;
  bool _hasCheckedGps = false;
  LocationPermissionStatus _permissionStatus =
      LocationPermissionStatus.unableToDetermine;
  bool _useManualAddress;
  String? _errorMessage;
  String? _infoMessage;
  bool _isDisposed = false;

  static LocationPoint _sanitizeInitialLocation(LocationPoint? point) {
    if (point == null) return LocationPoint.empty;
    if (!point.hasValidCoordinates) {
      return LocationPoint(address: point.normalizedAddress);
    }
    return point;
  }

  /// Informasi lokasi saat ini (koordinat GPS dan/atau alamat manual).
  LocationPoint get location => _location;

  double? get latitude =>
      _location.hasValidCoordinates ? _location.latitude : null;

  double? get longitude =>
      _location.hasValidCoordinates ? _location.longitude : null;

  /// Alamat manual yang sudah dinormalisasi (di-trim), atau `null` jika kosong.
  String? get address => _location.normalizedAddress;

  /// Nilai mentah alamat untuk sinkronisasi dengan input teks UI.
  String get rawAddress => _location.address ?? '';

  bool get isLoading => _isLoading;
  bool get isOpeningMaps => _isOpeningMaps;
  bool get isGpsAvailable => _isGpsAvailable;
  bool get hasCheckedGps => _hasCheckedGps;
  LocationPermissionStatus get permissionStatus => _permissionStatus;
  bool get useManualAddress => _useManualAddress;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;
  bool get hasError => _errorMessage != null;
  bool get hasInfo => _infoMessage != null;

  bool get hasCoordinates => _location.hasValidCoordinates;
  bool get hasAddress => _location.hasAddress;
  bool get hasAnyLocation => !_location.isEmpty;
  bool get hasUsableLocationForMaps =>
      _location.hasValidCoordinates || _location.hasAddress;

  /// Mengambil koordinat GPS perangkat saat ini melalui [LocationRepository].
  ///
  /// Jika izin ditolak, ditolak permanen, atau GPS mati, koordinat diatur ke
  /// `null` dan mode fallback alamat manual diaktifkan agar pengguna tetap
  /// dapat mengisi alamat secara manual.
  Future<bool> fetchCurrentLocation() async {
    if (_isDisposed || _isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();

    try {
      final result = await _locationRepository.getCurrentLocation();
      if (_isDisposed) return false;

      _isGpsAvailable = result.isServiceEnabled;
      _hasCheckedGps = true;
      _permissionStatus = result.permissionStatus;

      switch (result.status) {
        case LocationFetchOutcomeStatus.success:
          final coords = result.coordinates;
          if (coords == null) {
            _applyFallbackState(
              'Koordinat GPS tidak tersedia. Anda tetap dapat mengisi alamat secara manual.',
            );
            return false;
          }
          _location = _location.copyWith(
            latitude: coords.latitude,
            longitude: coords.longitude,
          );
          _useManualAddress = false;
          _errorMessage = null;
          _infoMessage =
              'Lokasi GPS berhasil diperoleh (${_location.formattedCoordinates}).';
          return true;

        case LocationFetchOutcomeStatus.serviceDisabled:
          _applyFallbackState(
            result.message ??
                'Layanan GPS perangkat sedang tidak aktif. Aktifkan GPS atau isi alamat secara manual.',
          );
          return false;

        case LocationFetchOutcomeStatus.permissionDenied:
          _applyFallbackState(
            result.message ??
                'Izin lokasi ditolak. Anda tetap dapat mengisi alamat secara manual.',
          );
          return false;

        case LocationFetchOutcomeStatus.permissionDeniedForever:
          _applyFallbackState(
            result.message ??
                'Izin lokasi ditolak permanen. Aktifkan izin lokasi di pengaturan aplikasi atau isi alamat secara manual.',
          );
          return false;

        case LocationFetchOutcomeStatus.failed:
          _applyFallbackState(
            result.message ??
                'Gagal mengambil lokasi GPS. Anda tetap dapat mengisi alamat secara manual.',
          );
          return false;
      }
    } on LocationFailureException catch (error) {
      if (_isDisposed) return false;
      _applyFallbackState(error.message);
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _applyFallbackState(
        'Terjadi gangguan saat mengakses GPS. Anda tetap dapat mengisi alamat secara manual.',
      );
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  void _applyFallbackState(String message) {
    _location = _location.copyWith(clearCoordinates: true);
    _useManualAddress = true;
    _infoMessage = null;
    _errorMessage = message;
  }

  /// Memperbarui input alamat manual tanpa menghapus koordinat GPS yang sudah
  /// ada (jika pengguna melengkapi detail alamat setelah mengambil GPS).
  void updateManualAddress(String value) {
    if (_isDisposed) return;

    final nextAddress = value.isEmpty ? null : value;
    final currentAddress = _location.address;
    if (currentAddress == nextAddress) return;

    _location = LocationPoint(
      latitude: _location.hasValidCoordinates ? _location.latitude : null,
      longitude: _location.hasValidCoordinates ? _location.longitude : null,
      address: nextAddress,
    );

    if (!_location.hasValidCoordinates && _location.hasAddress) {
      _useManualAddress = true;
    }

    _safeNotifyListeners();
  }

  /// Mengaktifkan mode alamat manual secara eksplisit dengan mengosongkan
  /// koordinat GPS apabila [clearCoordinates] bernilai `true`.
  void enableManualAddressMode({bool clearCoordinates = true}) {
    if (_isDisposed) return;

    if (clearCoordinates) {
      _location = _location.copyWith(clearCoordinates: true);
    }
    _useManualAddress = true;
    _errorMessage = null;
    _infoMessage = 'Mode alamat manual aktif. Silakan lengkapi alamat Anda.';
    _safeNotifyListeners();
  }

  /// Memperbarui data lokasi secara utuh (misalnya dari data pesanan yang ada).
  void setLocation(LocationPoint point) {
    if (_isDisposed) return;

    _location = _sanitizeInitialLocation(point);
    _useManualAddress = !_location.hasValidCoordinates && _location.hasAddress;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();
  }

  /// Menghapus koordinat GPS sambil tetap mempertahankan alamat manual.
  void clearCoordinates() {
    if (_isDisposed) return;
    if (!_location.hasCoordinates) return;

    _location = _location.copyWith(clearCoordinates: true);
    _useManualAddress = true;
    _infoMessage = null;
    _safeNotifyListeners();
  }

  /// Mengosongkan seluruh data lokasi (koordinat dan alamat manual).
  void clearLocation() {
    if (_isDisposed) return;

    _location = LocationPoint.empty;
    _useManualAddress = false;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();
  }

  /// Memvalidasi alamat sesuai konteks kebutuhan metode layanan.
  ///
  /// Untuk metode `diantar_petugas`, [isRequired] harus bernilai `true` karena
  /// alamat pengiriman wajib diisi sesuai PRD & constraint database `orders`.
  String? validateAddress({required bool isRequired}) {
    if (!isRequired) return null;
    if (!_location.hasAddress) {
      return 'Alamat wajib diisi untuk pengantaran oleh petugas.';
    }
    return null;
  }

  /// Menentukan apakah data lokasi saat ini memenuhi kebutuhan validasi.
  bool isLocationValid({required bool requireAddress}) {
    if (requireAddress) {
      return _location.isValidForDelivery;
    }
    return true;
  }

  /// Membuka lokasi yang saat ini tersimpan di Provider pada Maps eksternal.
  Future<bool> openCurrentLocationInMaps() {
    return openLocationInExternalMaps(_location);
  }

  /// Membuka titik [targetLocation] di aplikasi Maps eksternal melalui
  /// [LocationRepository] (koordinat diprioritaskan, lalu alamat manual).
  Future<bool> openLocationInExternalMaps(LocationPoint targetLocation) async {
    if (_isDisposed || _isOpeningMaps) return false;

    if (!targetLocation.hasValidCoordinates && !targetLocation.hasAddress) {
      _errorMessage =
          'Data koordinat dan alamat tidak tersedia untuk dibuka di Maps.';
      _infoMessage = null;
      _safeNotifyListeners();
      return false;
    }

    _isOpeningMaps = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      await _locationRepository.openExternalMaps(targetLocation);
      return true;
    } on LocationFailureException catch (error) {
      if (_isDisposed) return false;
      _errorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage =
          'Tidak dapat membuka aplikasi Maps eksternal pada perangkat ini.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isOpeningMaps = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Membuka halaman pengaturan lokasi perangkat melalui repository.
  Future<bool> openLocationSettings() async {
    if (_isDisposed) return false;
    return _locationRepository.openLocationSettings();
  }

  /// Membuka halaman pengaturan izin aplikasi melalui repository.
  Future<bool> openAppSettings() async {
    if (_isDisposed) return false;
    return _locationRepository.openAppSettings();
  }

  void clearMessages() {
    if (_isDisposed || (_errorMessage == null && _infoMessage == null)) return;
    _errorMessage = null;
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

