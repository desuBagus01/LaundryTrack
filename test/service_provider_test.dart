import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/main.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/service_provider.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/repositories/service_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/screens/admin/admin_services_screen.dart';
import 'package:laundry_track/screens/customer/customer_home_screen.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:provider/provider.dart';

class _FakeServiceRepository implements ServiceRepository {
  Future<List<LaundryService>> Function()? onFetchActiveServices;
  Future<List<LaundryService>> Function()? onFetchAllServices;
  Future<LaundryService> Function({
    required String name,
    String? description,
    required String unit,
    required double price,
    bool isActive,
  })?
  onCreateService;
  Future<LaundryService> Function({
    required String id,
    required String name,
    String? description,
    required String unit,
    required double price,
    required bool isActive,
  })?
  onUpdateService;
  Future<LaundryService> Function({required String id, required bool isActive})?
  onToggleServiceStatus;

  final List<LaundryService> storedServices = <LaundryService>[];
  int createCallCount = 0;

  @override
  Future<List<LaundryService>> fetchActiveServices() async {
    if (onFetchActiveServices != null) {
      return onFetchActiveServices!();
    }
    return storedServices.where((service) => service.isActive).toList();
  }

  @override
  Future<List<LaundryService>> fetchAllServices() async {
    if (onFetchAllServices != null) {
      return onFetchAllServices!();
    }
    return List<LaundryService>.from(storedServices);
  }

  @override
  Future<LaundryService> createService({
    required String name,
    String? description,
    required String unit,
    required double price,
    bool isActive = true,
  }) async {
    createCallCount++;
    if (onCreateService != null) {
      return onCreateService!(
        name: name,
        description: description,
        unit: unit,
        price: price,
        isActive: isActive,
      );
    }
    final created = LaundryService(
      id: 'svc-${storedServices.length + 1}',
      name: name,
      description: description,
      unit: unit,
      price: price,
      isActive: isActive,
    );
    storedServices.add(created);
    return created;
  }

  @override
  Future<LaundryService> updateService({
    required String id,
    required String name,
    String? description,
    required String unit,
    required double price,
    required bool isActive,
  }) async {
    if (onUpdateService != null) {
      return onUpdateService!(
        id: id,
        name: name,
        description: description,
        unit: unit,
        price: price,
        isActive: isActive,
      );
    }
    final index = storedServices.indexWhere((s) => s.id == id);
    if (index == -1) {
      throw const ServiceFailureException('Data layanan tidak ditemukan.');
    }
    final updated = storedServices[index].copyWith(
      name: name,
      description: description,
      clearDescription: description == null || description.trim().isEmpty,
      unit: unit,
      price: price,
      isActive: isActive,
    );
    storedServices[index] = updated;
    return updated;
  }

  @override
  Future<LaundryService> toggleServiceStatus({
    required String id,
    required bool isActive,
  }) async {
    if (onToggleServiceStatus != null) {
      return onToggleServiceStatus!(id: id, isActive: isActive);
    }
    final index = storedServices.indexWhere((s) => s.id == id);
    if (index == -1) {
      throw const ServiceFailureException('Data layanan tidak ditemukan.');
    }
    final updated = storedServices[index].copyWith(isActive: isActive);
    storedServices[index] = updated;
    return updated;
  }
}

LaundryService _makeService({
  required String id,
  required String name,
  String? description = 'Cuci bersih dan rapi',
  String unit = 'kg',
  double price = 8000,
  bool isActive = true,
}) {
  return LaundryService(
    id: id,
    name: name,
    description: description,
    unit: unit,
    price: price,
    isActive: isActive,
  );
}

void main() {
  late _FakeServiceRepository repo;

  setUp(() {
    repo = _FakeServiceRepository();
  });

  group('ServiceProvider', () {
    test('1. Berhasil mengambil daftar layanan aktif untuk Customer', () async {
      repo.storedServices.addAll(<LaundryService>[
        _makeService(id: '1', name: 'Cuci Setrika', price: 8000, isActive: true),
        _makeService(id: '2', name: 'Cuci Kering', price: 6000, isActive: false),
        _makeService(id: '3', name: 'Cuci Bedcover', unit: 'pcs', price: 25000, isActive: true),
      ]);

      final provider = ServiceProvider(serviceRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadActiveServices();

      expect(success, isTrue);
      expect(provider.hasLoaded, isTrue);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.services.length, 2);
      expect(provider.activeServices.length, 2);
      expect(provider.services.every((s) => s.isActive), isTrue);
      expect(provider.services.map((s) => s.name).toList(), <String>[
        'Cuci Bedcover',
        'Cuci Setrika',
      ]);
    });

    test('2. Berhasil mengambil seluruh layanan (aktif dan nonaktif) untuk Admin', () async {
      repo.storedServices.addAll(<LaundryService>[
        _makeService(id: '1', name: 'Cuci Setrika', isActive: true),
        _makeService(id: '2', name: 'Cuci Karpet', isActive: false),
      ]);

      final provider = ServiceProvider(serviceRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadAllServices();

      expect(success, isTrue);
      expect(provider.services.length, 2);
      expect(provider.activeServices.length, 1);
      expect(provider.services.any((s) => !s.isActive), isTrue);
    });

    test('3. Menangani daftar layanan kosong dengan benar', () async {
      final provider = ServiceProvider(serviceRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadActiveServices();

      expect(success, isTrue);
      expect(provider.hasLoaded, isTrue);
      expect(provider.services, isEmpty);
      expect(provider.activeServices, isEmpty);
      expect(provider.errorMessage, isNull);
    });

    test('4. Menangani kegagalan pengambilan data dari repository', () async {
      repo.onFetchActiveServices = () async =>
          throw const ServiceFailureException(
            'Tidak dapat memuat katalog layanan. Periksa koneksi jaringan Anda.',
          );

      final provider = ServiceProvider(serviceRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadActiveServices();

      expect(success, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isTrue);
      expect(
        provider.errorMessage,
        'Tidak dapat memuat katalog layanan. Periksa koneksi jaringan Anda.',
      );
      expect(provider.services, isEmpty);
    });

    test('5. Berhasil menambahkan layanan baru dan memperbarui state', () async {
      final provider = ServiceProvider(serviceRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.createService(
        name: 'Setrika Saja',
        description: 'Setrika uap rapi',
        unit: 'kg',
        price: 5000,
      );

      expect(success, isTrue);
      expect(provider.isSubmitting, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.services.length, 1);
      expect(provider.services.first.name, 'Setrika Saja');
      expect(provider.services.first.price, 5000);
      expect(provider.services.first.isActive, isTrue);
    });

    test('6. Berhasil memperbarui informasi dan harga layanan', () async {
      repo.storedServices.add(
        _makeService(
          id: 'svc-1',
          name: 'Cuci Reguler',
          description: 'Layanan 2 hari',
          unit: 'kg',
          price: 7000,
          isActive: true,
        ),
      );

      final provider = ServiceProvider(serviceRepository: repo);
      addTearDown(provider.dispose);
      await provider.loadAllServices();

      final success = await provider.updateService(
        id: 'svc-1',
        name: 'Cuci Ekspres',
        description: 'Selesai 1 hari',
        unit: 'kg',
        price: 12000,
        isActive: true,
      );

      expect(success, isTrue);
      expect(provider.isSubmitting, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.services.single.name, 'Cuci Ekspres');
      expect(provider.services.single.description, 'Selesai 1 hari');
      expect(provider.services.single.price, 12000);
    });

    test('7. Berhasil mengubah status layanan (soft delete & reaktivasi)', () async {
      repo.storedServices.add(
        _makeService(id: 'svc-1', name: 'Cuci Sepatu', isActive: true),
      );

      final provider = ServiceProvider(serviceRepository: repo);
      addTearDown(provider.dispose);
      await provider.loadAllServices();

      final deactivated = await provider.toggleServiceStatus(
        id: 'svc-1',
        isActive: false,
      );

      expect(deactivated, isTrue);
      expect(provider.services.single.isActive, isFalse);
      expect(provider.activeServices, isEmpty);

      final reactivated = await provider.toggleServiceStatus(
        id: 'svc-1',
        isActive: true,
      );

      expect(reactivated, isTrue);
      expect(provider.services.single.isActive, isTrue);
      expect(provider.activeServices.length, 1);
    });

    test('8. Error tak terduga pada CRUD tidak menyebabkan crash dan menjaga state', () async {
      repo.storedServices.add(
        _makeService(id: 'svc-1', name: 'Cuci Setrika', isActive: true),
      );
      repo.onToggleServiceStatus = ({required id, required isActive}) async {
        throw StateError('Unexpected runtime error');
      };

      final provider = ServiceProvider(serviceRepository: repo);
      addTearDown(provider.dispose);
      await provider.loadAllServices();

      final success = await provider.toggleServiceStatus(
        id: 'svc-1',
        isActive: false,
      );

      expect(success, isFalse);
      expect(provider.isSubmitting, isFalse);
      expect(provider.hasError, isTrue);
      expect(provider.errorMessage, isNotEmpty);
      expect(provider.services.single.isActive, isTrue);
    });

    test('9. State loading dan error diperbarui dengan urutan yang benar', () async {
      final completer = Completer<List<LaundryService>>();
      repo.onFetchAllServices = () => completer.future;

      final provider = ServiceProvider(serviceRepository: repo);
      addTearDown(provider.dispose);

      final loadingStates = <bool>[];
      provider.addListener(() {
        loadingStates.add(provider.isLoading);
      });

      final future = provider.loadAllServices();
      expect(provider.isLoading, isTrue);
      expect(provider.errorMessage, isNull);

      completer.completeError(
        const ServiceFailureException('Gagal memuat daftar layanan.'),
      );
      final result = await future;

      expect(result, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, 'Gagal memuat daftar layanan.');
      expect(loadingStates, <bool>[true, false]);

      provider.clearError();
      expect(provider.errorMessage, isNull);
    });

    test('Mencegah submit berulang ketika createService masih berjalan', () async {
      final completer = Completer<LaundryService>();
      repo.onCreateService = ({
        required name,
        description,
        required unit,
        required price,
        isActive = true,
      }) => completer.future;

      final provider = ServiceProvider(serviceRepository: repo);
      addTearDown(provider.dispose);

      final firstCall = provider.createService(
        name: 'Cuci Kiloan',
        unit: 'kg',
        price: 7000,
      );
      final secondCall = await provider.createService(
        name: 'Cuci Kiloan',
        unit: 'kg',
        price: 7000,
      );

      expect(secondCall, isFalse);
      expect(repo.createCallCount, 1);

      completer.complete(
        _makeService(id: 'svc-new', name: 'Cuci Kiloan', price: 7000),
      );
      expect(await firstCall, isTrue);
    });

    test('Tidak memanggil notifyListeners setelah Provider di-dispose', () async {
      final completer = Completer<List<LaundryService>>();
      repo.onFetchActiveServices = () => completer.future;

      final provider = ServiceProvider(serviceRepository: repo);
      var notifications = 0;
      provider.addListener(() {
        notifications++;
      });

      final future = provider.loadActiveServices();
      expect(notifications, 1);

      provider.dispose();
      completer.complete(<LaundryService>[
        _makeService(id: '1', name: 'Cuci Setrika'),
      ]);

      final result = await future;
      expect(result, isFalse);
      expect(notifications, 1);
    });
  });

  group('LaundryService & formatRupiah', () {
    test('fromJson mendukung price tipe num maupun String serta null description', () {
      final fromNumeric = LaundryService.fromJson(<String, dynamic>{
        'id': 'svc-1',
        'name': 'Cuci Setrika',
        'description': '   ',
        'unit': 'kg',
        'price': 8500,
        'is_active': true,
        'created_at': '2026-12-17T10:00:00Z',
      });

      expect(fromNumeric.description, isNull);
      expect(fromNumeric.price, 8500.0);
      expect(fromNumeric.isActive, isTrue);

      final fromStringPrice = LaundryService.fromJson(<String, dynamic>{
        'id': 'svc-2',
        'name': 'Cuci Bedcover',
        'description': 'Ukuran besar',
        'unit': 'pcs',
        'price': '25000.50',
        'is_active': false,
      });

      expect(fromStringPrice.description, 'Ukuran besar');
      expect(fromStringPrice.price, 25000.5);
      expect(fromStringPrice.isActive, isFalse);
    });

    test('fromJson melempar FormatException jika data wajib tidak valid', () {
      expect(
        () => LaundryService.fromJson(<String, dynamic>{
          'id': '',
          'name': 'Cuci',
          'unit': 'kg',
          'price': 5000,
          'is_active': true,
        }),
        throwsFormatException,
      );
      expect(
        () => LaundryService.fromJson(<String, dynamic>{
          'id': 'svc-1',
          'name': 'Cuci',
          'unit': 'kg',
          'price': -100,
          'is_active': true,
        }),
        throwsFormatException,
      );
    });

    test('formatRupiah memformat harga dengan pemisah ribuan titik', () {
      expect(formatRupiah(8000), 'Rp 8.000');
      expect(formatRupiah(1500000), 'Rp 1.500.000');
      expect(formatRupiah(8500.5), 'Rp 8.500,50');
      expect(formatRupiah(500), 'Rp 500');
    });
  });

  group('Widget Screens T04', () {
    Widget wrapWithProviders({
      required Widget child,
      required ServiceProvider serviceProvider,
    }) {
      final connectivityProvider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        onConnectivityChanged: () =>
            const Stream<List<ConnectivityResult>>.empty(),
      );
      final authRepo = _StubAuthRepository();
      final authProvider = AuthProvider(
        authRepository: authRepo,
        profileRepository: _StubProfileRepository(),
      );

      return MultiProvider(
        providers: [
          ChangeNotifierProvider<ConnectivityProvider>.value(
            value: connectivityProvider,
          ),
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<ServiceProvider>.value(value: serviceProvider),
        ],
        child: MaterialApp(home: child),
      );
    }

    testWidgets(
      'CustomerHomeScreen hanya menampilkan layanan aktif dan EmptyStateWidget saat kosong',
      (WidgetTester tester) async {
        repo.storedServices.addAll(<LaundryService>[
          _makeService(
            id: '1',
            name: 'Cuci Setrika',
            description: 'Cuci bersih dan setrika wangi',
            unit: 'kg',
            price: 8000,
            isActive: true,
          ),
          _makeService(
            id: '2',
            name: 'Layanan Nonaktif Rahasia',
            unit: 'pcs',
            price: 15000,
            isActive: false,
          ),
        ]);

        final provider = ServiceProvider(serviceRepository: repo);
        addTearDown(provider.dispose);

        await tester.pumpWidget(
          wrapWithProviders(
            serviceProvider: provider,
            child: const CustomerHomeScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LaundryTrackLogo), findsOneWidget);
        expect(find.text('Katalog Layanan Laundry'), findsOneWidget);
        expect(find.text('Cuci Setrika'), findsOneWidget);
        expect(find.text('Cuci bersih dan setrika wangi'), findsOneWidget);
        expect(find.text('Rp 8.000'), findsOneWidget);
        expect(find.text('per kg'), findsOneWidget);
        expect(find.text('Layanan Nonaktif Rahasia'), findsNothing);

        // Nonaktifkan seluruh layanan lalu muat ulang -> tampil EmptyStateWidget
        repo.storedServices.clear();
        await tester.tap(find.byIcon(Icons.refresh_rounded));
        await tester.pumpAndSettle();

        expect(find.byType(EmptyStateWidget), findsOneWidget);
        expect(find.text('Belum Ada Layanan Tersedia'), findsOneWidget);
      },
    );

    testWidgets(
      'CustomerHomeScreen menampilkan error dan tombol Coba Lagi saat gagal memuat',
      (WidgetTester tester) async {
        repo.onFetchActiveServices = () async =>
            throw const ServiceFailureException(
              'Tidak dapat memuat katalog layanan.',
            );

        final provider = ServiceProvider(serviceRepository: repo);
        addTearDown(provider.dispose);

        await tester.pumpWidget(
          wrapWithProviders(
            serviceProvider: provider,
            child: const CustomerHomeScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Gagal Memuat Katalog'), findsOneWidget);
        expect(find.text('Tidak dapat memuat katalog layanan.'), findsOneWidget);
        expect(find.text('Coba Lagi'), findsOneWidget);
      },
    );

    testWidgets(
      'AdminServicesScreen menampilkan layanan aktif & nonaktif, mendukung tambah dan toggle status',
      (WidgetTester tester) async {
        repo.storedServices.addAll(<LaundryService>[
          _makeService(id: '1', name: 'Cuci Kering', price: 6000, isActive: true),
          _makeService(id: '2', name: 'Cuci Karpet', price: 30000, isActive: false),
        ]);

        final provider = ServiceProvider(serviceRepository: repo);
        addTearDown(provider.dispose);

        await tester.pumpWidget(
          wrapWithProviders(
            serviceProvider: provider,
            child: const AdminServicesScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LaundryTrackLogo), findsOneWidget);
        expect(find.text('Cuci Karpet'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Cuci Kering'), 200);
        expect(find.text('Cuci Kering'), findsOneWidget);

        // List diurutkan alfabetis: Cuci Karpet (id: 2, nonaktif) lalu Cuci Kering (id: 1, aktif)
        // Toggle switch Cuci Kering dari aktif -> nonaktif memunculkan dialog konfirmasi
        await tester.ensureVisible(find.byType(Switch).at(1));
        await tester.tap(find.byType(Switch).at(1));
        await tester.pumpAndSettle();

        expect(find.text('Nonaktifkan Layanan?'), findsOneWidget);
        await tester.tap(find.text('Nonaktifkan'));
        await tester.pumpAndSettle();

        expect(
          provider.services.firstWhere((s) => s.id == '1').isActive,
          isFalse,
        );
        expect(
          find.text('Layanan "Cuci Kering" berhasil dinonaktifkan.'),
          findsOneWidget,
        );

        // Tunggu SnackBar selesai tampil agar tidak menutupi tombol Ubah di kartu terbawah.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Edit layanan Cuci Kering (ubah harga dan deskripsi)
        await tester.ensureVisible(find.text('Ubah').at(1));
        await tester.tap(find.text('Ubah').at(1));
        await tester.pumpAndSettle();

        final editPriceField = find.widgetWithText(
          TextFormField,
          'Harga (Rp) *',
        );
        await tester.ensureVisible(editPriceField);
        await tester.enterText(editPriceField, '9500');
        await tester.ensureVisible(find.text('Simpan'));
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(find.text('Rp 9.500 / kg'), 200);
        expect(find.text('Rp 9.500 / kg'), findsOneWidget);

        // Scroll kembali ke atas untuk membuka form Tambah Layanan
        await tester.scrollUntilVisible(
          find.text('Tambah Layanan'),
          -200,
        );
        await tester.tap(find.text('Tambah Layanan'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Tambah'));
        await tester.tap(find.text('Tambah'));
        await tester.pump();
        expect(find.text('Nama layanan wajib diisi.'), findsOneWidget);
        expect(find.text('Harga wajib diisi.'), findsOneWidget);

        // Validasi harga <= 0
        final createPriceField = find.widgetWithText(
          TextFormField,
          'Harga (Rp) *',
        );
        await tester.ensureVisible(createPriceField);
        await tester.enterText(createPriceField, '0');
        await tester.ensureVisible(find.text('Tambah'));
        await tester.tap(find.text('Tambah'));
        await tester.pump();
        expect(
          find.text('Harga harus lebih besar dari 0.'),
          findsOneWidget,
        );

        // Isi form valid lalu simpan
        final createNameField = find.widgetWithText(
          TextFormField,
          'Nama Layanan *',
        );
        await tester.ensureVisible(createNameField);
        await tester.enterText(createNameField, 'Cuci Express');
        await tester.ensureVisible(createPriceField);
        await tester.enterText(createPriceField, '15000');
        await tester.ensureVisible(find.text('Tambah'));
        await tester.tap(find.text('Tambah'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(find.text('Cuci Express'), 200);
        expect(find.text('Cuci Express'), findsOneWidget);
        expect(find.text('Rp 15.000 / kg'), findsOneWidget);
      },
    );

    testWidgets(
      'Integrasi LaundryTrackApp & AppRouter mengarahkan Customer ke CustomerHomeScreen dan menjaga Route Guard',
      (WidgetTester tester) async {
        repo.storedServices.addAll(<LaundryService>[
          _makeService(id: '1', name: 'Cuci Kiloan', price: 7000, isActive: true),
          _makeService(id: '2', name: 'Cuci Nonaktif', price: 9000, isActive: false),
        ]);

        final connectivityProvider = ConnectivityProvider(
          autoInitialize: false,
          checkConnectivity: () async => const <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          onConnectivityChanged: () =>
              const Stream<List<ConnectivityResult>>.empty(),
        );
        await connectivityProvider.initialize();
        addTearDown(connectivityProvider.dispose);

        final authProvider = AuthProvider(
          authRepository: _StubAuthRepository(
            user: const AuthSessionUser(
              id: 'cust-1',
              email: 'cust@laundrytrack.id',
            ),
          ),
          profileRepository: _StubProfileRepository(
            profile: const UserProfile(
              id: 'cust-1',
              email: 'cust@laundrytrack.id',
              fullName: 'Budi Customer',
              role: UserRole.customer,
              isActive: true,
            ),
          ),
        );
        addTearDown(authProvider.dispose);

        final serviceProvider = ServiceProvider(serviceRepository: repo);
        addTearDown(serviceProvider.dispose);

        await tester.pumpWidget(
          LaundryTrackApp(
            supabaseInitialized: true,
            connectivityProvider: connectivityProvider,
            authProvider: authProvider,
            serviceProvider: serviceProvider,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CustomerHomeScreen), findsOneWidget);
        expect(find.text('Cuci Kiloan'), findsOneWidget);
        expect(find.text('Cuci Nonaktif'), findsNothing);

        // Route Guard tetap mencegah Customer mengakses /admin/services.
        expect(
          AppRouter.resolveGuardedRoute(
            requestedRoute: AppRoutes.adminServices,
            auth: authProvider,
          ),
          AppRoutes.customerHome,
        );
      },
    );

    testWidgets(
      'AppRouter menghubungkan /admin/services ke AdminServicesScreen untuk role Admin',
      (WidgetTester tester) async {
        repo.storedServices.add(
          _makeService(id: '1', name: 'Cuci Setrika', price: 8000, isActive: true),
        );

        final connectivityProvider = ConnectivityProvider(
          autoInitialize: false,
          checkConnectivity: () async => const <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          onConnectivityChanged: () =>
              const Stream<List<ConnectivityResult>>.empty(),
        );
        await connectivityProvider.initialize();
        addTearDown(connectivityProvider.dispose);

        final authProvider = AuthProvider(
          authRepository: _StubAuthRepository(
            user: const AuthSessionUser(
              id: 'admin-1',
              email: 'admin@laundrytrack.id',
            ),
          ),
          profileRepository: _StubProfileRepository(
            profile: const UserProfile(
              id: 'admin-1',
              email: 'admin@laundrytrack.id',
              fullName: 'Admin Laundry',
              role: UserRole.admin,
              isActive: true,
            ),
          ),
        );
        await authProvider.initialize();
        addTearDown(authProvider.dispose);

        final serviceProvider = ServiceProvider(serviceRepository: repo);
        addTearDown(serviceProvider.dispose);

        final router = AppRouter(authProvider: authProvider);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ConnectivityProvider>.value(
                value: connectivityProvider,
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<ServiceProvider>.value(
                value: serviceProvider,
              ),
            ],
            child: MaterialApp(
              onGenerateRoute: router.onGenerateRoute,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(
                        context,
                      ).pushNamed(AppRoutes.adminServices),
                      child: const Text('Buka Kelola Layanan'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Buka Kelola Layanan'));
        await tester.pumpAndSettle();

        expect(find.byType(AdminServicesScreen), findsOneWidget);
        expect(find.text('Cuci Setrika'), findsOneWidget);
      },
    );
  });
}

class _StubAuthRepository implements AuthRepository {
  _StubAuthRepository({this.user});

  final AuthSessionUser? user;

  @override
  AuthSessionUser? get currentUser => user;

  @override
  Stream<AuthSessionEvent> get onAuthStateChange =>
      const Stream<AuthSessionEvent>.empty();

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<SignUpResult> signUpCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> signOut() async {}
}

class _StubProfileRepository implements ProfileRepository {
  _StubProfileRepository({this.profile});

  final UserProfile? profile;

  @override
  Future<UserProfile?> fetchCurrentUserProfile() async => profile;

  @override
  bool isAccountActive(UserProfile profile) => profile.isActive;
}
