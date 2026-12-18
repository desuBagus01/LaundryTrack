import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/repositories/location_repository.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/location_picker_section.dart';
import 'package:laundry_track/widgets/open_maps_button.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class _FakeLocationRepository implements LocationRepository {
  Future<bool> Function()? onIsLocationServiceEnabled;
  Future<LocationPermissionStatus> Function()? onCheckPermission;
  Future<LocationPermissionStatus> Function()? onRequestPermission;
  Future<LocationFetchResult> Function()? onGetCurrentLocation;
  Future<void> Function(LocationPoint location)? onOpenExternalMaps;
  Future<bool> Function()? onOpenLocationSettings;
  Future<bool> Function()? onOpenAppSettings;

  LocationPoint? lastOpenedLocation;
  int getCurrentLocationCalls = 0;
  int openExternalMapsCalls = 0;
  int openLocationSettingsCalls = 0;
  int openAppSettingsCalls = 0;

  @override
  Future<bool> isLocationServiceEnabled() async {
    if (onIsLocationServiceEnabled != null) {
      return onIsLocationServiceEnabled!();
    }
    return true;
  }

  @override
  Future<LocationPermissionStatus> checkPermission() async {
    if (onCheckPermission != null) {
      return onCheckPermission!();
    }
    return LocationPermissionStatus.granted;
  }

  @override
  Future<LocationPermissionStatus> requestPermission() async {
    if (onRequestPermission != null) {
      return onRequestPermission!();
    }
    return LocationPermissionStatus.granted;
  }

  @override
  Future<LocationFetchResult> getCurrentLocation() async {
    getCurrentLocationCalls++;
    if (onGetCurrentLocation != null) {
      return onGetCurrentLocation!();
    }
    return const LocationFetchResult(
      status: LocationFetchOutcomeStatus.success,
      isServiceEnabled: true,
      permissionStatus: LocationPermissionStatus.granted,
      coordinates: LocationCoordinates(
        latitude: -8.650000,
        longitude: 115.216667,
      ),
    );
  }

  @override
  Future<void> openExternalMaps(LocationPoint location) async {
    openExternalMapsCalls++;
    lastOpenedLocation = location;
    if (onOpenExternalMaps != null) {
      return onOpenExternalMaps!(location);
    }
  }

  @override
  Future<bool> openLocationSettings() async {
    openLocationSettingsCalls++;
    if (onOpenLocationSettings != null) {
      return onOpenLocationSettings!();
    }
    return true;
  }

  @override
  Future<bool> openAppSettings() async {
    openAppSettingsCalls++;
    if (onOpenAppSettings != null) {
      return onOpenAppSettings!();
    }
    return true;
  }
}

void main() {
  group('LocationPoint', () {
    test('mendukung alamat manual tanpa koordinat GPS', () {
      const point = LocationPoint(address: '  Jl. Melati No. 10, Denpasar  ');

      expect(point.latitude, isNull);
      expect(point.longitude, isNull);
      expect(point.hasCoordinates, isFalse);
      expect(point.hasValidCoordinates, isFalse);
      expect(point.hasAddress, isTrue);
      expect(point.normalizedAddress, equals('Jl. Melati No. 10, Denpasar'));
      expect(point.isValidForDelivery, isTrue);
      expect(point.isEmpty, isFalse);
      expect(
        point.toJson(),
        equals(<String, dynamic>{
          'latitude': null,
          'longitude': null,
          'address': 'Jl. Melati No. 10, Denpasar',
        }),
      );
    });

    test('fromJson dan toJson menjaga konsistensi koordinat dan membuang pasangan tidak lengkap', () {
      final complete = LocationPoint.fromJson(<String, dynamic>{
        'latitude': -8.670458,
        'longitude': '115.212629',
        'address': 'Jl. Sudirman No. 5',
      });
      expect(complete.latitude, closeTo(-8.670458, 0.000001));
      expect(complete.longitude, closeTo(115.212629, 0.000001));
      expect(complete.address, equals('Jl. Sudirman No. 5'));

      final incomplete = LocationPoint.fromJson(<String, dynamic>{
        'latitude': -8.67,
        'longitude': null,
        'address': '   ',
      });
      expect(incomplete.latitude, isNull);
      expect(incomplete.longitude, isNull);
      expect(incomplete.address, isNull);
      expect(incomplete.isEmpty, isTrue);
    });

    test('fromJson menolak koordinat di luar rentang geografis', () {
      expect(
        () => LocationPoint.fromJson(<String, dynamic>{
          'latitude': 95.0,
          'longitude': 115.0,
        }),
        throwsFormatException,
      );
    });
  });

  group('LocationProvider', () {
    test('1. pengambilan lokasi GPS berhasil memperbarui koordinat dan status', () async {
      final repo = _FakeLocationRepository()
        ..onGetCurrentLocation = () async => const LocationFetchResult(
          status: LocationFetchOutcomeStatus.success,
          isServiceEnabled: true,
          permissionStatus: LocationPermissionStatus.granted,
          coordinates: LocationCoordinates(
            latitude: -8.652345,
            longitude: 115.219876,
          ),
        );
      final provider = LocationProvider(locationRepository: repo);

      final result = await provider.fetchCurrentLocation();

      expect(result, isTrue);
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isFalse);
      expect(provider.isGpsAvailable, isTrue);
      expect(provider.permissionStatus, LocationPermissionStatus.granted);
      expect(provider.hasCoordinates, isTrue);
      expect(provider.latitude, closeTo(-8.652345, 0.000001));
      expect(provider.longitude, closeTo(115.219876, 0.000001));
      expect(provider.useManualAddress, isFalse);
      expect(provider.infoMessage, isNotNull);

      provider.dispose();
    });

    test('2. izin lokasi ditolak mengaktifkan fallback manual dengan lat/lng null', () async {
      final repo = _FakeLocationRepository()
        ..onGetCurrentLocation = () async => const LocationFetchResult(
          status: LocationFetchOutcomeStatus.permissionDenied,
          isServiceEnabled: true,
          permissionStatus: LocationPermissionStatus.denied,
          message:
              'Izin lokasi ditolak. Anda tetap dapat memasukkan alamat secara manual.',
        );
      final provider = LocationProvider(
        locationRepository: repo,
        initialLocation: const LocationPoint(
          latitude: -8.65,
          longitude: 115.21,
          address: 'Jl. Lama No. 1',
        ),
      );

      final result = await provider.fetchCurrentLocation();

      expect(result, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.permissionStatus, LocationPermissionStatus.denied);
      expect(provider.useManualAddress, isTrue);
      expect(provider.latitude, isNull);
      expect(provider.longitude, isNull);
      expect(provider.address, equals('Jl. Lama No. 1'));
      expect(provider.hasError, isTrue);
      expect(provider.errorMessage, contains('Izin lokasi ditolak'));

      provider.dispose();
    });

    test('3. izin lokasi ditolak permanen mengaktifkan fallback manual dengan pesan jelas', () async {
      final repo = _FakeLocationRepository()
        ..onGetCurrentLocation = () async => const LocationFetchResult(
          status: LocationFetchOutcomeStatus.permissionDeniedForever,
          isServiceEnabled: true,
          permissionStatus: LocationPermissionStatus.deniedForever,
          message:
              'Izin lokasi ditolak permanen. Aktifkan izin lokasi di pengaturan aplikasi atau isi alamat secara manual.',
        );
      final provider = LocationProvider(locationRepository: repo);

      final result = await provider.fetchCurrentLocation();

      expect(result, isFalse);
      expect(provider.permissionStatus, LocationPermissionStatus.deniedForever);
      expect(provider.useManualAddress, isTrue);
      expect(provider.latitude, isNull);
      expect(provider.longitude, isNull);
      expect(provider.errorMessage, contains('ditolak permanen'));

      provider.dispose();
    });

    test('4. layanan GPS tidak aktif memperbarui isGpsAvailable false dan lat/lng null', () async {
      final repo = _FakeLocationRepository()
        ..onGetCurrentLocation = () async => const LocationFetchResult(
          status: LocationFetchOutcomeStatus.serviceDisabled,
          isServiceEnabled: false,
          permissionStatus: LocationPermissionStatus.denied,
          message:
              'Layanan GPS perangkat sedang tidak aktif. Aktifkan GPS atau isi alamat secara manual.',
        );
      final provider = LocationProvider(locationRepository: repo);

      final result = await provider.fetchCurrentLocation();

      expect(result, isFalse);
      expect(provider.hasCheckedGps, isTrue);
      expect(provider.isGpsAvailable, isFalse);
      expect(provider.useManualAddress, isTrue);
      expect(provider.latitude, isNull);
      expect(provider.longitude, isNull);
      expect(provider.errorMessage, contains('tidak aktif'));

      provider.dispose();
    });

    test('5 & 7. pengguna dapat mengisi alamat manual saat GPS tidak tersedia dengan lat/lng tetap null', () async {
      final repo = _FakeLocationRepository()
        ..onGetCurrentLocation = () async => const LocationFetchResult(
          status: LocationFetchOutcomeStatus.serviceDisabled,
          isServiceEnabled: false,
          permissionStatus: LocationPermissionStatus.denied,
          message: 'Layanan GPS perangkat sedang tidak aktif.',
        );
      final provider = LocationProvider(locationRepository: repo);

      await provider.fetchCurrentLocation();
      provider.updateManualAddress('  Jl. Diponegoro No. 45, Denpasar  ');

      expect(provider.hasAddress, isTrue);
      expect(provider.address, equals('Jl. Diponegoro No. 45, Denpasar'));
      expect(provider.latitude, isNull);
      expect(provider.longitude, isNull);
      expect(provider.hasCoordinates, isFalse);
      expect(provider.useManualAddress, isTrue);
      expect(provider.isLocationValid(requireAddress: true), isTrue);

      provider.dispose();
    });

    test('6. alamat manual kosong ditolak ketika diwajibkan dan diterima jika opsional', () {
      final provider = LocationProvider(
        locationRepository: _FakeLocationRepository(),
      );

      expect(provider.validateAddress(isRequired: true), isNotNull);
      expect(provider.isLocationValid(requireAddress: true), isFalse);
      expect(provider.validateAddress(isRequired: false), isNull);
      expect(provider.isLocationValid(requireAddress: false), isTrue);

      provider.updateManualAddress('   ');
      expect(provider.validateAddress(isRequired: true), isNotNull);
      expect(provider.isLocationValid(requireAddress: true), isFalse);

      provider.updateManualAddress('Jl. Gatot Subroto No. 8');
      expect(provider.validateAddress(isRequired: true), isNull);
      expect(provider.isLocationValid(requireAddress: true), isTrue);

      provider.dispose();
    });

    test('7. mode alamat manual dan clearCoordinates mengosongkan latitude dan longitude', () {
      final provider = LocationProvider(
        locationRepository: _FakeLocationRepository(),
        initialLocation: const LocationPoint(
          latitude: -8.65,
          longitude: 115.22,
          address: 'Jl. Kenanga No. 3',
        ),
      );

      expect(provider.hasCoordinates, isTrue);
      provider.clearCoordinates();

      expect(provider.latitude, isNull);
      expect(provider.longitude, isNull);
      expect(provider.address, equals('Jl. Kenanga No. 3'));
      expect(provider.useManualAddress, isTrue);

      provider.setLocation(
        const LocationPoint(
          latitude: -8.66,
          longitude: 115.23,
          address: 'Jl. Mawar No. 9',
        ),
      );
      provider.enableManualAddressMode();
      expect(provider.latitude, isNull);
      expect(provider.longitude, isNull);
      expect(provider.address, equals('Jl. Mawar No. 9'));
      expect(provider.useManualAddress, isTrue);

      provider.dispose();
    });

    test('8. status loading dan error diperbarui secara akurat selama siklus fetch', () async {
      final completer = Completer<LocationFetchResult>();
      final repo = _FakeLocationRepository()
        ..onGetCurrentLocation = () => completer.future;
      final provider = LocationProvider(locationRepository: repo);

      final loadingStates = <bool>[];
      provider.addListener(() => loadingStates.add(provider.isLoading));

      final future = provider.fetchCurrentLocation();
      expect(provider.isLoading, isTrue);
      expect(provider.errorMessage, isNull);

      completer.complete(
        const LocationFetchResult(
          status: LocationFetchOutcomeStatus.failed,
          isServiceEnabled: true,
          permissionStatus: LocationPermissionStatus.granted,
          message: 'Waktu pengambilan lokasi GPS habis.',
        ),
      );

      final success = await future;
      expect(success, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isTrue);
      expect(provider.errorMessage, equals('Waktu pengambilan lokasi GPS habis.'));
      expect(loadingStates, containsAllInOrder(<bool>[true, false]));

      provider.clearMessages();
      expect(provider.errorMessage, isNull);

      provider.dispose();
    });

    test('9. data lokasi yang valid dapat diperbarui dan dikosongkan melalui Provider', () {
      final provider = LocationProvider(
        locationRepository: _FakeLocationRepository(),
      );

      provider.setLocation(
        const LocationPoint(
          latitude: -8.681234,
          longitude: 115.245678,
          address: 'Jl. Bypass Ngurah Rai No. 100',
        ),
      );

      expect(provider.latitude, closeTo(-8.681234, 0.000001));
      expect(provider.longitude, closeTo(115.245678, 0.000001));
      expect(provider.address, equals('Jl. Bypass Ngurah Rai No. 100'));
      expect(provider.hasCoordinates, isTrue);
      expect(provider.hasAddress, isTrue);
      expect(provider.hasUsableLocationForMaps, isTrue);

      provider.clearLocation();
      expect(provider.location.isEmpty, isTrue);
      expect(provider.latitude, isNull);
      expect(provider.longitude, isNull);
      expect(provider.address, isNull);
      expect(provider.hasUsableLocationForMaps, isFalse);

      provider.dispose();
    });

    test('openLocationInExternalMaps memanggil repository dan menangani lokasi kosong atau gagal', () async {
      final repo = _FakeLocationRepository();
      final provider = LocationProvider(locationRepository: repo);

      final emptyResult = await provider.openLocationInExternalMaps(
        LocationPoint.empty,
      );
      expect(emptyResult, isFalse);
      expect(repo.openExternalMapsCalls, equals(0));
      expect(provider.errorMessage, isNotNull);

      const validLocation = LocationPoint(
        latitude: -8.650000,
        longitude: 115.216667,
      );
      final okResult = await provider.openLocationInExternalMaps(validLocation);
      expect(okResult, isTrue);
      expect(repo.openExternalMapsCalls, equals(1));
      expect(repo.lastOpenedLocation, equals(validLocation));
      expect(provider.errorMessage, isNull);

      repo.onOpenExternalMaps = (_) async {
        throw const LocationFailureException(
          'Tidak dapat membuka aplikasi Maps eksternal.',
        );
      };
      final failedResult = await provider.openLocationInExternalMaps(
        const LocationPoint(address: 'Jl. Sesetan No. 20'),
      );
      expect(failedResult, isFalse);
      expect(
        provider.errorMessage,
        equals('Tidak dapat membuka aplikasi Maps eksternal.'),
      );

      provider.dispose();
    });
  });

  group('DeviceLocationRepository URI & Launcher', () {
    test('menyusun URI koordinat terlebih dahulu dan encoding alamat manual dengan aman', () {
      final coordUris = DeviceLocationRepository.buildMapsCandidateUris(
        const LocationPoint(
          latitude: -8.65,
          longitude: 115.216667,
          address: 'Jl. Mawar No. 1',
        ),
      );
      expect(coordUris, hasLength(2));
      expect(coordUris[0].scheme, equals('geo'));
      expect(
        coordUris[0].toString(),
        equals('geo:-8.650000,115.216667?q=-8.650000,115.216667'),
      );
      expect(coordUris[1].scheme, equals('https'));
      expect(
        coordUris[1].queryParameters['query'],
        equals('-8.650000,115.216667'),
      );

      final addressUris = DeviceLocationRepository.buildMapsCandidateUris(
        const LocationPoint(address: 'Jl. Merdeka & Raya No. 5, Denpasar'),
      );
      expect(addressUris, hasLength(2));
      expect(addressUris[0].scheme, equals('geo'));
      expect(
        addressUris[0].queryParameters['q'],
        equals('Jl. Merdeka & Raya No. 5, Denpasar'),
      );
      expect(addressUris[1].scheme, equals('https'));
      expect(
        addressUris[1].queryParameters['query'],
        equals('Jl. Merdeka & Raya No. 5, Denpasar'),
      );
    });

    test('openExternalMaps memakai URI fallback HTTPS jika scheme geo tidak tersedia', () async {
      final launchedUris = <Uri>[];
      final repo = DeviceLocationRepository(
        canLaunchUrlFn: (uri) async => uri.scheme == 'https',
        launchUrlFn: (uri, {LaunchMode mode = LaunchMode.externalApplication}) async {
          launchedUris.add(uri);
          return mode == LaunchMode.externalApplication;
        },
      );

      await repo.openExternalMaps(
        const LocationPoint(address: 'Jl. Teuku Umar No. 12'),
      );

      expect(launchedUris, hasLength(1));
      expect(launchedUris.single.scheme, equals('https'));
      expect(
        launchedUris.single.queryParameters['query'],
        equals('Jl. Teuku Umar No. 12'),
      );
    });

    test('openExternalMaps melempar LocationFailureException jika semua URI gagal dibuka', () async {
      final repo = DeviceLocationRepository(
        canLaunchUrlFn: (_) async => false,
        launchUrlFn: (_, {LaunchMode mode = LaunchMode.externalApplication}) async =>
            false,
      );

      expect(
        () => repo.openExternalMaps(const LocationPoint(address: 'Denpasar')),
        throwsA(isA<LocationFailureException>()),
      );
    });
  });

  group('Widgets Lokasi (LocationPickerSection & OpenMapsButton)', () {
    testWidgets('LocationPickerSection menampilkan GPS berhasil dan validasi alamat wajib', (tester) async {
      final repo = _FakeLocationRepository();
      final provider = LocationProvider(locationRepository: repo);
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ChangeNotifierProvider<LocationProvider>.value(
              value: provider,
              child: Form(
                key: formKey,
                child: const SingleChildScrollView(
                  child: LocationPickerSection(isAddressRequired: true),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Gunakan Lokasi Saat Ini'), findsOneWidget);

      await tester.tap(find.text('Gunakan Lokasi Saat Ini'));
      await tester.pumpAndSettle();

      expect(find.text('Titik lokasi GPS berhasil diperoleh'), findsOneWidget);
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pumpAndSettle();
      expect(
        find.text('Alamat wajib diisi untuk pengantaran oleh petugas.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byType(TextFormField),
        'Jl. Hayam Wuruk No. 77',
      );
      await tester.pumpAndSettle();

      expect(formKey.currentState!.validate(), isTrue);
      await tester.pumpAndSettle();
      expect(
        find.text('Alamat wajib diisi untuk pengantaran oleh petugas.'),
        findsNothing,
      );
      expect(provider.address, equals('Jl. Hayam Wuruk No. 77'));
      expect(provider.hasCoordinates, isTrue);

      provider.dispose();
    });

    testWidgets('OpenMapsButton nonaktif saat lokasi kosong dan memicu openExternalMaps saat alamat tersedia', (tester) async {
      final repo = _FakeLocationRepository();
      final provider = LocationProvider(locationRepository: repo);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                OpenMapsButton(
                  location: LocationPoint.empty,
                  provider: provider,
                ),
                OpenMapsButton(
                  location: const LocationPoint(
                    address: 'Jl. Imam Bonjol No. 30',
                  ),
                  provider: provider,
                  label: 'Buka Alamat',
                ),
              ],
            ),
          ),
        ),
      );

      final emptyButton = tester.widget<OutlinedButton>(
        find.ancestor(
          of: find.text('Buka di Maps'),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(emptyButton.onPressed, isNull);
      expect(
        find.text('Koordinat dan alamat lokasi belum tersedia.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Buka Alamat'));
      await tester.pumpAndSettle();

      expect(repo.openExternalMapsCalls, equals(1));
      expect(
        repo.lastOpenedLocation?.normalizedAddress,
        equals('Jl. Imam Bonjol No. 30'),
      );

      provider.dispose();
    });
  });
}

