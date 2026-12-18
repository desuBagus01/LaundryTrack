import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/models/handover_proof.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/models/payment.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/admin_dashboard_provider.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/handover_proof_provider.dart';
import 'package:laundry_track/repositories/admin_report_repository.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/repositories/storage_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/screens/admin/admin_dashboard_screen.dart';
import 'package:laundry_track/screens/admin/admin_orders_screen.dart';
import 'package:laundry_track/widgets/handover_proof_viewer.dart';
import 'package:provider/provider.dart';

class _FakeAdminReportRepository implements AdminReportRepository {
  final List<AdminOrderDetail> storedOrders = <AdminOrderDetail>[];

  Future<AdminDashboardSummary> Function()? onFetchDashboard;
  Future<List<AdminOrderSummary>> Function()? onFetchAllOrders;
  Future<AdminOrderDetail?> Function(String orderId)? onFetchOrderDetail;
  Future<void> Function(String orderId)? onDeleteEmptyOrder;

  int fetchDashboardCalls = 0;
  int fetchOrdersCalls = 0;
  int deleteCalls = 0;

  @override
  Future<AdminDashboardSummary> fetchDashboardSummary() async {
    fetchDashboardCalls++;
    if (onFetchDashboard != null) {
      return onFetchDashboard!();
    }

    final statusCounts = <OrderStatus, int>{
      for (final status in OrderStatus.values) status: 0,
    };
    var paidCount = 0;
    var paidCents = 0;
    var unpaidCount = 0;
    var unpaidCents = 0;

    for (final detail in storedOrders) {
      final status = detail.order.status;
      statusCounts[status] = (statusCounts[status] ?? 0) + 1;
      final payment = detail.payment;
      if (payment != null) {
        if (payment.isPaid) {
          paidCount++;
          paidCents += payment.amountInCents;
        } else {
          unpaidCount++;
          unpaidCents += payment.amountInCents;
        }
      }
    }

    return AdminDashboardSummary(
      statusCounts: Map<OrderStatus, int>.unmodifiable(statusCounts),
      totalOrders: storedOrders.length,
      paidCount: paidCount,
      paidTotalAmount: paidCents / 100.0,
      unpaidCount: unpaidCount,
      unpaidTotalAmount: unpaidCents / 100.0,
    );
  }

  @override
  Future<List<AdminOrderSummary>> fetchAllOrders() async {
    fetchOrdersCalls++;
    if (onFetchAllOrders != null) {
      return onFetchAllOrders!();
    }

    return storedOrders
        .map(
          (detail) => AdminOrderSummary(
            order: detail.order,
            customer: detail.customer,
            itemCount: detail.items.length,
            serviceNames: detail.items.map((item) => item.serviceName).toList(),
            payment: detail.payment,
          ),
        )
        .toList();
  }

  @override
  Future<AdminOrderDetail?> fetchOrderDetail(String orderId) async {
    if (onFetchOrderDetail != null) {
      return onFetchOrderDetail!(orderId);
    }
    for (final detail in storedOrders) {
      if (detail.order.id == orderId) {
        return detail;
      }
    }
    return null;
  }

  @override
  Future<SignedUrlResult> createHandoverProofSignedUrl(String storagePath) async {
    return SignedUrlResult(
      url: 'https://signed.supabase.local/$storagePath?token=test-admin',
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
  }

  @override
  Future<void> deleteEmptyOrder(String orderId) async {
    deleteCalls++;
    if (onDeleteEmptyOrder != null) {
      return onDeleteEmptyOrder!(orderId);
    }

    final index = storedOrders.indexWhere((d) => d.order.id == orderId);
    if (index == -1) {
      throw const AdminReportFailureException(
        'Pesanan tidak ditemukan atau sudah dihapus sebelumnya.',
      );
    }

    final target = storedOrders[index];
    if (target.order.status == OrderStatus.ditolak) {
      throw const AdminReportFailureException(
        'Pesanan berstatus Ditolak wajib disimpan sebagai riwayat dan tidak dapat dihapus.',
      );
    }
    if (target.order.status != OrderStatus.menungguKonfirmasi) {
      throw AdminReportFailureException(
        'Pesanan tidak dapat dihapus karena statusnya sudah berubah menjadi "${target.order.status.value}".',
      );
    }
    if (target.items.isNotEmpty) {
      throw const AdminReportFailureException(
        'Pesanan yang sudah memiliki item layanan tidak dapat dihapus.',
      );
    }
    if (target.handoverProof != null) {
      throw const AdminReportFailureException(
        'Pesanan yang memiliki bukti penyerahan tidak dapat dihapus.',
      );
    }
    if (target.payment?.isPaid ?? false) {
      throw const AdminReportFailureException(
        'Pesanan dengan riwayat pembayaran Sudah Dibayar tidak dapat dihapus.',
      );
    }

    storedOrders.removeAt(index);
  }
}

class _FakeStorageRepository implements StorageRepository {
  final Map<String, HandoverProof> proofsByOrderId = <String, HandoverProof>{};
  int signedUrlCalls = 0;

  @override
  String buildStoragePath({
    required String orderId,
    required String mimeType,
    int? timestampMs,
  }) => '$orderId/proof.jpg';

  @override
  Future<SignedUrlResult> createSignedUrl(
    String storagePath, {
    int expiresInSeconds = StorageValidation.defaultSignedUrlExpirySeconds,
  }) async {
    signedUrlCalls++;
    return SignedUrlResult(
      url: 'https://signed.supabase.local/$storagePath?token=admin-view',
      expiresAt: DateTime.now().add(Duration(seconds: expiresInSeconds)),
    );
  }

  @override
  Future<HandoverProof?> fetchHandoverProof(String orderId) async =>
      proofsByOrderId[orderId];

  @override
  Future<ImagePickResult> pickImageFromCamera() => throw UnimplementedError();

  @override
  Future<ImagePickResult> pickImageFromGallery() => throw UnimplementedError();

  @override
  Future<ImagePickResult?> retrieveLostImage() => throw UnimplementedError();

  @override
  Future<HandoverProof> uploadHandoverProof({
    required String orderId,
    required PickedImageFile image,
    String? targetStoragePath,
    bool storageAlreadyUploaded = false,
  }) => throw UnimplementedError();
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

AdminOrderDetail _makeOrderDetail({
  required String id,
  String customerId = 'cust-1',
  String customerName = 'Sinta Dewi',
  OrderStatus status = OrderStatus.menungguKonfirmasi,
  DeliveryMethod deliveryMethod = DeliveryMethod.ambilSendiri,
  double estimatedTotal = 16000,
  double? finalTotal,
  bool emptyItems = false,
  PaymentStatus paymentStatus = PaymentStatus.belumDibayar,
  double? paymentAmount,
  DateTime? paymentConfirmedAt,
  String? rejectionReason,
  HandoverProof? handoverProof,
}) {
  final effectiveAmount = paymentAmount ?? finalTotal ?? estimatedTotal;
  return AdminOrderDetail(
    order: Order(
      id: id,
      customerId: customerId,
      status: status,
      deliveryMethod: deliveryMethod,
      address: deliveryMethod == DeliveryMethod.diantarPetugas
          ? 'Jl. Merdeka No. 15'
          : null,
      rejectionReason: rejectionReason,
      estimatedTotal: emptyItems ? 0 : estimatedTotal,
      finalTotal: emptyItems ? null : finalTotal,
      createdAt: DateTime.utc(2026, 12, 18, 8, 0),
    ),
    customer: AdminCustomerInfo(
      id: customerId,
      fullName: customerName,
      email: 'sinta@laundrytrack.id',
      phone: '081234567890',
    ),
    items: emptyItems
        ? const <OrderItem>[]
        : <OrderItem>[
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
          ],
    payment: Payment(
      id: 'pay-$id',
      orderId: id,
      amount: emptyItems ? 0 : effectiveAmount,
      method: PaymentMethod.tunai,
      status: paymentStatus,
      confirmedBy: paymentStatus == PaymentStatus.sudahDibayar
          ? 'petugas-1'
          : null,
      confirmedAt: paymentStatus == PaymentStatus.sudahDibayar
          ? (paymentConfirmedAt ?? DateTime.utc(2026, 12, 18, 12, 0))
          : null,
    ),
    handoverProof: handoverProof,
  );
}

void main() {
  late _FakeAdminReportRepository repo;

  setUp(() {
    repo = _FakeAdminReportRepository();
  });

  group('A. Dashboard Provider', () {
    test('1 & 2. Berhasil mengambil jumlah pesanan per status dan ringkasan pembayaran', () async {
      repo.storedOrders.addAll(<AdminOrderDetail>[
        _makeOrderDetail(
          id: 'ord-1',
          status: OrderStatus.menungguKonfirmasi,
          estimatedTotal: 25000,
          paymentStatus: PaymentStatus.belumDibayar,
        ),
        _makeOrderDetail(
          id: 'ord-2',
          status: OrderStatus.sedangDiproses,
          estimatedTotal: 40000,
          paymentStatus: PaymentStatus.belumDibayar,
        ),
        _makeOrderDetail(
          id: 'ord-3',
          status: OrderStatus.selesai,
          estimatedTotal: 50000,
          finalTotal: 60000,
          paymentStatus: PaymentStatus.sudahDibayar,
        ),
        _makeOrderDetail(
          id: 'ord-4',
          status: OrderStatus.ditolak,
          estimatedTotal: 15000,
          rejectionReason: 'Di luar area layanan',
          paymentStatus: PaymentStatus.belumDibayar,
        ),
      ]);

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);

      final loaded = await provider.loadDashboard();

      expect(loaded, isTrue);
      expect(provider.hasLoadedDashboard, isTrue);
      expect(provider.isLoadingDashboard, isFalse);
      expect(provider.dashboardErrorMessage, isNull);

      final summary = provider.summary!;
      expect(summary.totalOrders, 4);
      expect(summary.countForStatus(OrderStatus.menungguKonfirmasi), 1);
      expect(summary.countForStatus(OrderStatus.sedangDiproses), 1);
      expect(summary.countForStatus(OrderStatus.selesai), 1);
      expect(summary.countForStatus(OrderStatus.ditolak), 1);
      expect(summary.countForStatus(OrderStatus.dikonfirmasi), 0);

      expect(summary.paidCount, 1);
      expect(summary.paidTotalAmount, 60000.0);
      expect(summary.unpaidCount, 3);
      expect(summary.unpaidTotalAmount, 80000.0);
    });

    test('3. Menangani kondisi data dashboard kosong', () async {
      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);

      final loaded = await provider.loadDashboard();

      expect(loaded, isTrue);
      expect(provider.isDashboardEmpty, isTrue);
      expect(provider.summary!.totalOrders, 0);
      expect(provider.summary!.paidCount, 0);
      expect(provider.summary!.paidTotalAmount, 0.0);
      expect(provider.summary!.unpaidCount, 0);
      expect(provider.summary!.unpaidTotalAmount, 0.0);
    });

    test('4. Menangani error ketika mengambil rekapitulasi dashboard', () async {
      repo.onFetchDashboard = () async =>
          throw const AdminReportFailureException(
            'Gagal memuat ringkasan dashboard.',
          );

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);

      final loaded = await provider.loadDashboard();

      expect(loaded, isFalse);
      expect(provider.isLoadingDashboard, isFalse);
      expect(provider.hasDashboardError, isTrue);
      expect(
        provider.dashboardErrorMessage,
        'Gagal memuat ringkasan dashboard.',
      );
      expect(provider.summary, isNull);
    });

    test('5. Berhasil melakukan refresh dashboard & menjaga data lama bila refresh gagal', () async {
      repo.storedOrders.add(
        _makeOrderDetail(
          id: 'ord-1',
          status: OrderStatus.selesai,
          finalTotal: 50000,
          paymentStatus: PaymentStatus.sudahDibayar,
        ),
      );

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadDashboard();
      expect(provider.summary!.paidTotalAmount, 50000);

      repo.storedOrders.add(
        _makeOrderDetail(
          id: 'ord-2',
          status: OrderStatus.selesai,
          finalTotal: 100000,
          paymentStatus: PaymentStatus.sudahDibayar,
        ),
      );

      expect(await provider.refreshDashboard(), isTrue);
      expect(provider.summary!.paidCount, 2);
      expect(provider.summary!.paidTotalAmount, 150000);

      repo.onFetchDashboard = () async =>
          throw const AdminReportFailureException('Koneksi terputus.');
      expect(await provider.refreshDashboard(), isFalse);
      expect(provider.dashboardErrorMessage, 'Koneksi terputus.');
      expect(provider.summary!.paidTotalAmount, 150000);
    });

    test('6. Tidak mengirim request berulang ketika loadDashboard atau loadOrders sedang berjalan', () async {
      final dashboardCompleter = Completer<AdminDashboardSummary>();
      final ordersCompleter = Completer<List<AdminOrderSummary>>();
      repo.onFetchDashboard = () => dashboardCompleter.future;
      repo.onFetchAllOrders = () => ordersCompleter.future;

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);

      final d1 = provider.loadDashboard();
      final d2 = await provider.loadDashboard();
      expect(d2, isFalse);
      expect(repo.fetchDashboardCalls, 1);

      dashboardCompleter.complete(
        const AdminDashboardSummary(
          statusCounts: <OrderStatus, int>{},
          totalOrders: 0,
          paidCount: 0,
          paidTotalAmount: 0,
          unpaidCount: 0,
          unpaidTotalAmount: 0,
        ),
      );
      expect(await d1, isTrue);

      final o1 = provider.loadOrders();
      final o2 = await provider.loadOrders();
      expect(o2, isFalse);
      expect(repo.fetchOrdersCalls, 1);

      ordersCompleter.complete(<AdminOrderSummary>[]);
      expect(await o1, isTrue);
    });
  });

  group('B. Daftar Pesanan', () {
    test('7 & 10. Mengambil seluruh pesanan dengan status operasional dan pembayaran terpisah', () async {
      repo.storedOrders.addAll(<AdminOrderDetail>[
        _makeOrderDetail(
          id: 'ord-1',
          customerName: 'Budi',
          status: OrderStatus.sedangDiproses,
          paymentStatus: PaymentStatus.belumDibayar,
        ),
        _makeOrderDetail(
          id: 'ord-2',
          customerName: 'Ani',
          status: OrderStatus.selesai,
          finalTotal: 32000,
          paymentStatus: PaymentStatus.sudahDibayar,
        ),
      ]);

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);

      expect(await provider.loadOrders(), isTrue);
      expect(provider.orders.length, 2);
      expect(provider.orders[0].order.status, OrderStatus.sedangDiproses);
      expect(provider.orders[0].payment?.status, PaymentStatus.belumDibayar);
      expect(provider.orders[1].order.status, OrderStatus.selesai);
      expect(provider.orders[1].payment?.status, PaymentStatus.sudahDibayar);

      provider.filterOrders(OrderStatus.selesai);
      expect(provider.filteredOrders.length, 1);
      expect(provider.filteredOrders.single.order.id, 'ord-2');
    });

    test('8. Menangani daftar pesanan kosong', () async {
      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);

      expect(await provider.loadOrders(), isTrue);
      expect(provider.orders, isEmpty);
      expect(provider.ordersErrorMessage, isNull);
    });

    test('9. Menangani error pengambilan daftar pesanan', () async {
      repo.onFetchAllOrders = () async =>
          throw const AdminReportFailureException('Gagal memuat pesanan.');

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);

      expect(await provider.loadOrders(), isFalse);
      expect(provider.hasOrdersError, isTrue);
      expect(provider.ordersErrorMessage, 'Gagal memuat pesanan.');
    });
  });

  group('C. Validasi Penghapusan Pesanan Kosong', () {
    test('11 & 16. Pesanan kosong Menunggu Konfirmasi berhasil dihapus lalu daftar dan dashboard diperbarui', () async {
      repo.storedOrders.addAll(<AdminOrderDetail>[
        _makeOrderDetail(
          id: 'ord-empty',
          status: OrderStatus.menungguKonfirmasi,
          emptyItems: true,
          paymentStatus: PaymentStatus.belumDibayar,
        ),
        _makeOrderDetail(
          id: 'ord-filled',
          status: OrderStatus.menungguKonfirmasi,
          emptyItems: false,
          estimatedTotal: 20000,
        ),
      ]);

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadDashboard();
      await provider.loadOrders();
      expect(provider.summary!.totalOrders, 2);
      expect(provider.orders.length, 2);

      final deleted = await provider.deleteEmptyOrder('ord-empty');

      expect(deleted, isTrue);
      expect(provider.actionErrorMessage, isNull);
      expect(provider.actionSuccessMessage, isNotNull);
      expect(provider.orders.length, 1);
      expect(provider.orders.single.order.id, 'ord-filled');
      expect(provider.summary!.totalOrders, 1);
    });

    test('12. Pesanan yang memiliki item tidak dapat dihapus', () async {
      repo.storedOrders.add(
        _makeOrderDetail(
          id: 'ord-with-items',
          status: OrderStatus.menungguKonfirmasi,
          emptyItems: false,
        ),
      );

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();

      expect(await provider.deleteEmptyOrder('ord-with-items'), isFalse);
      expect(provider.actionErrorMessage, contains('item layanan'));
      expect(provider.orders.length, 1);
    });

    test('13. Pesanan berstatus Ditolak tidak dapat dihapus meski tanpa item', () async {
      repo.storedOrders.add(
        _makeOrderDetail(
          id: 'ord-rejected',
          status: OrderStatus.ditolak,
          emptyItems: true,
          rejectionReason: 'Order tidak valid',
        ),
      );

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();

      expect(await provider.deleteEmptyOrder('ord-rejected'), isFalse);
      expect(provider.actionErrorMessage, contains('Ditolak'));
      expect(provider.orders.length, 1);
    });

    test('14. Pesanan berstatus selain Menunggu Konfirmasi tidak dapat dihapus', () async {
      repo.storedOrders.add(
        _makeOrderDetail(
          id: 'ord-processing',
          status: OrderStatus.sedangDiproses,
          emptyItems: true,
        ),
      );

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();

      expect(await provider.deleteEmptyOrder('ord-processing'), isFalse);
      expect(provider.actionErrorMessage, contains('Sedang Diproses'));
      expect(provider.orders.length, 1);
    });

    test('15. Penghapusan gagal ketika repository/database mengembalikan error', () async {
      repo.storedOrders.add(
        _makeOrderDetail(
          id: 'ord-err',
          status: OrderStatus.menungguKonfirmasi,
          emptyItems: true,
        ),
      );
      repo.onDeleteEmptyOrder = (_) async =>
          throw const AdminReportFailureException(
            'Akses ditolak. Pastikan Anda login menggunakan akun Admin aktif.',
            isPermissionDenied: true,
          );

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();

      expect(await provider.deleteEmptyOrder('ord-err'), isFalse);
      expect(provider.actionErrorMessage, contains('Akses ditolak'));
      expect(provider.orders.length, 1);
    });
  });

  group('D. Integrasi Widget & Route Guard T06', () {
    Widget wrapWithProviders({
      required Widget child,
      required AdminDashboardProvider dashboardProvider,
      HandoverProofProvider? handoverProofProvider,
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
            profileRepository: _StubProfileRepository(
              profile: const UserProfile(
                id: 'admin-1',
                email: 'admin@laundrytrack.id',
                fullName: 'Admin Utama',
                role: UserRole.admin,
                isActive: true,
              ),
            ),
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
          ChangeNotifierProvider<AdminDashboardProvider>.value(
            value: dashboardProvider,
          ),
          if (handoverProofProvider != null)
            ChangeNotifierProvider<HandoverProofProvider>.value(
              value: handoverProofProvider,
            ),
        ],
        child: MaterialApp(home: child),
      );
    }

    testWidgets('17 & 18. Dashboard menampilkan ringkasan, loading, error, dan refresh setelah kembali dari /admin/orders', (tester) async {
      final completer = Completer<AdminDashboardSummary>();
      repo.onFetchDashboard = () => completer.future;

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        wrapWithProviders(
          dashboardProvider: provider,
          child: const AdminDashboardScreen(),
        ),
      );
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Memuat ringkasan dashboard...'), findsOneWidget);

      completer.completeError(
        const AdminReportFailureException('Server tidak merespons.'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gagal Memuat Dashboard'), findsOneWidget);
      expect(find.text('Server tidak merespons.'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      // Kembalikan normal & tap Coba Lagi
      repo.onFetchDashboard = null;
      repo.storedOrders.addAll(<AdminOrderDetail>[
        _makeOrderDetail(
          id: 'ord-1',
          status: OrderStatus.selesai,
          finalTotal: 150000,
          paymentStatus: PaymentStatus.sudahDibayar,
        ),
        _makeOrderDetail(
          id: 'ord-2',
          status: OrderStatus.menungguKonfirmasi,
          estimatedTotal: 35000,
          paymentStatus: PaymentStatus.belumDibayar,
        ),
      ]);

      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Ringkasan Pembayaran Tunai'), findsOneWidget);
      expect(find.text('Rp 150.000'), findsOneWidget);
      expect(find.text('Rp 35.000'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Rekapitulasi Pesanan per Status'),
        200,
      );
      expect(find.text('Rekapitulasi Pesanan per Status'), findsOneWidget);
      expect(find.text('Pantau Semua Pesanan'), findsOneWidget);
    });

    testWidgets('19, 20, 21 & 22. AdminOrdersScreen, detail read-only + Signed URL T14, tombol hapus bersyarat & dialog konfirmasi', (tester) async {
      const orderWithProofId = 'ord-proof-1';
      final proof = HandoverProof(
        id: 'hp-1',
        orderId: orderWithProofId,
        uploadedBy: 'petugas-1',
        storagePath: '$orderWithProofId/bukti.png',
        uploadedAt: DateTime.utc(2026, 12, 18, 11, 30),
      );
      final storageRepo = _FakeStorageRepository()
        ..proofsByOrderId[orderWithProofId] = proof;
      final proofProvider = HandoverProofProvider(
        storageRepository: storageRepo,
      );
      addTearDown(proofProvider.dispose);

      repo.storedOrders.addAll(<AdminOrderDetail>[
        _makeOrderDetail(
          id: 'ord-empty-1',
          customerName: 'Customer Kosong',
          status: OrderStatus.menungguKonfirmasi,
          emptyItems: true,
          paymentStatus: PaymentStatus.belumDibayar,
        ),
        _makeOrderDetail(
          id: orderWithProofId,
          customerName: 'Customer Selesai',
          status: OrderStatus.selesai,
          finalTotal: 48000,
          paymentStatus: PaymentStatus.sudahDibayar,
          handoverProof: proof,
        ),
      ]);

      final provider = AdminDashboardProvider(repository: repo);
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        wrapWithProviders(
          dashboardProvider: provider,
          handoverProofProvider: proofProvider,
          child: AdminOrdersScreen(handoverProofProvider: proofProvider),
        ),
      );
      await tester.pumpAndSettle();

      // 19. Daftar pesanan & status terpisah
      expect(find.text('Customer Kosong'), findsOneWidget);
      expect(find.text('Customer Selesai'), findsOneWidget);
      expect(find.text('Rp 48.000'), findsOneWidget);

      // 21. Tombol hapus hanya muncul pada 1 pesanan kosong (bukan pada pesanan selesai)
      expect(find.text('Hapus Pesanan Kosong'), findsOneWidget);

      // 20. Buka detail pesanan selesai -> tampil item, pembayaran read-only, Signed URL T14, tanpa aksi operasional
      await tester.ensureVisible(find.text('Customer Selesai'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Customer Selesai'));
      await tester.pumpAndSettle();

      expect(find.text('Detail Pesanan (Admin)'), findsOneWidget);
      expect(find.text('Informasi Customer'), findsOneWidget);
      expect(find.text('Cuci Setrika'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Informasi Pembayaran'), 200);
      expect(find.text('Informasi Pembayaran'), findsOneWidget);
      expect(find.text('Konfirmasi Pembayaran Tunai'), findsNothing);
      expect(find.text('Terima Pesanan'), findsNothing);
      expect(find.text('Tolak Pesanan'), findsNothing);
      await tester.scrollUntilVisible(find.byType(HandoverProofViewer), 200);
      expect(find.byType(HandoverProofViewer), findsOneWidget);
      expect(storageRepo.signedUrlCalls, greaterThanOrEqualTo(1));
      expect(proofProvider.signedUrl, contains('$orderWithProofId/bukti.png'));
      expect(find.text('Unggah Foto Bukti'), findsNothing);
      expect(find.text('Hapus Foto'), findsNothing);

      // Kembali ke daftar pesanan
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 22. Uji dialog konfirmasi hapus (Batal dulu -> masih ada, lalu Hapus -> terhapus)
      await tester.ensureVisible(find.text('Hapus Pesanan Kosong'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Pesanan Kosong'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Pesanan Kosong?'), findsOneWidget);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Customer Kosong'), findsOneWidget);
      expect(repo.deleteCalls, 0);

      await tester.ensureVisible(find.text('Hapus Pesanan Kosong'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Pesanan Kosong'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Pesanan'));
      await tester.pumpAndSettle();

      expect(repo.deleteCalls, 1);
      expect(find.text('Customer Kosong'), findsNothing);
      expect(find.text('Customer Selesai'), findsOneWidget);
    });

    test('Route Guard mengisolasi /admin/dashboard dan /admin/orders khusus Admin', () async {
      final customerAuth = AuthProvider(
        authRepository: _StubAuthRepository(
          user: const AuthSessionUser(id: 'cust-1', email: 'cust@test.id'),
        ),
        profileRepository: _StubProfileRepository(
          profile: const UserProfile(
            id: 'cust-1',
            email: 'cust@test.id',
            fullName: 'Customer',
            role: UserRole.customer,
            isActive: true,
          ),
        ),
      );
      await customerAuth.initialize();
      addTearDown(customerAuth.dispose);

      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.adminDashboard,
          auth: customerAuth,
        ),
        AppRoutes.customerHome,
      );
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.adminOrders,
          auth: customerAuth,
        ),
        AppRoutes.customerHome,
      );

      final petugasAuth = AuthProvider(
        authRepository: _StubAuthRepository(
          user: const AuthSessionUser(id: 'pet-1', email: 'pet@test.id'),
        ),
        profileRepository: _StubProfileRepository(
          profile: const UserProfile(
            id: 'pet-1',
            email: 'pet@test.id',
            fullName: 'Petugas',
            role: UserRole.petugas,
            isActive: true,
          ),
        ),
      );
      await petugasAuth.initialize();
      addTearDown(petugasAuth.dispose);

      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.adminDashboard,
          auth: petugasAuth,
        ),
        AppRoutes.petugasOrders,
      );
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.adminOrders,
          auth: petugasAuth,
        ),
        AppRoutes.petugasOrders,
      );
    });
  });
}
