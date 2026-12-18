import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:url_launcher/url_launcher.dart';

/// Status izin lokasi yang diabstraksikan dari plugin `geolocator` agar
/// layer Provider dan Screen tidak bergantung langsung pada tipe SDK.
enum LocationPermissionStatus {
  granted,
  denied,
  deniedForever,
  unableToDetermine,
}

/// Hasil proses pengambilan lokasi GPS perangkat.
enum LocationFetchOutcomeStatus {
  success,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  failed,
}

/// Pasangan koordinat GPS perangkat yang valid.
class LocationCoordinates {
  const LocationCoordinates({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LocationCoordinates &&
        other.latitude == latitude &&
        other.longitude == longitude;
  }

  @override
  int get hashCode => Object.hash(latitude, longitude);
}

/// Hasil terstruktur dari pengambilan koordinat GPS pada [LocationRepository].
class LocationFetchResult {
  const LocationFetchResult({
    required this.status,
    required this.isServiceEnabled,
    required this.permissionStatus,
    this.coordinates,
    this.message,
  });

  final LocationFetchOutcomeStatus status;
  final bool isServiceEnabled;
  final LocationPermissionStatus permissionStatus;
  final LocationCoordinates? coordinates;
  final String? message;

  bool get isSuccess =>
      status == LocationFetchOutcomeStatus.success && coordinates != null;
}

/// Exception operasi lokasi atau pembukaan Maps eksternal dengan pesan ramah
/// pengguna tanpa detail teknis mentah.
class LocationFailureException implements Exception {
  const LocationFailureException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kontrak repository layanan lokasi perangkat dan pembukaan aplikasi Maps
/// eksternal sesuai arsitektur Screen/Widget → Provider → Repository → Device API.
abstract class LocationRepository {
  Future<bool> isLocationServiceEnabled();

  Future<LocationPermissionStatus> checkPermission();

  Future<LocationPermissionStatus> requestPermission();

  Future<LocationFetchResult> getCurrentLocation();

  Future<void> openExternalMaps(LocationPoint location);

  Future<bool> openLocationSettings();

  Future<bool> openAppSettings();
}

/// Implementasi [LocationRepository] menggunakan `geolocator` dan `url_launcher`.
class DeviceLocationRepository implements LocationRepository {
  DeviceLocationRepository({
    Duration locationTimeout = const Duration(seconds: 15),
    Future<bool> Function(Uri uri)? canLaunchUrlFn,
    Future<bool> Function(Uri uri, {LaunchMode mode})? launchUrlFn,
  }) : _locationTimeout = locationTimeout,
       _canLaunchUrl = canLaunchUrlFn ?? canLaunchUrl,
       _launchUrl = launchUrlFn ?? _defaultLaunchUrl;

  final Duration _locationTimeout;
  final Future<bool> Function(Uri uri) _canLaunchUrl;
  final Future<bool> Function(Uri uri, {LaunchMode mode}) _launchUrl;

  static Future<bool> _defaultLaunchUrl(
    Uri uri, {
    LaunchMode mode = LaunchMode.externalApplication,
  }) {
    return launchUrl(uri, mode: mode);
  }

  @override
  Future<bool> isLocationServiceEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<LocationPermissionStatus> checkPermission() async {
    try {
      final permission = await Geolocator.checkPermission();
      return _mapPermission(permission);
    } catch (_) {
      return LocationPermissionStatus.unableToDetermine;
    }
  }

  @override
  Future<LocationPermissionStatus> requestPermission() async {
    try {
      final permission = await Geolocator.requestPermission();
      return _mapPermission(permission);
    } on PermissionDefinitionsNotFoundException {
      throw const LocationFailureException(
        'Konfigurasi izin lokasi perangkat belum tersedia. Anda tetap dapat mengisi alamat secara manual.',
      );
    } on PermissionRequestInProgressException {
      throw const LocationFailureException(
        'Permintaan izin lokasi sedang berlangsung. Silakan selesaikan dialog izin terlebih dahulu.',
      );
    } catch (_) {
      throw const LocationFailureException(
        'Gagal meminta izin lokasi. Anda tetap dapat mengisi alamat secara manual.',
      );
    }
  }

  @override
  Future<LocationFetchResult> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        final currentPermission = await checkPermission();
        return LocationFetchResult(
          status: LocationFetchOutcomeStatus.serviceDisabled,
          isServiceEnabled: false,
          permissionStatus: currentPermission,
          message:
              'Layanan GPS perangkat sedang tidak aktif. Aktifkan GPS atau isi alamat secara manual.',
        );
      }

      var permissionStatus = await checkPermission();
      if (permissionStatus == LocationPermissionStatus.denied ||
          permissionStatus == LocationPermissionStatus.unableToDetermine) {
        permissionStatus = await requestPermission();
      }

      if (permissionStatus == LocationPermissionStatus.denied ||
          permissionStatus == LocationPermissionStatus.unableToDetermine) {
        return const LocationFetchResult(
          status: LocationFetchOutcomeStatus.permissionDenied,
          isServiceEnabled: true,
          permissionStatus: LocationPermissionStatus.denied,
          message:
              'Izin lokasi ditolak. Anda tetap dapat memasukkan alamat secara manual.',
        );
      }

      if (permissionStatus == LocationPermissionStatus.deniedForever) {
        return const LocationFetchResult(
          status: LocationFetchOutcomeStatus.permissionDeniedForever,
          isServiceEnabled: true,
          permissionStatus: LocationPermissionStatus.deniedForever,
          message:
              'Izin lokasi ditolak permanen. Aktifkan izin lokasi di pengaturan aplikasi atau isi alamat secara manual.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: _locationTimeout,
        ),
      );

      if (!_isValidCoordinates(position.latitude, position.longitude)) {
        return const LocationFetchResult(
          status: LocationFetchOutcomeStatus.failed,
          isServiceEnabled: true,
          permissionStatus: LocationPermissionStatus.granted,
          message:
              'Koordinat GPS yang diterima tidak valid. Silakan coba lagi atau isi alamat manual.',
        );
      }

      return LocationFetchResult(
        status: LocationFetchOutcomeStatus.success,
        isServiceEnabled: true,
        permissionStatus: LocationPermissionStatus.granted,
        coordinates: LocationCoordinates(
          latitude: position.latitude,
          longitude: position.longitude,
        ),
      );
    } on LocationFailureException catch (error) {
      return LocationFetchResult(
        status: LocationFetchOutcomeStatus.failed,
        isServiceEnabled: true,
        permissionStatus: LocationPermissionStatus.unableToDetermine,
        message: error.message,
      );
    } on LocationServiceDisabledException {
      return const LocationFetchResult(
        status: LocationFetchOutcomeStatus.serviceDisabled,
        isServiceEnabled: false,
        permissionStatus: LocationPermissionStatus.unableToDetermine,
        message:
            'Layanan GPS perangkat sedang tidak aktif. Aktifkan GPS atau isi alamat secara manual.',
      );
    } on TimeoutException {
      return const LocationFetchResult(
        status: LocationFetchOutcomeStatus.failed,
        isServiceEnabled: true,
        permissionStatus: LocationPermissionStatus.granted,
        message:
            'Waktu pengambilan lokasi GPS habis. Pastikan sinyal GPS baik atau isi alamat secara manual.',
      );
    } on PermissionDefinitionsNotFoundException {
      return const LocationFetchResult(
        status: LocationFetchOutcomeStatus.failed,
        isServiceEnabled: true,
        permissionStatus: LocationPermissionStatus.unableToDetermine,
        message:
            'Konfigurasi izin lokasi perangkat belum tersedia. Silakan isi alamat secara manual.',
      );
    } on PermissionRequestInProgressException {
      return const LocationFetchResult(
        status: LocationFetchOutcomeStatus.failed,
        isServiceEnabled: true,
        permissionStatus: LocationPermissionStatus.unableToDetermine,
        message:
            'Permintaan izin lokasi masih diproses. Silakan coba beberapa saat lagi.',
      );
    } catch (_) {
      return const LocationFetchResult(
        status: LocationFetchOutcomeStatus.failed,
        isServiceEnabled: true,
        permissionStatus: LocationPermissionStatus.unableToDetermine,
        message:
            'Gagal mengambil koordinat GPS. Anda tetap dapat mengisi alamat secara manual.',
      );
    }
  }

  @override
  Future<void> openExternalMaps(LocationPoint location) async {
    final candidateUris = buildMapsCandidateUris(location);
    if (candidateUris.isEmpty) {
      throw const LocationFailureException(
        'Data koordinat dan alamat tidak tersedia untuk dibuka di Maps.',
      );
    }

    for (final uri in candidateUris) {
      try {
        final canLaunch = await _canLaunchUrl(uri);
        if (!canLaunch) {
          continue;
        }
        final launched = await _launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) {
          return;
        }
      } catch (_) {
        // Coba URI fallback berikutnya sebelum melaporkan kegagalan ke Provider.
      }
    }

    throw const LocationFailureException(
      'Tidak dapat membuka aplikasi Maps eksternal. Pastikan aplikasi Maps atau browser tersedia di perangkat.',
    );
  }

  @override
  Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  /// Menyusun daftar URI Maps berurutan: `geo:` untuk aplikasi Maps native
  /// perangkat dan URL HTTPS sebagai fallback universal (browser / app link).
  @visibleForTesting
  static List<Uri> buildMapsCandidateUris(LocationPoint location) {
    if (location.hasValidCoordinates) {
      final lat = location.latitude!.toStringAsFixed(6);
      final lng = location.longitude!.toStringAsFixed(6);
      final coordQuery = '$lat,$lng';

      return <Uri>[
        Uri.parse('geo:$coordQuery?q=$coordQuery'),
        Uri.https(
          'www.google.com',
          '/maps/search/',
          <String, String>{'api': '1', 'query': coordQuery},
        ),
      ];
    }

    final address = location.normalizedAddress;
    if (address != null) {
      return <Uri>[
        Uri.parse('geo:0,0?q=${Uri.encodeQueryComponent(address)}'),
        Uri.https(
          'www.google.com',
          '/maps/search/',
          <String, String>{'api': '1', 'query': address},
        ),
      ];
    }

    return const <Uri>[];
  }

  LocationPermissionStatus _mapPermission(LocationPermission permission) {
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return LocationPermissionStatus.granted;
      case LocationPermission.denied:
        return LocationPermissionStatus.denied;
      case LocationPermission.deniedForever:
        return LocationPermissionStatus.deniedForever;
      case LocationPermission.unableToDetermine:
        return LocationPermissionStatus.unableToDetermine;
    }
  }

  bool _isValidCoordinates(double latitude, double longitude) {
    return latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180;
  }
}
