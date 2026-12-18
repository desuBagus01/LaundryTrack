import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/customer_order_provider.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/screens/customer/customer_order_detail_screen.dart';
import 'package:laundry_track/screens/customer/customer_orders_screen.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/order_status_badge.dart';
import 'package:provider/provider.dart';

class _FakeCustomerOrderRepository implements CustomerOrderRepository {
  String? activeCustomerId = 'cust-a';
  final List<CustomerOrderDetail> storedDetails = <CustomerOrderDetail>[];

  Future<List<CustomerOrderSummary>> Function()? onFetchOrders;
  Future<CustomerOrderDetail?> Function(String orderId)? onFetchDetail;

  int fetchOrdersCallCount = 0;
  int fetchDetailCallCount = 0;

  @override
  String? get currentCustomerId => activeCustomerId;

  @override
  Future<List<CustomerOrderSummary>> fetchCustomerOrders() async {
    fetchOrdersCallCount++;
    if (onFetchOrders != null) {
      return onFetchOrders!();
    }
    return storedDetails
        .where((detail) => detail.order.customerId == activeCustomerId)
        .map(
          (detail) => CustomerOrderSummary(
            order: detail.order,
            itemCount: detail.items.length,
            serviceNames: detail.items.map((item) => item.serviceName).toList(),
            payment: detail.payment,
          ),
        )
        .toList();
  }

  @override
  Future<CustomerOrderDetail?> fetchCustomerOrderDetail(String orderId) async {
    fetchDetailCallCount++;
    if (onFetchDetail != null) {
      return onFetchDetail!(orderId);
    }
    for (final detail in storedDetails) {
      if (detail.order.id == orderId &&
          detail.order.customerId == activeCustomerId) {
        return detail;
      }
    }
    return null;
  }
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

CustomerOrderDetail _makeOrderDetail({
  required String id,
  String customerId = 'cust-a',
  OrderStatus status = OrderStatus.menungguKonfirmasi,
  DeliveryMethod deliveryMethod = DeliveryMethod.ambilSendiri,
  double estimatedTotal = 16000,
  double? finalTotal,
  String? staffNotes,
  String? rejectionReason,
  String paymentStatus = 'Belum Dibayar',
  HandoverProofSummary? handoverProof,
}) {
  final order = Order(
    id: id,
    customerId: customerId,
    status: status,
    deliveryMethod: deliveryMethod,
    address: deliveryMethod == DeliveryMethod.diantarPetugas
        ? 'Jl. Merdeka No. 10'
        : null,
    staffNotes: staffNotes,
    rejectionReason: rejectionReason,
    estimatedTotal: estimatedTotal,
    finalTotal: finalTotal,
    createdAt: DateTime.utc(2026, 12, 18, 7, 30),
  );

  final items = <OrderItem>[
    OrderItem(
      id: '$id-item-1',
      orderId: id,
      serviceId: 'svc-1',
      serviceName: 'Cuci Setrika',
      unitPrice: 8000,
      estimatedQty: 2,
      actualQty: finalTotal != null ? 2.5 : null,
      subtotal: finalTotal ?? estimatedTotal,
    ),
  ];

  final payment = OrderPaymentSummary(
    id: 'pay-$id',
    orderId: id,
    amount: finalTotal ?? estimatedTotal,
    method: 'tunai',
    status: paymentStatus,
    confirmedAt: paymentStatus == 'Sudah Dibayar'
        ? DateTime.utc(2026, 12, 18, 12, 0)
        : null,
  );

  return CustomerOrderDetail(
    order: order,
    items: items,
    payment: payment,
    handoverProof: handoverProof,
  );
}

void main() {
  late _FakeCustomerOrderRepository repo;

  setUp(() {
    repo = _FakeCustomerOrderRepository();
  });

  group('CustomerOrderProvider', () {
    test('1. State awal Provider bersih sebelum memuat data', () {
      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      expect(provider.orders, isEmpty);
      expect(provider.filteredOrders, isEmpty);
      expect(provider.selectedOrder, isNull);
      expect(provider.selectedStatusFilter, isNull);
      expect(provider.isLoading, isFalse);
      expect(provider.isRefreshing, isFalse);
      expect(provider.isLoadingDetail, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.detailNotFound, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.detailErrorMessage, isNull);
    });

    test('2. Memuat daftar pesanan Customer berhasil', () async {
      repo.storedDetails.addAll(<CustomerOrderDetail>[
        _makeOrderDetail(id: 'ord-1', customerId: 'cust-a'),
        _makeOrderDetail(
          id: 'ord-2',
          customerId: 'cust-a',
          status: OrderStatus.sedangDiproses,
        ),
      ]);

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadOrders();

      expect(success, isTrue);
      expect(provider.hasLoaded, isTrue);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.orders.length, 2);
      expect(provider.filteredOrders.length, 2);
    });

    test('3. Memuat daftar pesanan kosong ditangani dengan benar', () async {
      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadOrders();

      expect(success, isTrue);
      expect(provider.hasLoaded, isTrue);
      expect(provider.orders, isEmpty);
      expect(provider.filteredOrders, isEmpty);
      expect(provider.errorMessage, isNull);
    });

    test('4. Menangani error ketika memuat daftar pesanan', () async {
      repo.onFetchOrders = () async => throw const CustomerOrderFailureException(
        'Tidak dapat memuat riwayat pesanan.',
      );

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadOrders();

      expect(success, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isTrue);
      expect(provider.errorMessage, 'Tidak dapat memuat riwayat pesanan.');
      expect(provider.orders, isEmpty);
    });

    test('5. Refresh berhasil memperbarui daftar pesanan dan mempertahankan filter', () async {
      repo.storedDetails.add(
        _makeOrderDetail(
          id: 'ord-1',
          customerId: 'cust-a',
          status: OrderStatus.menungguKonfirmasi,
        ),
      );

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();
      provider.filterOrders(OrderStatus.sedangDiproses);
      expect(provider.filteredOrders, isEmpty);

      repo.storedDetails.add(
        _makeOrderDetail(
          id: 'ord-2',
          customerId: 'cust-a',
          status: OrderStatus.sedangDiproses,
        ),
      );

      final refreshed = await provider.refreshOrders();

      expect(refreshed, isTrue);
      expect(provider.isRefreshing, isFalse);
      expect(provider.orders.length, 2);
      expect(provider.selectedStatusFilter, OrderStatus.sedangDiproses);
      expect(provider.filteredOrders.length, 1);
      expect(provider.filteredOrders.single.order.id, 'ord-2');
    });

    test('6. Refresh gagal tetap mempertahankan data lama yang masih valid', () async {
      repo.storedDetails.add(
        _makeOrderDetail(id: 'ord-1', customerId: 'cust-a'),
      );

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();
      expect(provider.orders.length, 1);

      repo.onFetchOrders = () async => throw const CustomerOrderFailureException(
        'Koneksi jaringan bermasalah.',
      );

      final refreshed = await provider.refreshOrders();

      expect(refreshed, isFalse);
      expect(provider.isRefreshing, isFalse);
      expect(provider.errorMessage, 'Koneksi jaringan bermasalah.');
      expect(provider.orders.length, 1);
      expect(provider.orders.single.order.id, 'ord-1');
    });

    test('7. Filter status pesanan hanya memengaruhi tampilan tanpa mengubah data asli', () async {
      repo.storedDetails.addAll(<CustomerOrderDetail>[
        _makeOrderDetail(
          id: 'ord-1',
          status: OrderStatus.menungguKonfirmasi,
        ),
        _makeOrderDetail(
          id: 'ord-2',
          status: OrderStatus.sedangDiproses,
        ),
        _makeOrderDetail(
          id: 'ord-3',
          status: OrderStatus.selesai,
          paymentStatus: 'Sudah Dibayar',
        ),
      ]);

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();

      provider.filterOrders(OrderStatus.selesai);
      expect(provider.filteredOrders.length, 1);
      expect(provider.filteredOrders.single.order.id, 'ord-3');
      expect(provider.orders.length, 3);

      provider.filterOrders(null);
      expect(provider.filteredOrders.length, 3);
    });

    test('8. Memuat detail pesanan berhasil beserta item dan status pembayaran', () async {
      repo.storedDetails.add(
        _makeOrderDetail(
          id: 'ord-1',
          customerId: 'cust-a',
          status: OrderStatus.dikonfirmasi,
          staffNotes: 'Pakaian sudah dicek.',
          paymentStatus: 'Belum Dibayar',
        ),
      );

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final loaded = await provider.loadOrderDetail('ord-1');

      expect(loaded, isTrue);
      expect(provider.isLoadingDetail, isFalse);
      expect(provider.detailNotFound, isFalse);
      expect(provider.selectedOrder, isNotNull);
      expect(provider.selectedOrder!.order.id, 'ord-1');
      expect(provider.selectedOrder!.order.staffNotes, 'Pakaian sudah dicek.');
      expect(provider.selectedOrder!.items.length, 1);
      expect(provider.selectedOrder!.payment?.status, 'Belum Dibayar');
    });

    test('9. Detail pesanan tidak ditemukan atau milik Customer lain ditolak', () async {
      repo.storedDetails.add(
        _makeOrderDetail(id: 'ord-milik-b', customerId: 'cust-b'),
      );

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final foundOther = await provider.loadOrderDetail('ord-milik-b');
      expect(foundOther, isFalse);
      expect(provider.selectedOrder, isNull);
      expect(provider.detailNotFound, isTrue);
      expect(provider.isLoadingDetail, isFalse);

      final foundMissing = await provider.loadOrderDetail('ord-tidak-ada');
      expect(foundMissing, isFalse);
      expect(provider.selectedOrder, isNull);
      expect(provider.detailNotFound, isTrue);
    });

    test('10. Error saat memuat detail ditangani dengan aman', () async {
      repo.onFetchDetail = (_) async =>
          throw const CustomerOrderFailureException('Gagal memuat detail.');

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final loaded = await provider.loadOrderDetail('ord-1');

      expect(loaded, isFalse);
      expect(provider.isLoadingDetail, isFalse);
      expect(provider.hasDetailError, isTrue);
      expect(provider.detailErrorMessage, 'Gagal memuat detail.');
      expect(provider.selectedOrder, isNull);
    });

    test('11. Status loading list, refresh, dan detail diperbarui sesuai siklus async', () async {
      final listCompleter = Completer<List<CustomerOrderSummary>>();
      repo.onFetchOrders = () => listCompleter.future;

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final listLoadingHistory = <bool>[];
      provider.addListener(() {
        listLoadingHistory.add(provider.isLoading);
      });

      final future = provider.loadOrders();
      expect(provider.isLoading, isTrue);

      listCompleter.complete(<CustomerOrderSummary>[]);
      await future;

      expect(provider.isLoading, isFalse);
      expect(listLoadingHistory, <bool>[true, false]);

      final detailCompleter = Completer<CustomerOrderDetail?>();
      repo.onFetchDetail = (_) => detailCompleter.future;

      final detailFuture = provider.loadOrderDetail('ord-1');
      expect(provider.isLoadingDetail, isTrue);

      detailCompleter.complete(null);
      await detailFuture;
      expect(provider.isLoadingDetail, isFalse);
    });

    test('12. Data pesanan hanya berasal dari identitas Customer aktif pada repository', () async {
      final foreignOrder = _makeOrderDetail(
        id: 'ord-foreign',
        customerId: 'cust-b',
      );
      final ownOrder = _makeOrderDetail(
        id: 'ord-own',
        customerId: 'cust-a',
      );

      // Simulasi pertahanan lapis Provider apabila repository mengembalikan baris asing.
      repo.activeCustomerId = 'cust-a';
      repo.onFetchOrders = () async => <CustomerOrderSummary>[
        CustomerOrderSummary(
          order: foreignOrder.order,
          itemCount: 1,
          serviceNames: const <String>['Cuci'],
        ),
        CustomerOrderSummary(
          order: ownOrder.order,
          itemCount: 1,
          serviceNames: const <String>['Cuci'],
        ),
      ];
      repo.onFetchDetail = (_) async => foreignOrder;

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      await provider.loadOrders();
      expect(provider.orders.length, 1);
      expect(provider.orders.single.order.customerId, 'cust-a');

      final detailLoaded = await provider.loadOrderDetail('ord-foreign');
      expect(detailLoaded, isFalse);
      expect(provider.selectedOrder, isNull);
      expect(provider.detailNotFound, isTrue);
    });

    test('Mencegah response detail lama menimpa pesanan terbaru dan aman saat dispose', () async {
      final completer1 = Completer<CustomerOrderDetail?>();
      final completer2 = Completer<CustomerOrderDetail?>();

      repo.onFetchDetail = (id) =>
          id == 'ord-1' ? completer1.future : completer2.future;

      final provider = CustomerOrderProvider(repository: repo);
      final firstCall = provider.loadOrderDetail('ord-1');
      final secondCall = provider.loadOrderDetail('ord-2');

      completer2.complete(_makeOrderDetail(id: 'ord-2'));
      expect(await secondCall, isTrue);
      expect(provider.selectedOrder?.order.id, 'ord-2');

      completer1.complete(_makeOrderDetail(id: 'ord-1'));
      expect(await firstCall, isFalse);
      expect(provider.selectedOrder?.order.id, 'ord-2');

      var notifyCount = 0;
      provider.addListener(() => notifyCount++);
      provider.dispose();
      expect(notifyCount, 0);
    });
  });

  group('Pemetaan Status Pesanan & Alur Metode Layanan (PRD 6.3)', () {
    test('13. Mendukung seluruh 10 status PRD 6.3, variasi Siap Diambil/Diantar, & fallback', () {
      for (final status in OrderStatus.values) {
        final visual = resolveOrderStatusVisual(status: status);
        expect(visual.label, isNotEmpty);
        expect(visual.category, isNot(OrderStatusVisualCategory.unknown));
      }

      expect(
        resolveOrderStatusVisual(
          status: OrderStatus.siapDiambilAtauDiantar,
          deliveryMethod: DeliveryMethod.ambilSendiri,
        ).label,
        'Siap Diambil',
      );
      expect(
        resolveOrderStatusVisual(
          status: OrderStatus.siapDiambilAtauDiantar,
          deliveryMethod: DeliveryMethod.diantarPetugas,
        ).label,
        'Siap Diantar',
      );

      final unknownVisual = resolveOrderStatusVisual(rawStatus: 'status_asing');
      expect(unknownVisual.category, OrderStatusVisualCategory.unknown);
      expect(unknownVisual.label, 'Status Tidak Dikenal');
    });

    test('14 & 15. Status Ditolak terminal & perbedaan alur ambil_sendiri vs diantar_petugas', () {
      final selfPickupSteps = orderTrackingStepsFor(DeliveryMethod.ambilSendiri);
      final deliverySteps = orderTrackingStepsFor(DeliveryMethod.diantarPetugas);

      expect(selfPickupSteps.contains(OrderStatus.dalamPengantaran), isFalse);
      expect(selfPickupSteps.contains(OrderStatus.ditolak), isFalse);
      expect(selfPickupSteps.length, 8);

      expect(deliverySteps.contains(OrderStatus.dalamPengantaran), isTrue);
      expect(deliverySteps.contains(OrderStatus.ditolak), isFalse);
      expect(deliverySteps.length, 9);

      expect(
        resolveOrderStatusVisual(status: OrderStatus.ditolak).category,
        OrderStatusVisualCategory.rejected,
      );
    });

    test('16. OrderPaymentSummary memetakan status Belum Dibayar & Sudah Dibayar', () {
      final unpaid = OrderPaymentSummary.fromJson(<String, dynamic>{
        'id': 'pay-1',
        'order_id': 'ord-1',
        'amount': '16000.00',
        'method': 'tunai',
        'status': 'Belum Dibayar',
      });
      expect(unpaid.isPaid, isFalse);
      expect(unpaid.status, 'Belum Dibayar');
      expect(unpaid.amount, 16000.0);

      final paid = OrderPaymentSummary.fromJson(<String, dynamic>{
        'id': 'pay-2',
        'order_id': 'ord-2',
        'amount': 20000,
        'method': 'tunai',
        'status': 'Sudah Dibayar',
        'confirmed_at': '2026-12-18T10:00:00Z',
      });
      expect(paid.isPaid, isTrue);
      expect(paid.confirmedAt, isNotNull);
    });
  });

  group('Widget & Route Integration T05', () {
    Widget wrapWithApp({
      required Widget child,
      required CustomerOrderProvider orderProvider,
      AuthProvider? authProvider,
    }) {
      final connectivityProvider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        onConnectivityChanged: () =>
            const Stream<List<ConnectivityResult>>.empty(),
      );
      addTearDown(connectivityProvider.dispose);

      final ownsAuth = authProvider == null;
      final activeAuth =
          authProvider ??
          AuthProvider(
            authRepository: _StubAuthRepository(),
            profileRepository: _StubProfileRepository(),
          );
      if (ownsAuth) {
        addTearDown(activeAuth.dispose);
      }

      return MultiProvider(
        providers: [
          ChangeNotifierProvider<ConnectivityProvider>.value(
            value: connectivityProvider,
          ),
          ChangeNotifierProvider<AuthProvider>.value(value: activeAuth),
          ChangeNotifierProvider<CustomerOrderProvider>.value(
            value: orderProvider,
          ),
        ],
        child: MaterialApp(home: child),
      );
    }

    testWidgets('OrderStatusBadge menampilkan label sesuai metode layanan & fallback', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                OrderStatusBadge(
                  status: OrderStatus.siapDiambilAtauDiantar,
                  deliveryMethod: DeliveryMethod.ambilSendiri,
                ),
                OrderStatusBadge(
                  status: OrderStatus.siapDiambilAtauDiantar,
                  deliveryMethod: DeliveryMethod.diantarPetugas,
                ),
                OrderStatusBadge(rawStatus: 'status_tidak_valid'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Siap Diambil'), findsOneWidget);
      expect(find.text('Siap Diantar'), findsOneWidget);
      expect(find.text('Status Tidak Dikenal'), findsOneWidget);
    });

    testWidgets('CustomerOrdersScreen menampilkan empty state lalu daftar pesanan saat tersedia', (
      WidgetTester tester,
    ) async {
      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        wrapWithApp(
          orderProvider: provider,
          child: const CustomerOrdersScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EmptyStateWidget), findsOneWidget);
      expect(find.text('Belum Ada Pesanan'), findsOneWidget);

      repo.storedDetails.add(
        _makeOrderDetail(
          id: 'ord-12345678',
          status: OrderStatus.sedangDiproses,
          paymentStatus: 'Belum Dibayar',
        ),
      );
      await provider.refreshOrders();
      await tester.pumpAndSettle();

      expect(find.text('Pesanan #ORD-1234'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(OrderStatusBadge),
          matching: find.text('Sedang Diproses'),
        ),
        findsOneWidget,
      );
      expect(find.text('Belum Dibayar'), findsOneWidget);
    });

    testWidgets('CustomerOrderDetailScreen menampilkan alasan penolakan, slot T10, dan slot T14', (
      WidgetTester tester,
    ) async {
      repo.storedDetails.add(
        _makeOrderDetail(
          id: 'ord-rejected',
          status: OrderStatus.ditolak,
          staffNotes: 'Mohon maaf kapasitas penuh.',
          rejectionReason: 'Mesin sedang perawatan.',
          paymentStatus: 'Belum Dibayar',
        ),
      );

      final provider = CustomerOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        wrapWithApp(
          orderProvider: provider,
          child: const CustomerOrderDetailScreen(orderId: 'ord-rejected'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pesanan Ditolak'), findsOneWidget);
      expect(find.text('Mesin sedang perawatan.'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Belum tersedia'), 200);
      expect(find.text('Belum tersedia'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Mohon maaf kapasitas penuh.'),
        200,
      );
      expect(find.text('Mohon maaf kapasitas penuh.'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Belum Dibayar'), 200);
      expect(find.text('Belum Dibayar'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Bukti Penyerahan'), 200);
      expect(find.text('Bukti Penyerahan'), findsOneWidget);
    });

    test('Route Guard mengisolasi /customer/orders dan /customer/orders/:id khusus Customer', () async {
      final adminAuth = AuthProvider(
        authRepository: _StubAuthRepository(
          user: const AuthSessionUser(id: 'admin-1', email: 'admin@test.id'),
        ),
        profileRepository: _StubProfileRepository(
          profile: const UserProfile(
            id: 'admin-1',
            email: 'admin@test.id',
            fullName: 'Admin',
            role: UserRole.admin,
            isActive: true,
          ),
        ),
      );
      await adminAuth.initialize();
      addTearDown(adminAuth.dispose);

      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.customerOrders,
          auth: adminAuth,
        ),
        AppRoutes.adminDashboard,
      );
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.customerOrderDetail('ord-1'),
          auth: adminAuth,
        ),
        AppRoutes.adminDashboard,
      );
    });
  });
}
