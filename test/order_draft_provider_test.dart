import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/providers/order_draft_provider.dart';
import 'package:laundry_track/providers/service_provider.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/location_repository.dart';
import 'package:laundry_track/repositories/order_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/repositories/service_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/screens/customer/create_order_screen.dart';
import 'package:laundry_track/screens/customer/customer_home_screen.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:provider/provider.dart';

class _FakeOrderRepository implements OrderRepository {
  List<LaundryService> activeServices = <LaundryService>[];
  Future<OrderSubmissionResult> Function(CreateOrderRequest request)?
  onCreateOrder;

  int createOrderCalls = 0;
  CreateOrderRequest? lastRequest;
  final List<CreateOrderRequest> requests = <CreateOrderRequest>[];

  @override
  Future<List<LaundryService>> fetchActiveServices() async {
    return List<LaundryService>.from(activeServices);
  }

  @override
  Future<OrderSubmissionResult> createOrder(CreateOrderRequest request) async {
    createOrderCalls++;
    lastRequest = request;
    requests.add(request);
    if (onCreateOrder != null) {
      return onCreateOrder!(request);
    }

    final orderId = 'order-$createOrderCalls';
    final servicesById = <String, LaundryService>{
      for (final s in activeServices) s.id: s,
    };

    final items = <OrderItem>[];
    var total = 0.0;
    for (var i = 0; i < request.items.length; i++) {
      final reqItem = request.items[i];
      final service = servicesById[reqItem.serviceId]!;
      final subtotal = double.parse(
        (service.price * reqItem.estimatedQty).toStringAsFixed(2),
      );
      total += subtotal;
      items.add(
        OrderItem(
          id: '$orderId-item-${i + 1}',
          orderId: orderId,
          serviceId: service.id,
          serviceName: service.name,
          unitPrice: service.price,
          estimatedQty: reqItem.estimatedQty,
          subtotal: subtotal,
        ),
      );
    }

    final isDelivery =
        request.deliveryMethod == DeliveryMethod.diantarPetugas;
    return OrderSubmissionResult(
      order: Order(
        id: orderId,
        customerId: 'cust-1',
        status: OrderStatus.menungguKonfirmasi,
        deliveryMethod: request.deliveryMethod,
        address: isDelivery ? request.location.normalizedAddress : null,
        latitude: isDelivery ? request.location.latitude : null,
        longitude: isDelivery ? request.location.longitude : null,
        customerNotes: request.customerNotes?.trim().isEmpty == true
            ? null
            : request.customerNotes?.trim(),
        estimatedTotal: double.parse(total.toStringAsFixed(2)),
      ),
      items: items,
    );
  }
}

class _FakeServiceRepository implements ServiceRepository {
  _FakeServiceRepository(this.services);

  final List<LaundryService> services;

  @override
  Future<List<LaundryService>> fetchActiveServices() async =>
      services.where((s) => s.isActive).toList();

  @override
  Future<List<LaundryService>> fetchAllServices() async => services;

  @override
  Future<LaundryService> createService({
    required String name,
    String? description,
    required String unit,
    required double price,
    bool isActive = true,
  }) => throw UnimplementedError();

  @override
  Future<LaundryService> toggleServiceStatus({
    required String id,
    required bool isActive,
  }) => throw UnimplementedError();

  @override
  Future<LaundryService> updateService({
    required String id,
    required String name,
    String? description,
    required String unit,
    required double price,
    required bool isActive,
  }) => throw UnimplementedError();
}

class _FakeLocationRepository implements LocationRepository {
  @override
  Future<LocationPermissionStatus> checkPermission() async =>
      LocationPermissionStatus.granted;

  @override
  Future<LocationFetchResult> getCurrentLocation() async {
    return const LocationFetchResult(
      status: LocationFetchOutcomeStatus.success,
      isServiceEnabled: true,
      permissionStatus: LocationPermissionStatus.granted,
      coordinates: LocationCoordinates(latitude: -8.65, longitude: 115.22),
    );
  }

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<void> openExternalMaps(LocationPoint location) async {}

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<LocationPermissionStatus> requestPermission() async =>
      LocationPermissionStatus.granted;
}

class _FakeAuthRepository implements AuthRepository {
  @override
  AuthSessionUser? get currentUser =>
      const AuthSessionUser(id: 'user-1', email: 'user@test.com');

  @override
  Stream<AuthSessionEvent> get onAuthStateChange => const Stream.empty();

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> signOut() async {}

  @override
  Future<SignUpResult> signUpCustomer({
    required String fullName,
    required String email,
    required String password,
  }) => throw UnimplementedError();
}

class _FakeProfileRepository implements ProfileRepository {
  _FakeProfileRepository(this._profile);

  final UserProfile _profile;

  @override
  Future<UserProfile?> fetchCurrentUserProfile() async => _profile;

  @override
  bool isAccountActive(UserProfile profile) => profile.isActive;
}

void main() {
  const cuciReguler = LaundryService(
    id: 'svc-1',
    name: 'Cuci Reguler',
    description: 'Cuci dan lipat rapi',
    unit: 'kg',
    price: 7000,
    isActive: true,
  );

  const cuciSepatu = LaundryService(
    id: 'svc-2',
    name: 'Cuci Sepatu',
    unit: 'pasang',
    price: 25000,
    isActive: true,
  );

  const layananNonaktif = LaundryService(
    id: 'svc-3',
    name: 'Cuci Karpet Lama',
    unit: 'meter',
    price: 15000,
    isActive: false,
  );

  group('Model Order & OrderItem', () {
    test('Order.fromJson dan OrderItem.fromJson memetakan kolom database dengan akurat', () {
      final order = Order.fromJson(<String, dynamic>{
        'id': 'ord-1',
        'customer_id': 'cust-1',
        'confirmed_by': null,
        'status': 'Menunggu Konfirmasi',
        'delivery_method': 'diantar_petugas',
        'address': 'Jl. Mawar No. 12',
        'latitude': -8.65,
        'longitude': 115.22,
        'customer_notes': 'Jangan pakai pewangi menyengat',
        'staff_notes': null,
        'rejection_reason': null,
        'estimated_total': '39000.00',
        'final_total': null,
        'created_at': '2026-12-18T10:00:00Z',
      });

      expect(order.status, OrderStatus.menungguKonfirmasi);
      expect(order.deliveryMethod, DeliveryMethod.diantarPetugas);
      expect(order.estimatedTotal, 39000.0);
      expect(order.address, 'Jl. Mawar No. 12');

      final item = OrderItem.fromJson(<String, dynamic>{
        'id': 'oi-1',
        'order_id': 'ord-1',
        'service_id': 'svc-1',
        'service_name': 'Cuci Reguler',
        'unit_price': 7000,
        'estimated_qty': '2.50',
        'actual_qty': null,
        'subtotal': '17500.00',
      });

      expect(item.estimatedQty, 2.5);
      expect(item.unitPrice, 7000.0);
      expect(item.subtotal, 17500.0);
      expect(item.actualQty, isNull);
    });
  });

  group('OrderDraftProvider', () {
    test('1. draft awal dalam kondisi kosong dan tidak terkunci', () {
      final repo = _FakeOrderRepository();
      final provider = OrderDraftProvider(orderRepository: repo);

      expect(provider.isEmpty, isTrue);
      expect(provider.items, isEmpty);
      expect(provider.itemCount, 0);
      expect(provider.estimatedTotal, 0.0);
      expect(provider.deliveryMethod, DeliveryMethod.ambilSendiri);
      expect(provider.isDraftLocked, isFalse);
      expect(provider.isSubmitting, isFalse);
      expect(provider.isSubmitted, isFalse);

      provider.dispose();
    });

    test('2 & 3. menambah layanan ke draft dan menggabungkan layanan yang sama tanpa duplikasi', () {
      final repo = _FakeOrderRepository();
      final provider = OrderDraftProvider(orderRepository: repo);

      expect(provider.addService(cuciReguler, quantity: 2), isTrue);
      expect(provider.itemCount, 1);
      expect(provider.quantityForService(cuciReguler.id), 2.0);

      expect(provider.addService(cuciReguler, quantity: 1.5), isTrue);
      expect(provider.itemCount, 1);
      expect(provider.quantityForService(cuciReguler.id), 3.5);
      expect(provider.estimatedTotal, 24500.0);

      provider.dispose();
    });

    test('4 & 7. mengubah jumlah/berat dan menghitung estimasi total berbagai satuan', () {
      final repo = _FakeOrderRepository();
      final provider = OrderDraftProvider(orderRepository: repo);

      provider.addService(cuciReguler, quantity: 2.0); // 14.000
      provider.addService(cuciSepatu, quantity: 1.0); // 25.000
      expect(provider.estimatedTotal, 39000.0);

      expect(provider.updateItemQuantity(cuciReguler.id, 3.5), isTrue); // 24.500
      expect(provider.incrementItem(cuciSepatu.id, step: 1), isTrue); // 50.000
      expect(provider.estimatedTotal, 74500.0);

      expect(provider.decrementItem(cuciSepatu.id, step: 1), isTrue); // 25.000
      expect(provider.estimatedTotal, 49500.0);

      provider.dispose();
    });

    test('5 & 6. menghapus satu item dan menghapus seluruh item mengembalikan draft kosong', () {
      final repo = _FakeOrderRepository();
      final provider = OrderDraftProvider(orderRepository: repo);

      provider.addService(cuciReguler, quantity: 2);
      provider.addService(cuciSepatu, quantity: 1);
      expect(provider.itemCount, 2);

      expect(provider.removeItem(cuciReguler.id), isTrue);
      expect(provider.itemCount, 1);
      expect(provider.containsService(cuciReguler.id), isFalse);
      expect(provider.estimatedTotal, 25000.0);

      expect(provider.removeItem(cuciSepatu.id), isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.estimatedTotal, 0.0);

      provider.addService(cuciReguler, quantity: 1);
      expect(provider.clearDraft(), isTrue);
      expect(provider.isEmpty, isTrue);

      provider.dispose();
    });

    test('8. menolak jumlah/berat tidak valid dan layanan nonaktif', () {
      final repo = _FakeOrderRepository();
      final provider = OrderDraftProvider(orderRepository: repo);

      expect(provider.addService(layananNonaktif), isFalse);
      expect(provider.isEmpty, isTrue);
      expect(provider.errorMessage, isNotNull);

      expect(provider.addService(cuciReguler, quantity: 0), isFalse);
      expect(provider.addService(cuciReguler, quantity: -2), isFalse);
      expect(provider.addService(cuciReguler, quantity: double.nan), isFalse);
      expect(provider.isEmpty, isTrue);

      provider.addService(cuciReguler, quantity: 2);
      expect(provider.updateItemQuantity(cuciReguler.id, 0), isFalse);
      expect(provider.updateItemQuantity(cuciReguler.id, -1), isFalse);
      expect(provider.quantityForService(cuciReguler.id), 2.0);

      provider.dispose();
    });

    test('9. menolak submit ketika draft kosong', () async {
      final repo = _FakeOrderRepository();
      final provider = OrderDraftProvider(orderRepository: repo);

      final result = await provider.submitOrder();

      expect(result, isFalse);
      expect(repo.createOrderCalls, 0);
      expect(provider.errorMessage, contains('minimal satu layanan'));
      expect(provider.isDraftLocked, isFalse);

      provider.dispose();
    });

    test('10. menolak submit diantar_petugas tanpa alamat', () async {
      final repo = _FakeOrderRepository();
      final provider = OrderDraftProvider(orderRepository: repo);

      provider.addService(cuciReguler, quantity: 2);
      provider.setDeliveryMethod(DeliveryMethod.diantarPetugas);
      provider.updateLocation(const LocationPoint(address: '   '));

      final result = await provider.submitOrder();

      expect(result, isFalse);
      expect(repo.createOrderCalls, 0);
      expect(provider.errorMessage, contains('Alamat pengantaran wajib diisi'));
      expect(provider.isDraftLocked, isFalse);

      provider.dispose();
    });

    test('11. mengizinkan alamat manual tanpa koordinat GPS untuk diantar_petugas', () async {
      final repo = _FakeOrderRepository()
        ..activeServices = <LaundryService>[cuciReguler];
      final provider = OrderDraftProvider(orderRepository: repo);

      provider.addService(cuciReguler, quantity: 2);
      provider.setDeliveryMethod(DeliveryMethod.diantarPetugas);
      provider.updateLocation(
        const LocationPoint(address: 'Jl. Diponegoro No. 45, Denpasar'),
      );

      final result = await provider.submitOrder();

      expect(result, isTrue);
      expect(repo.createOrderCalls, 1);
      expect(repo.lastRequest!.deliveryMethod, DeliveryMethod.diantarPetugas);
      expect(
        repo.lastRequest!.location.normalizedAddress,
        'Jl. Diponegoro No. 45, Denpasar',
      );
      expect(repo.lastRequest!.location.latitude, isNull);
      expect(repo.lastRequest!.location.longitude, isNull);
      expect(provider.submittedOrder!.order.latitude, isNull);
      expect(provider.submittedOrder!.order.longitude, isNull);

      provider.dispose();
    });

    test('12 & 13. submit berhasil membersihkan draft dan mengunci perubahan lanjutan', () async {
      final repo = _FakeOrderRepository()
        ..activeServices = <LaundryService>[cuciReguler, cuciSepatu];
      final provider = OrderDraftProvider(orderRepository: repo);

      provider.addService(cuciReguler, quantity: 2);
      provider.setDeliveryMethod(DeliveryMethod.ambilSendiri);
      provider.updateCustomerNotes('Pisahkan baju putih');

      final success = await provider.submitOrder();

      expect(success, isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.customerNotes, isEmpty);
      expect(provider.isDraftLocked, isTrue);
      expect(provider.isSubmitted, isTrue);
      expect(
        provider.submittedOrder!.order.status,
        OrderStatus.menungguKonfirmasi,
      );
      expect(provider.submittedOrder!.order.estimatedTotal, 14000.0);

      // Pastikan seluruh operasi mutasi draft ditolak setelah submit sukses.
      expect(provider.addService(cuciSepatu), isFalse);
      expect(provider.updateItemQuantity(cuciReguler.id, 5), isFalse);
      expect(provider.removeItem(cuciReguler.id), isFalse);
      expect(
        provider.setDeliveryMethod(DeliveryMethod.diantarPetugas),
        isFalse,
      );
      expect(await provider.submitOrder(), isFalse);
      expect(provider.isEmpty, isTrue);
      expect(repo.createOrderCalls, 1);

      provider.dispose();
    });

    test('14 & 16. submit gagal dan error repository mempertahankan draft tetap tersedia dan tidak terkunci', () async {
      final repo = _FakeOrderRepository()
        ..activeServices = <LaundryService>[cuciReguler]
        ..onCreateOrder = (_) async {
          throw const OrderFailureException(
            'Koneksi internet terputus. Periksa jaringan Anda.',
          );
        };
      final provider = OrderDraftProvider(orderRepository: repo);

      provider.addService(cuciReguler, quantity: 3);
      provider.setDeliveryMethod(DeliveryMethod.diantarPetugas);
      provider.updateLocation(
        const LocationPoint(
          latitude: -8.65,
          longitude: 115.22,
          address: 'Jl. Melati No. 5',
        ),
      );

      // Simulasi offline sebelum kirim
      final offlineResult = await provider.submitOrder(
        hasNetworkConnection: false,
      );
      expect(offlineResult, isFalse);
      expect(repo.createOrderCalls, 0);
      expect(provider.isDraftLocked, isFalse);
      expect(provider.itemCount, 1);

      // Simulasi error repository saat server gagal
      final serverErrorResult = await provider.submitOrder(
        hasNetworkConnection: true,
      );
      expect(serverErrorResult, isFalse);
      expect(repo.createOrderCalls, 1);
      expect(provider.isDraftLocked, isFalse);
      expect(provider.itemCount, 1);
      expect(provider.quantityForService(cuciReguler.id), 3.0);
      expect(
        provider.errorMessage,
        equals('Koneksi internet terputus. Periksa jaringan Anda.'),
      );

      provider.dispose();
    });

    test('15. mencegah submit ganda ketika proses submit masih berlangsung', () async {
      final completer = Completer<OrderSubmissionResult>();
      final repo = _FakeOrderRepository()
        ..activeServices = <LaundryService>[cuciReguler]
        ..onCreateOrder = (_) => completer.future;
      final provider = OrderDraftProvider(orderRepository: repo);

      provider.addService(cuciReguler, quantity: 2);

      final firstCall = provider.submitOrder();
      expect(provider.isSubmitting, isTrue);

      final secondCall = await provider.submitOrder();
      expect(secondCall, isFalse);
      expect(repo.createOrderCalls, 1);

      completer.complete(
        const OrderSubmissionResult(
          order: Order(
            id: 'ord-99',
            customerId: 'cust-1',
            status: OrderStatus.menungguKonfirmasi,
            deliveryMethod: DeliveryMethod.ambilSendiri,
            estimatedTotal: 14000,
          ),
          items: <OrderItem>[
            OrderItem(
              id: 'oi-99',
              orderId: 'ord-99',
              serviceId: 'svc-1',
              serviceName: 'Cuci Reguler',
              unitPrice: 7000,
              estimatedQty: 2,
              subtotal: 14000,
            ),
          ],
        ),
      );

      expect(await firstCall, isTrue);
      expect(provider.isSubmitting, isFalse);
      expect(provider.isDraftLocked, isTrue);
      expect(repo.createOrderCalls, 1);

      provider.dispose();
    });

    test('17. startNewOrder membuka sesi draft bersih setelah submit sukses tanpa mengirim ulang pesanan pertama', () async {
      final repo = _FakeOrderRepository()
        ..activeServices = <LaundryService>[cuciReguler, cuciSepatu];
      final provider = OrderDraftProvider(orderRepository: repo);

      provider.addService(cuciReguler, quantity: 2);
      provider.setDeliveryMethod(DeliveryMethod.diantarPetugas);
      provider.updateLocation(
        const LocationPoint(
          latitude: -8.65,
          longitude: 115.22,
          address: 'Jl. Pertama No. 1',
        ),
      );
      provider.updateCustomerNotes('Catatan pertama');

      expect(await provider.submitOrder(), isTrue);
      expect(provider.isDraftLocked, isTrue);
      expect(provider.submittedOrder?.order.id, 'order-1');

      provider.startNewOrder();

      expect(provider.isDraftLocked, isFalse);
      expect(provider.isSubmitted, isFalse);
      expect(provider.submittedOrder, isNull);
      expect(provider.isEmpty, isTrue);
      expect(provider.deliveryMethod, DeliveryMethod.ambilSendiri);
      expect(provider.location.isEmpty, isTrue);
      expect(provider.customerNotes, isEmpty);
      expect(provider.errorMessage, isNull);

      provider.addService(cuciSepatu, quantity: 1);
      expect(await provider.submitOrder(), isTrue);

      expect(repo.createOrderCalls, 2);
      expect(repo.requests[0].items.single.serviceId, cuciReguler.id);
      expect(repo.requests[1].items.single.serviceId, cuciSepatu.id);
      expect(repo.requests[1].deliveryMethod, DeliveryMethod.ambilSendiri);
      expect(repo.requests[1].location.isEmpty, isTrue);
      expect(repo.requests[1].customerNotes, isEmpty);
      expect(provider.submittedOrder?.order.id, 'order-2');

      provider.dispose();
    });
  });

  group('CreateOrderScreen & AppRouter', () {
    Future<void> scrollIntoView(WidgetTester tester, Finder finder) async {
      final listScrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        finder,
        150,
        scrollable: listScrollable,
      );
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('CreateOrderScreen menyematkan LocationPickerSection untuk diantar_petugas dan mengunci tampilan setelah submit', (tester) async {
      final orderRepo = _FakeOrderRepository()
        ..activeServices = <LaundryService>[cuciReguler];
      final draftProvider = OrderDraftProvider(orderRepository: orderRepo);
      final locationProvider = LocationProvider(
        locationRepository: _FakeLocationRepository(),
      );
      final serviceProvider = ServiceProvider(
        serviceRepository: _FakeServiceRepository(<LaundryService>[cuciReguler]),
      );
      final connectivityProvider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        onConnectivityChanged: () => const Stream.empty(),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<ConnectivityProvider>.value(
          value: connectivityProvider,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: CreateOrderScreen(
              draftProvider: draftProvider,
              locationProvider: locationProvider,
              serviceProvider: serviceProvider,
              connectivityProvider: connectivityProvider,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cuci Reguler'), findsOneWidget);
      await tester.tap(find.text('Tambah').first);
      await tester.pumpAndSettle();

      expect(draftProvider.itemCount, 1);

      // Pilih metode Diantar oleh Petugas -> LocationPickerSection tampil
      final deliveryOptionFinder = find.text(
        DeliveryMethod.diantarPetugas.label,
      );
      await scrollIntoView(tester, deliveryOptionFinder);
      await tester.tap(deliveryOptionFinder);
      await tester.pumpAndSettle();

      final fetchGpsFinder = find.text('Gunakan Lokasi Saat Ini');
      expect(fetchGpsFinder, findsOneWidget);
      await scrollIntoView(tester, fetchGpsFinder);
      await tester.tap(fetchGpsFinder);
      await tester.pumpAndSettle();

      final addressFinder = find.widgetWithText(
        TextFormField,
        'Alamat Lengkap *',
      );
      await scrollIntoView(tester, addressFinder);
      await tester.enterText(addressFinder, 'Jl. Teuku Umar No. 88');
      await tester.pumpAndSettle();

      final submitFinder = find.text('Kirim Pesanan');
      await scrollIntoView(tester, submitFinder);
      await tester.tap(submitFinder);
      await tester.pumpAndSettle();

      expect(orderRepo.createOrderCalls, 1);
      expect(find.text('Pesanan Berhasil Dikirim'), findsOneWidget);
      expect(find.text('Kirim Pesanan'), findsNothing);
      expect(draftProvider.isDraftLocked, isTrue);

      draftProvider.dispose();
      locationProvider.dispose();
      serviceProvider.dispose();
      connectivityProvider.dispose();
    });

    testWidgets('Customer dapat membuat pesanan kedua yang bersih setelah kembali ke katalog dari pesanan pertama', (tester) async {
      final orderRepo = _FakeOrderRepository()
        ..activeServices = <LaundryService>[cuciReguler, cuciSepatu];
      final draftProvider = OrderDraftProvider(orderRepository: orderRepo);
      final locationProvider = LocationProvider(
        locationRepository: _FakeLocationRepository(),
      );
      final serviceProvider = ServiceProvider(
        serviceRepository: _FakeServiceRepository(<LaundryService>[
          cuciReguler,
          cuciSepatu,
        ]),
      );
      final connectivityProvider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        onConnectivityChanged: () => const Stream.empty(),
      );
      final customerAuth = AuthProvider(
        authRepository: _FakeAuthRepository(),
        profileRepository: _FakeProfileRepository(
          const UserProfile(
            id: 'user-1',
            email: 'cust@test.com',
            fullName: 'Customer Test',
            role: UserRole.customer,
            isActive: true,
          ),
        ),
      );
      await customerAuth.initialize();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ConnectivityProvider>.value(
              value: connectivityProvider,
            ),
            ChangeNotifierProvider<AuthProvider>.value(value: customerAuth),
            ChangeNotifierProvider<ServiceProvider>.value(
              value: serviceProvider,
            ),
            ChangeNotifierProvider<LocationProvider>.value(
              value: locationProvider,
            ),
            ChangeNotifierProvider<OrderDraftProvider>.value(
              value: draftProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            initialRoute: AppRoutes.customerHome,
            onGenerateRoute: AppRouter(
              authProvider: customerAuth,
            ).onGenerateRoute,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Buka halaman Buat Pesanan dari CustomerHomeScreen
      expect(find.byType(CustomerHomeScreen), findsOneWidget);
      await tester.tap(find.text('Buat Pesanan'));
      await tester.pumpAndSettle();
      expect(find.byType(CreateOrderScreen), findsOneWidget);

      // 2. Pesanan pertama: Cuci Reguler + diantar_petugas + GPS + alamat + catatan
      await tester.tap(find.text('Tambah').first);
      await tester.pumpAndSettle();

      final deliveryOptionFinder = find.text(
        DeliveryMethod.diantarPetugas.label,
      );
      await scrollIntoView(tester, deliveryOptionFinder);
      await tester.tap(deliveryOptionFinder);
      await tester.pumpAndSettle();

      final fetchGpsFinder = find.text('Gunakan Lokasi Saat Ini');
      await scrollIntoView(tester, fetchGpsFinder);
      await tester.tap(fetchGpsFinder);
      await tester.pumpAndSettle();

      final addressFinder = find.widgetWithText(
        TextFormField,
        'Alamat Lengkap *',
      );
      await scrollIntoView(tester, addressFinder);
      await tester.enterText(addressFinder, 'Jl. Pesanan Pertama No. 10');
      await tester.pumpAndSettle();

      final notesFinder = find.widgetWithText(
        TextFormField,
        'Catatan untuk Petugas',
      );
      await scrollIntoView(tester, notesFinder);
      await tester.enterText(notesFinder, 'Catatan pesanan 1');
      await tester.pumpAndSettle();

      final submitFinder = find.text('Kirim Pesanan');
      await scrollIntoView(tester, submitFinder);
      await tester.tap(submitFinder);
      await tester.pumpAndSettle();

      expect(orderRepo.createOrderCalls, 1);
      expect(find.text('Pesanan Berhasil Dikirim'), findsOneWidget);
      expect(draftProvider.isDraftLocked, isTrue);
      expect(locationProvider.location.isEmpty, isTrue);

      // 3. Kembali ke katalog, lalu buka Buat Pesanan lagi
      final backFinder = find.widgetWithText(FilledButton, 'Kembali');
      await scrollIntoView(tester, backFinder);
      await tester.tap(backFinder);
      await tester.pumpAndSettle();
      expect(find.byType(CustomerHomeScreen), findsOneWidget);

      await tester.tap(find.text('Buat Pesanan'));
      await tester.pumpAndSettle();
      expect(find.byType(CreateOrderScreen), findsOneWidget);

      // Pastikan sesi pesanan kedua bersih, tidak terkunci, dan menampilkan katalog
      expect(draftProvider.isDraftLocked, isFalse);
      expect(draftProvider.isSubmitted, isFalse);
      expect(draftProvider.isEmpty, isTrue);
      expect(draftProvider.deliveryMethod, DeliveryMethod.ambilSendiri);
      expect(draftProvider.location.isEmpty, isTrue);
      expect(draftProvider.customerNotes, isEmpty);
      expect(locationProvider.location.isEmpty, isTrue);
      expect(locationProvider.latitude, isNull);
      expect(locationProvider.longitude, isNull);
      expect(locationProvider.address, isNull);
      expect(find.text('Pesanan Berhasil Dikirim'), findsNothing);
      expect(find.text('1. Pilih Layanan Laundry'), findsOneWidget);

      // 4. Tambahkan layanan kedua terlebih dahulu, lalu gulir ke tombol Kirim Pesanan
      final secondAddFinder = find.text('Tambah').at(1);
      await scrollIntoView(tester, secondAddFinder);
      await tester.tap(secondAddFinder);
      await tester.pumpAndSettle();
      expect(draftProvider.itemCount, 1);

      final secondSubmitFinder = find.text('Kirim Pesanan');
      await scrollIntoView(tester, secondSubmitFinder);
      expect(secondSubmitFinder, findsOneWidget);
      await tester.tap(secondSubmitFinder);
      await tester.pumpAndSettle();

      expect(orderRepo.createOrderCalls, 2);
      expect(orderRepo.requests[0].items.single.serviceId, cuciReguler.id);
      expect(orderRepo.requests[1].items.single.serviceId, cuciSepatu.id);
      expect(orderRepo.requests[1].deliveryMethod, DeliveryMethod.ambilSendiri);
      expect(orderRepo.requests[1].location.isEmpty, isTrue);
      expect(orderRepo.requests[1].customerNotes, isEmpty);
      expect(find.text('Pesanan Berhasil Dikirim'), findsOneWidget);

      customerAuth.dispose();
      draftProvider.dispose();
      locationProvider.dispose();
      serviceProvider.dispose();
      connectivityProvider.dispose();
    });

    testWidgets('Draft belum terkirim dan lokasi tetap dipertahankan saat kembali ke katalog maupun rebuild widget', (tester) async {
      final orderRepo = _FakeOrderRepository()
        ..activeServices = <LaundryService>[cuciReguler];
      final draftProvider = OrderDraftProvider(orderRepository: orderRepo);
      final locationProvider = LocationProvider(
        locationRepository: _FakeLocationRepository(),
      );
      final serviceProvider = ServiceProvider(
        serviceRepository: _FakeServiceRepository(<LaundryService>[cuciReguler]),
      );
      final connectivityProvider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        onConnectivityChanged: () => const Stream.empty(),
      );
      final customerAuth = AuthProvider(
        authRepository: _FakeAuthRepository(),
        profileRepository: _FakeProfileRepository(
          const UserProfile(
            id: 'user-1',
            email: 'cust@test.com',
            fullName: 'Customer Test',
            role: UserRole.customer,
            isActive: true,
          ),
        ),
      );
      await customerAuth.initialize();

      Widget buildApp({double textScale = 1.0}) {
        return MultiProvider(
          providers: [
            ChangeNotifierProvider<ConnectivityProvider>.value(
              value: connectivityProvider,
            ),
            ChangeNotifierProvider<AuthProvider>.value(value: customerAuth),
            ChangeNotifierProvider<ServiceProvider>.value(
              value: serviceProvider,
            ),
            ChangeNotifierProvider<LocationProvider>.value(
              value: locationProvider,
            ),
            ChangeNotifierProvider<OrderDraftProvider>.value(
              value: draftProvider,
            ),
          ],
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              initialRoute: AppRoutes.customerHome,
              onGenerateRoute: AppRouter(
                authProvider: customerAuth,
              ).onGenerateRoute,
            ),
          ),
        );
      }

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Buat Pesanan'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tambah').first);
      await tester.pumpAndSettle();

      final deliveryOptionFinder = find.text(
        DeliveryMethod.diantarPetugas.label,
      );
      await scrollIntoView(tester, deliveryOptionFinder);
      await tester.tap(deliveryOptionFinder);
      await tester.pumpAndSettle();

      final addressFinder = find.widgetWithText(
        TextFormField,
        'Alamat Lengkap *',
      );
      await scrollIntoView(tester, addressFinder);
      await tester.enterText(addressFinder, 'Jl. Draft Belum Kirim No. 5');
      await tester.pumpAndSettle();

      // Simulasi rebuild widget saat sedang berada di CreateOrderScreen
      await tester.pumpWidget(buildApp(textScale: 1.1));
      await tester.pumpAndSettle();
      expect(draftProvider.itemCount, 1);
      expect(
        draftProvider.location.normalizedAddress,
        'Jl. Draft Belum Kirim No. 5',
      );

      // Kembali ke katalog tanpa submit, lalu buka Buat Pesanan lagi
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(CustomerHomeScreen), findsOneWidget);

      await tester.tap(find.text('Buat Pesanan'));
      await tester.pumpAndSettle();
      expect(find.byType(CreateOrderScreen), findsOneWidget);

      expect(draftProvider.isDraftLocked, isFalse);
      expect(draftProvider.itemCount, 1);
      expect(draftProvider.deliveryMethod, DeliveryMethod.diantarPetugas);
      expect(
        draftProvider.location.normalizedAddress,
        'Jl. Draft Belum Kirim No. 5',
      );
      expect(locationProvider.address, 'Jl. Draft Belum Kirim No. 5');

      customerAuth.dispose();
      draftProvider.dispose();
      locationProvider.dispose();
      serviceProvider.dispose();
      connectivityProvider.dispose();
    });

    test('AppRouter hanya mengizinkan role customer mengakses /customer/order/create', () async {
      final customerAuth = AuthProvider(
        authRepository: _FakeAuthRepository(),
        profileRepository: _FakeProfileRepository(
          const UserProfile(
            id: 'user-1',
            email: 'cust@test.com',
            fullName: 'Customer Test',
            role: UserRole.customer,
            isActive: true,
          ),
        ),
      );
      await customerAuth.initialize();

      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.customerOrderCreate,
          auth: customerAuth,
        ),
        equals(AppRoutes.customerOrderCreate),
      );

      final petugasAuth = AuthProvider(
        authRepository: _FakeAuthRepository(),
        profileRepository: _FakeProfileRepository(
          const UserProfile(
            id: 'user-2',
            email: 'petugas@test.com',
            fullName: 'Petugas Test',
            role: UserRole.petugas,
            isActive: true,
          ),
        ),
      );
      await petugasAuth.initialize();

      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.customerOrderCreate,
          auth: petugasAuth,
        ),
        equals(AppRoutes.petugasOrders),
      );

      customerAuth.dispose();
      petugasAuth.dispose();
    });
  });
}
