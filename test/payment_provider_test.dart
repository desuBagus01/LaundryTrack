import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/models/handover_proof.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/models/payment.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/customer_order_provider.dart';
import 'package:laundry_track/providers/handover_proof_provider.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/providers/payment_provider.dart';
import 'package:laundry_track/providers/petugas_order_provider.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/repositories/location_repository.dart';
import 'package:laundry_track/repositories/payment_repository.dart';
import 'package:laundry_track/repositories/petugas_order_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/repositories/storage_repository.dart';
import 'package:laundry_track/screens/customer/customer_order_detail_screen.dart';
import 'package:laundry_track/screens/petugas/petugas_order_detail_screen.dart';
import 'package:laundry_track/widgets/payment_status_section.dart';
import 'package:provider/provider.dart';

class _FakePaymentRepository implements PaymentRepository {
  final Map<String, Payment> storedPayments = <String, Payment>{};
  String activePetugasId = 'petugas-1';
  bool callerIsCustomer = false;

  Future<Payment?> Function(String orderId)? onFetchPayment;
  Future<Payment> Function(String orderId)? onConfirmCashPayment;

  int fetchCallCount = 0;
  int confirmCallCount = 0;

  @override
  Future<Payment?> fetchPaymentByOrderId(String orderId) async {
    fetchCallCount++;
    if (onFetchPayment != null) {
      return onFetchPayment!(orderId);
    }
    return storedPayments[orderId];
  }

  @override
  Future<PaymentStatus> fetchPaymentStatus(String orderId) async {
    final payment = await fetchPaymentByOrderId(orderId);
    return payment?.status ?? PaymentStatus.belumDibayar;
  }

  @override
  Future<Payment> confirmCashPayment(String orderId) async {
    confirmCallCount++;
    if (onConfirmCashPayment != null) {
      return onConfirmCashPayment!(orderId);
    }
    if (callerIsCustomer) {
      throw const PaymentFailureException(
        'Akses ditolak. Hanya Petugas Laundry aktif yang dapat mengonfirmasi pembayaran tunai.',
        isPermissionDenied: true,
      );
    }
    final existing = storedPayments[orderId];
    if (existing == null) {
      throw const PaymentFailureException(
        'Data pembayaran untuk pesanan ini belum tersedia.',
      );
    }
    if (existing.isPaid) {
      throw const PaymentFailureException(
        'Pembayaran tunai sudah dikonfirmasi sebelumnya dan tidak dapat dikonfirmasi ulang.',
      );
    }

    final confirmed = existing.copyWith(
      status: PaymentStatus.sudahDibayar,
      confirmedBy: activePetugasId,
      confirmedAt: DateTime(2026, 12, 18, 14, 15),
    );
    storedPayments[orderId] = confirmed;
    return confirmed;
  }
}

Payment _makePayment({
  String id = 'pay-1',
  String orderId = 'ord-1',
  double amount = 24000,
  PaymentStatus status = PaymentStatus.belumDibayar,
  String? confirmedBy,
  DateTime? confirmedAt,
}) {
  return Payment(
    id: id,
    orderId: orderId,
    amount: amount,
    method: PaymentMethod.tunai,
    status: status,
    confirmedBy: confirmedBy,
    confirmedAt: confirmedAt,
    createdAt: DateTime(2026, 12, 18, 9, 0),
  );
}

void main() {
  late _FakePaymentRepository repo;

  setUp(() {
    repo = _FakePaymentRepository();
  });

  group('Payment Model', () {
    test('fromJson mem-parsing numeric amount, method tunai, dan status dengan presisi 2 desimal', () {
      final parsed = Payment.fromJson(<String, dynamic>{
        'id': 'pay-10',
        'order_id': 'ord-10',
        'amount': '32500.50',
        'method': 'tunai',
        'status': 'Sudah Dibayar',
        'confirmed_by': 'petugas-10',
        'confirmed_at': '2026-12-18T14:30:00Z',
      });

      expect(parsed.id, 'pay-10');
      expect(parsed.orderId, 'ord-10');
      expect(parsed.amount, 32500.50);
      expect(parsed.amountInCents, 3250050);
      expect(parsed.method, PaymentMethod.tunai);
      expect(parsed.status, PaymentStatus.sudahDibayar);
      expect(parsed.isPaid, isTrue);
      expect(parsed.confirmedBy, 'petugas-10');
      expect(parsed.confirmedAt, isNotNull);
    });

    test('fromJson menolak metode atau status di luar ketentuan PRD', () {
      expect(
        () => Payment.fromJson(<String, dynamic>{
          'id': 'pay-1',
          'order_id': 'ord-1',
          'amount': 15000,
          'method': 'qris',
          'status': 'Belum Dibayar',
        }),
        throwsFormatException,
      );
      expect(
        () => Payment.fromJson(<String, dynamic>{
          'id': 'pay-1',
          'order_id': 'ord-1',
          'amount': 15000,
          'method': 'tunai',
          'status': 'Pending',
        }),
        throwsFormatException,
      );
    });
  });

  group('PaymentProvider', () {
    test('1. Berhasil memuat pembayaran yang sudah tersedia', () async {
      repo.storedPayments['ord-1'] = _makePayment(
        orderId: 'ord-1',
        amount: 40000,
        status: PaymentStatus.sudahDibayar,
        confirmedBy: 'petugas-1',
        confirmedAt: DateTime(2026, 12, 18, 13, 0),
      );

      final provider = PaymentProvider(repository: repo);
      addTearDown(provider.dispose);

      final ok = await provider.loadPayment('ord-1');

      expect(ok, isTrue);
      expect(provider.hasLoaded, isTrue);
      expect(provider.isLoading, isFalse);
      expect(provider.isPaid, isTrue);
      expect(provider.effectiveStatus, PaymentStatus.sudahDibayar);
      expect(provider.payment?.amount, 40000);
      expect(provider.payment?.confirmedBy, 'petugas-1');
    });

    test('2. Menampilkan status awal Belum Dibayar ketika belum ada pembayaran atau belum dikonfirmasi', () async {
      final provider = PaymentProvider(repository: repo);
      addTearDown(provider.dispose);

      // Kondisi belum ada record di repository
      final okEmpty = await provider.loadPayment('ord-no-record');
      expect(okEmpty, isTrue);
      expect(provider.payment, isNull);
      expect(provider.isPaid, isFalse);
      expect(provider.effectiveStatus, PaymentStatus.belumDibayar);

      // Kondisi record awal dari trigger create_initial_payment()
      repo.storedPayments['ord-2'] = _makePayment(
        orderId: 'ord-2',
        amount: 24000,
        status: PaymentStatus.belumDibayar,
      );
      final okUnpaid = await provider.loadPayment('ord-2');
      expect(okUnpaid, isTrue);
      expect(provider.isPaid, isFalse);
      expect(provider.effectiveStatus, PaymentStatus.belumDibayar);
      expect(provider.payment?.amount, 24000);
    });

    test('3 & 4. Berhasil mengonfirmasi pembayaran tunai dan status menjadi Sudah Dibayar setelah database mengonfirmasi', () async {
      repo.storedPayments['ord-1'] = _makePayment(
        orderId: 'ord-1',
        amount: 36000,
        status: PaymentStatus.belumDibayar,
      );

      final provider = PaymentProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadPayment('ord-1');

      final confirmed = await provider.confirmCashPayment(
        'ord-1',
        currentOrderStatus: OrderStatus.diserahkan,
      );

      expect(confirmed, isTrue);
      expect(provider.isConfirming, isFalse);
      expect(provider.isPaid, isTrue);
      expect(provider.effectiveStatus, PaymentStatus.sudahDibayar);
      expect(provider.payment?.confirmedBy, 'petugas-1');
      expect(provider.payment?.confirmedAt, isNotNull);
      expect(provider.payment?.method, PaymentMethod.tunai);
      expect(provider.successMessage, 'Pembayaran tunai berhasil dikonfirmasi.');
    });

    test('5. Nominal pembayaran berasal dari total pesanan valid di database, bukan input bebas klien', () async {
      // Simulasi total pesanan di DB sudah disesuaikan setelah penimbangan (final_total = 44000)
      repo.storedPayments['ord-1'] = _makePayment(
        orderId: 'ord-1',
        amount: 44000,
        status: PaymentStatus.belumDibayar,
      );

      final provider = PaymentProvider(repository: repo);
      addTearDown(provider.dispose);

      // confirmCashPayment hanya menerima orderId, tanpa parameter nominal dari klien
      final confirmed = await provider.confirmCashPayment(
        'ord-1',
        currentOrderStatus: OrderStatus.diterimaLaundry,
      );

      expect(confirmed, isTrue);
      expect(provider.payment?.amount, 44000);
      expect(repo.storedPayments['ord-1']?.amount, 44000);
    });

    test('6. Aksi konfirmasi tidak dapat dijalankan kembali setelah pembayaran Sudah Dibayar', () async {
      repo.storedPayments['ord-1'] = _makePayment(
        orderId: 'ord-1',
        amount: 24000,
        status: PaymentStatus.belumDibayar,
      );

      final provider = PaymentProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadPayment('ord-1');

      final first = await provider.confirmCashPayment(
        'ord-1',
        currentOrderStatus: OrderStatus.diserahkan,
      );
      expect(first, isTrue);
      expect(repo.confirmCallCount, 1);

      final second = await provider.confirmCashPayment(
        'ord-1',
        currentOrderStatus: OrderStatus.diserahkan,
      );
      expect(second, isFalse);
      expect(repo.confirmCallCount, 1);
      expect(provider.isPaid, isTrue);
      expect(provider.hasError, isTrue);
    });

    test('7. Mencegah pemanggilan konfirmasi berulang ketika proses sebelumnya masih berlangsung', () async {
      repo.storedPayments['ord-1'] = _makePayment(
        orderId: 'ord-1',
        amount: 24000,
        status: PaymentStatus.belumDibayar,
      );

      final completer = Completer<Payment>();
      repo.onConfirmCashPayment = (_) => completer.future;

      final provider = PaymentProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadPayment('ord-1');

      final firstCall = provider.confirmCashPayment(
        'ord-1',
        currentOrderStatus: OrderStatus.diserahkan,
      );
      expect(provider.isConfirming, isTrue);

      final duplicateCall = await provider.confirmCashPayment(
        'ord-1',
        currentOrderStatus: OrderStatus.diserahkan,
      );
      expect(duplicateCall, isFalse);
      expect(repo.confirmCallCount, 1);

      completer.complete(
        _makePayment(
          orderId: 'ord-1',
          amount: 24000,
          status: PaymentStatus.sudahDibayar,
          confirmedBy: 'petugas-1',
          confirmedAt: DateTime(2026, 12, 18, 15, 0),
        ),
      );

      expect(await firstCall, isTrue);
      expect(provider.isConfirming, isFalse);
      expect(provider.isPaid, isTrue);
    });

    test('8 & 10. Menangani kegagalan koneksi/database dan mempertahankan status Belum Dibayar', () async {
      repo.storedPayments['ord-1'] = _makePayment(
        orderId: 'ord-1',
        amount: 24000,
        status: PaymentStatus.belumDibayar,
      );
      repo.onConfirmCashPayment = (_) async =>
          throw const PaymentFailureException(
            'Koneksi jaringan bermasalah. Periksa internet Anda dan coba lagi.',
          );

      final provider = PaymentProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadPayment('ord-1');

      final ok = await provider.confirmCashPayment(
        'ord-1',
        currentOrderStatus: OrderStatus.diserahkan,
      );

      expect(ok, isFalse);
      expect(provider.isConfirming, isFalse);
      expect(provider.hasError, isTrue);
      expect(provider.isPaid, isFalse);
      expect(provider.effectiveStatus, PaymentStatus.belumDibayar);
      expect(provider.successMessage, isNull);
    });

    test('9. Menangani penolakan akses oleh RLS tanpa mengubah status pembayaran', () async {
      repo.storedPayments['ord-1'] = _makePayment(
        orderId: 'ord-1',
        amount: 24000,
        status: PaymentStatus.belumDibayar,
      );
      repo.onConfirmCashPayment = (_) async =>
          throw const PaymentFailureException(
            'Akses ditolak. Anda tidak memiliki izin untuk operasi pembayaran ini.',
            isPermissionDenied: true,
          );

      final provider = PaymentProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadPayment('ord-1');

      final ok = await provider.confirmCashPayment(
        'ord-1',
        currentOrderStatus: OrderStatus.diserahkan,
      );

      expect(ok, isFalse);
      expect(provider.isPermissionDenied, isTrue);
      expect(provider.isPaid, isFalse);
      expect(provider.effectiveStatus, PaymentStatus.belumDibayar);
    });

    test('11. Customer hanya menggunakan fungsi baca dan ditolak bila mencoba konfirmasi', () async {
      repo.storedPayments['ord-1'] = _makePayment(
        orderId: 'ord-1',
        amount: 24000,
        status: PaymentStatus.belumDibayar,
      );
      repo.callerIsCustomer = true;

      final provider = PaymentProvider(repository: repo);
      addTearDown(provider.dispose);

      // Customer dapat membaca status pembayaran
      final readOk = await provider.loadPayment('ord-1');
      expect(readOk, isTrue);
      expect(provider.effectiveStatus, PaymentStatus.belumDibayar);

      // Mode Customer (allowConfirmAction: false) ditolak di Provider
      final blockedAtProvider = await provider.confirmCashPayment(
        'ord-1',
        allowConfirmAction: false,
      );
      expect(blockedAtProvider, isFalse);
      expect(provider.isPermissionDenied, isTrue);
      expect(repo.confirmCallCount, 0);

      // Bahkan jika dipanggil langsung ke Repository, backend/repository menolak Customer
      final blockedAtRepo = await provider.confirmCashPayment(
        'ord-1',
        allowConfirmAction: true,
      );
      expect(blockedAtRepo, isFalse);
      expect(provider.isPermissionDenied, isTrue);
      expect(provider.isPaid, isFalse);
    });

    test('12. Menolak konfirmasi untuk pesanan Menunggu Konfirmasi, Ditolak, atau Selesai dan aman setelah dispose', () async {
      final provider = PaymentProvider(repository: repo);

      expect(
        await provider.confirmCashPayment(
          'ord-1',
          currentOrderStatus: OrderStatus.menungguKonfirmasi,
        ),
        isFalse,
      );
      expect(
        await provider.confirmCashPayment(
          'ord-1',
          currentOrderStatus: OrderStatus.ditolak,
        ),
        isFalse,
      );
      expect(
        await provider.confirmCashPayment(
          'ord-1',
          currentOrderStatus: OrderStatus.selesai,
        ),
        isFalse,
      );
      expect(repo.confirmCallCount, 0);

      final completer = Completer<Payment?>();
      repo.onFetchPayment = (_) => completer.future;
      final loadFuture = provider.loadPayment('ord-1');
      provider.dispose();
      completer.complete(null);
      expect(await loadFuture, isFalse);
    });
  });

  group('PaymentStatusSection & Screen Integration T10', () {
    testWidgets(
      'Mode Petugas menampilkan status Belum Dibayar, konfirmasi dialog, lalu mengunci tombol setelah Sudah Dibayar',
      (WidgetTester tester) async {
        repo.storedPayments['ord-1'] = _makePayment(
          orderId: 'ord-1',
          amount: 32000,
          status: PaymentStatus.belumDibayar,
        );

        final provider = PaymentProvider(repository: repo);
        addTearDown(provider.dispose);
        var syncedAfterConfirm = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PaymentStatusSection.petugas(
                  orderId: 'ord-1',
                  orderStatus: OrderStatus.diserahkan,
                  fallbackAmount: 32000,
                  provider: provider,
                  onPaymentConfirmed: () async {
                    syncedAfterConfirm = true;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pembayaran Tunai'), findsOneWidget);
        expect(find.text('Belum Dibayar'), findsOneWidget);
        expect(find.text('Tunai'), findsOneWidget);
        expect(find.text('Rp 32.000'), findsOneWidget);
        expect(find.text('Konfirmasi Pembayaran Tunai'), findsOneWidget);

        await tester.tap(find.text('Konfirmasi Pembayaran Tunai'));
        await tester.pumpAndSettle();

        expect(find.text('Konfirmasi Pembayaran Tunai?'), findsOneWidget);
        await tester.tap(find.text('Ya, Konfirmasi'));
        await tester.pumpAndSettle();

        expect(provider.isPaid, isTrue);
        expect(syncedAfterConfirm, isTrue);
        expect(find.text('Sudah Dibayar'), findsOneWidget);
        expect(find.text('Konfirmasi Pembayaran Tunai'), findsNothing);
        expect(
          find.text(
            'Pembayaran tunai sudah dikonfirmasi dan terkunci (konfirmasi satu arah).',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Mode Customer hanya menampilkan informasi pembayaran tanpa tombol konfirmasi',
      (WidgetTester tester) async {
        repo.storedPayments['ord-1'] = _makePayment(
          orderId: 'ord-1',
          amount: 24000,
          status: PaymentStatus.belumDibayar,
        );

        final provider = PaymentProvider(repository: repo);
        addTearDown(provider.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PaymentStatusSection.customer(
                  orderId: 'ord-1',
                  fallbackAmount: 24000,
                  provider: provider,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Status Pembayaran'), findsOneWidget);
        expect(find.text('Belum Dibayar'), findsOneWidget);
        expect(find.text('Rp 24.000'), findsOneWidget);
        expect(find.text('Konfirmasi Pembayaran Tunai'), findsNothing);
      },
    );

    testWidgets(
      'Integrasi penuh PetugasOrderDetailScreen: konfirmasi pembayaran tunai + bukti T14 membuka tombol Selesaikan Pesanan',
      (WidgetTester tester) async {
        final petugasRepo = _FakePetugasRepoForT10(
          initialDetail: PetugasOrderDetail(
            order: Order(
              id: 'ord-int-1',
              customerId: 'cust-1',
              status: OrderStatus.diserahkan,
              deliveryMethod: DeliveryMethod.ambilSendiri,
              estimatedTotal: 16000,
              finalTotal: 24000,
              createdAt: DateTime(2026, 12, 18, 9, 0),
            ),
            customer: const PetugasCustomerInfo(
              id: 'cust-1',
              fullName: 'Sinta Dewi',
            ),
            items: const <OrderItem>[
              OrderItem(
                id: 'item-1',
                orderId: 'ord-int-1',
                serviceId: 'svc-1',
                serviceName: 'Cuci Setrika',
                unitPrice: 8000,
                estimatedQty: 2,
                actualQty: 3,
                subtotal: 24000,
              ),
            ],
            payment: const OrderPaymentSummary(
              id: 'pay-int-1',
              orderId: 'ord-int-1',
              amount: 24000,
              method: 'tunai',
              status: 'Belum Dibayar',
            ),
            handoverProof: HandoverProofSummary(
              id: 'proof-1',
              orderId: 'ord-int-1',
              uploadedAt: DateTime(2026, 12, 18, 13, 50),
            ),
          ),
          paymentRepo: repo,
        );
        repo.storedPayments['ord-int-1'] = _makePayment(
          id: 'pay-int-1',
          orderId: 'ord-int-1',
          amount: 24000,
          status: PaymentStatus.belumDibayar,
        );

        final connectivityProvider = ConnectivityProvider(
          autoInitialize: false,
          checkConnectivity: () async => const <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          onConnectivityChanged: () =>
              const Stream<List<ConnectivityResult>>.empty(),
        );
        addTearDown(connectivityProvider.dispose);

        final authProvider = AuthProvider(
          authRepository: _StubAuthRepo(),
          profileRepository: _StubProfileRepo(
            const UserProfile(
              id: 'petugas-1',
              email: 'petugas@laundrytrack.id',
              fullName: 'Made Petugas',
              role: UserRole.petugas,
              isActive: true,
            ),
          ),
        );
        addTearDown(authProvider.dispose);

        final petugasOrderProvider = PetugasOrderProvider(
          repository: petugasRepo,
        );
        addTearDown(petugasOrderProvider.dispose);

        final paymentProvider = PaymentProvider(repository: repo);
        addTearDown(paymentProvider.dispose);

        final locationProvider = LocationProvider(
          locationRepository: _StubLocationRepo(),
        );
        addTearDown(locationProvider.dispose);

        final proofProvider = HandoverProofProvider(
          storageRepository: _StubStorageRepo(),
        );
        addTearDown(proofProvider.dispose);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ConnectivityProvider>.value(
                value: connectivityProvider,
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<PetugasOrderProvider>.value(
                value: petugasOrderProvider,
              ),
              ChangeNotifierProvider<PaymentProvider>.value(
                value: paymentProvider,
              ),
              ChangeNotifierProvider<LocationProvider>.value(
                value: locationProvider,
              ),
              ChangeNotifierProvider<HandoverProofProvider>.value(
                value: proofProvider,
              ),
            ],
            child: const MaterialApp(
              home: PetugasOrderDetailScreen(
                orderId: 'ord-int-1',
                handoverProofSection: SizedBox.shrink(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final listScrollable = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;

        // Sebelum dibayar, tombol Selesaikan Pesanan harus nonaktif
        await tester.scrollUntilVisible(
          find.text('Selesaikan Pesanan'),
          250,
          scrollable: listScrollable,
        );
        final finishBtnBefore = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Selesaikan Pesanan'),
        );
        expect(finishBtnBefore.onPressed, isNull);

        // Konfirmasi pembayaran tunai
        await tester.scrollUntilVisible(
          find.text('Konfirmasi Pembayaran Tunai'),
          250,
          scrollable: listScrollable,
        );
        await tester.tap(find.text('Konfirmasi Pembayaran Tunai'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ya, Konfirmasi'));
        await tester.pumpAndSettle();

        expect(paymentProvider.isPaid, isTrue);
        expect(
          petugasOrderProvider.selectedOrder?.isPaymentConfirmed,
          isTrue,
        );

        // Setelah pembayaran lunas & bukti T14 ada, Selesaikan Pesanan aktif
        await tester.scrollUntilVisible(
          find.text('Selesaikan Pesanan'),
          -250,
          scrollable: listScrollable,
        );
        final finishBtnAfter = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Selesaikan Pesanan'),
        );
        expect(finishBtnAfter.onPressed, isNotNull);
      },
    );

    testWidgets(
      'Integrasi CustomerOrderDetailScreen menampilkan status Sudah Dibayar dan waktu konfirmasi',
      (WidgetTester tester) async {
        repo.storedPayments['ord-cust-1'] = _makePayment(
          id: 'pay-cust-1',
          orderId: 'ord-cust-1',
          amount: 24000,
          status: PaymentStatus.sudahDibayar,
          confirmedBy: 'petugas-1',
          confirmedAt: DateTime(2026, 12, 18, 14, 15),
        );

        final connectivityProvider = ConnectivityProvider(
          autoInitialize: false,
          checkConnectivity: () async => const <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          onConnectivityChanged: () =>
              const Stream<List<ConnectivityResult>>.empty(),
        );
        addTearDown(connectivityProvider.dispose);

        final authProvider = AuthProvider(
          authRepository: _StubAuthRepo(),
          profileRepository: _StubProfileRepo(
            const UserProfile(
              id: 'cust-1',
              email: 'cust@laundrytrack.id',
              fullName: 'Sinta Dewi',
              role: UserRole.customer,
              isActive: true,
            ),
          ),
        );
        addTearDown(authProvider.dispose);

        final customerOrderProvider = CustomerOrderProvider(
          repository: _FakeCustomerOrderRepoForT10(
            detail: CustomerOrderDetail(
              order: Order(
                id: 'ord-cust-1',
                customerId: 'cust-1',
                status: OrderStatus.selesai,
                deliveryMethod: DeliveryMethod.ambilSendiri,
                estimatedTotal: 16000,
                finalTotal: 24000,
                createdAt: DateTime(2026, 12, 18, 9, 0),
              ),
              items: const <OrderItem>[
                OrderItem(
                  id: 'item-1',
                  orderId: 'ord-cust-1',
                  serviceId: 'svc-1',
                  serviceName: 'Cuci Setrika',
                  unitPrice: 8000,
                  estimatedQty: 2,
                  actualQty: 3,
                  subtotal: 24000,
                ),
              ],
              payment: OrderPaymentSummary(
                id: 'pay-cust-1',
                orderId: 'ord-cust-1',
                amount: 24000,
                method: 'tunai',
                status: 'Sudah Dibayar',
                confirmedAt: DateTime(2026, 12, 18, 14, 15),
              ),
            ),
          ),
        );
        addTearDown(customerOrderProvider.dispose);

        final paymentProvider = PaymentProvider(repository: repo);
        addTearDown(paymentProvider.dispose);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ConnectivityProvider>.value(
                value: connectivityProvider,
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<CustomerOrderProvider>.value(
                value: customerOrderProvider,
              ),
              ChangeNotifierProvider<PaymentProvider>.value(
                value: paymentProvider,
              ),
            ],
            child: const MaterialApp(
              home: CustomerOrderDetailScreen(
                orderId: 'ord-cust-1',
                handoverProofSection: SizedBox.shrink(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final listScrollable = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;

        await tester.scrollUntilVisible(
          find.text('Status Pembayaran'),
          250,
          scrollable: listScrollable,
        );

        expect(find.text('Sudah Dibayar'), findsOneWidget);
        expect(find.text('Tunai'), findsOneWidget);
        expect(find.text('Konfirmasi Pembayaran Tunai'), findsNothing);
      },
    );
  });
}

class _FakePetugasRepoForT10 implements PetugasOrderRepository {
  _FakePetugasRepoForT10({
    required this.initialDetail,
    required this.paymentRepo,
  });

  PetugasOrderDetail initialDetail;
  final _FakePaymentRepository paymentRepo;

  @override
  Future<List<PetugasOrderSummary>> fetchOrders() async => <PetugasOrderSummary>[];

  @override
  Future<PetugasOrderDetail?> fetchOrderDetail(String orderId) async {
    final latestPayment = paymentRepo.storedPayments[orderId];
    return PetugasOrderDetail(
      order: initialDetail.order,
      customer: initialDetail.customer,
      items: initialDetail.items,
      payment: latestPayment == null
          ? initialDetail.payment
          : OrderPaymentSummary(
              id: latestPayment.id,
              orderId: latestPayment.orderId,
              amount: latestPayment.amount,
              method: latestPayment.method.value,
              status: latestPayment.status.value,
              confirmedAt: latestPayment.confirmedAt,
            ),
      handoverProof: initialDetail.handoverProof,
    );
  }

  @override
  Future<PetugasOrderDetail> acceptOrder(String orderId) =>
      throw UnimplementedError();

  @override
  Future<PetugasOrderDetail> rejectOrder({
    required String orderId,
    required String reason,
  }) => throw UnimplementedError();

  @override
  Future<PetugasOrderDetail> updateStaffNotes({
    required String orderId,
    String? staffNotes,
  }) => throw UnimplementedError();

  @override
  Future<PetugasOrderDetail> updateActualQuantities({
    required String orderId,
    required Map<String, double> actualQuantitiesByItemId,
  }) => throw UnimplementedError();

  @override
  Future<PetugasOrderDetail> advanceOrderStatus({
    required String orderId,
    required OrderStatus expectedCurrentStatus,
    required OrderStatus nextStatus,
  }) => throw UnimplementedError();
}

class _FakeCustomerOrderRepoForT10 implements CustomerOrderRepository {
  _FakeCustomerOrderRepoForT10({required this.detail});

  final CustomerOrderDetail detail;

  @override
  String? get currentCustomerId => detail.order.customerId;

  @override
  Future<List<CustomerOrderSummary>> fetchCustomerOrders() async =>
      <CustomerOrderSummary>[];

  @override
  Future<CustomerOrderDetail?> fetchCustomerOrderDetail(String orderId) async =>
      orderId == detail.order.id ? detail : null;
}

class _StubAuthRepo implements AuthRepository {
  @override
  AuthSessionUser? get currentUser => null;

  @override
  Stream<AuthSessionEvent> get onAuthStateChange =>
      const Stream<AuthSessionEvent>.empty();

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<SignUpResult> signUpCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

class _StubProfileRepo implements ProfileRepository {
  _StubProfileRepo(this._profile);

  final UserProfile _profile;

  @override
  Future<UserProfile?> fetchCurrentUserProfile() async => _profile;

  @override
  bool isAccountActive(UserProfile profile) => profile.isActive;
}

class _StubLocationRepo implements LocationRepository {
  @override
  Future<LocationPermissionStatus> checkPermission() async =>
      LocationPermissionStatus.granted;

  @override
  Future<LocationFetchResult> getCurrentLocation() async =>
      throw UnimplementedError();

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

class _StubStorageRepo implements StorageRepository {
  @override
  String buildStoragePath({
    required String orderId,
    required String mimeType,
    int? timestampMs,
  }) => '$orderId/proof.jpg';

  @override
  Future<SignedUrlResult> createSignedUrl(
    String storagePath, {
    int expiresInSeconds = 300,
  }) async => throw UnimplementedError();

  @override
  Future<HandoverProof?> fetchHandoverProof(String orderId) async => null;

  @override
  Future<ImagePickResult> pickImageFromCamera() async =>
      throw UnimplementedError();

  @override
  Future<ImagePickResult> pickImageFromGallery() async =>
      throw UnimplementedError();

  @override
  Future<ImagePickResult?> retrieveLostImage() async => null;

  @override
  Future<HandoverProof> uploadHandoverProof({
    required String orderId,
    required PickedImageFile image,
    String? targetStoragePath,
    bool storageAlreadyUploaded = false,
  }) async => throw UnimplementedError();
}
