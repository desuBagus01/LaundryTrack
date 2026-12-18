import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/providers/petugas_order_provider.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/repositories/location_repository.dart';
import 'package:laundry_track/repositories/petugas_order_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/screens/petugas/petugas_order_detail_screen.dart';
import 'package:laundry_track/screens/petugas/petugas_orders_screen.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/open_maps_button.dart';
import 'package:provider/provider.dart';

class _FakePetugasOrderRepository implements PetugasOrderRepository {
  final List<PetugasOrderDetail> storedDetails = <PetugasOrderDetail>[];

  Future<List<PetugasOrderSummary>> Function()? onFetchOrders;
  Future<PetugasOrderDetail?> Function(String orderId)? onFetchOrderDetail;
  Future<PetugasOrderDetail> Function(String orderId)? onAcceptOrder;
  Future<PetugasOrderDetail> Function({
    required String orderId,
    required String reason,
  })?
  onRejectOrder;
  Future<PetugasOrderDetail> Function({
    required String orderId,
    String? staffNotes,
  })?
  onUpdateStaffNotes;
  Future<PetugasOrderDetail> Function({
    required String orderId,
    required Map<String, double> actualQuantitiesByItemId,
  })?
  onUpdateActualQuantities;
  Future<PetugasOrderDetail> Function({
    required String orderId,
    required OrderStatus expectedCurrentStatus,
    required OrderStatus nextStatus,
  })?
  onAdvanceOrderStatus;

  int fetchOrdersCount = 0;
  int acceptOrderCount = 0;
  int rejectOrderCount = 0;
  int updateStaffNotesCount = 0;
  int updateQuantitiesCount = 0;
  int advanceStatusCount = 0;

  @override
  Future<List<PetugasOrderSummary>> fetchOrders() async {
    fetchOrdersCount++;
    if (onFetchOrders != null) {
      return onFetchOrders!();
    }
    return storedDetails
        .map(
          (detail) => PetugasOrderSummary(
            order: detail.order,
            customer: detail.customer,
            itemCount: detail.items.length,
            serviceNames: detail.items.map((e) => e.serviceName).toList(),
            payment: detail.payment,
          ),
        )
        .toList();
  }

  @override
  Future<PetugasOrderDetail?> fetchOrderDetail(String orderId) async {
    if (onFetchOrderDetail != null) {
      return onFetchOrderDetail!(orderId);
    }
    for (final detail in storedDetails) {
      if (detail.order.id == orderId) {
        return detail;
      }
    }
    return null;
  }

  @override
  Future<PetugasOrderDetail> acceptOrder(String orderId) async {
    acceptOrderCount++;
    if (onAcceptOrder != null) {
      return onAcceptOrder!(orderId);
    }
    final index = storedDetails.indexWhere((d) => d.order.id == orderId);
    if (index == -1) {
      throw const PetugasOrderFailureException('Pesanan tidak ditemukan.');
    }
    final current = storedDetails[index];
    final updated = PetugasOrderDetail(
      order: current.order.copyWith(
        status: OrderStatus.dikonfirmasi,
        confirmedBy: 'petugas-1',
      ),
      customer: current.customer,
      items: current.items,
      payment: current.payment,
      handoverProof: current.handoverProof,
    );
    storedDetails[index] = updated;
    return updated;
  }

  @override
  Future<PetugasOrderDetail> rejectOrder({
    required String orderId,
    required String reason,
  }) async {
    rejectOrderCount++;
    if (onRejectOrder != null) {
      return onRejectOrder!(orderId: orderId, reason: reason);
    }
    final index = storedDetails.indexWhere((d) => d.order.id == orderId);
    if (index == -1) {
      throw const PetugasOrderFailureException('Pesanan tidak ditemukan.');
    }
    final current = storedDetails[index];
    final updated = PetugasOrderDetail(
      order: current.order.copyWith(
        status: OrderStatus.ditolak,
        rejectionReason: reason,
        confirmedBy: 'petugas-1',
      ),
      customer: current.customer,
      items: current.items,
      payment: current.payment,
      handoverProof: current.handoverProof,
    );
    storedDetails[index] = updated;
    return updated;
  }

  @override
  Future<PetugasOrderDetail> updateStaffNotes({
    required String orderId,
    String? staffNotes,
  }) async {
    updateStaffNotesCount++;
    if (onUpdateStaffNotes != null) {
      return onUpdateStaffNotes!(orderId: orderId, staffNotes: staffNotes);
    }
    final index = storedDetails.indexWhere((d) => d.order.id == orderId);
    if (index == -1) {
      throw const PetugasOrderFailureException('Pesanan tidak ditemukan.');
    }
    final current = storedDetails[index];
    final trimmed = staffNotes?.trim();
    final updated = PetugasOrderDetail(
      order: current.order.copyWith(
        staffNotes: (trimmed != null && trimmed.isNotEmpty) ? trimmed : null,
        clearStaffNotes: trimmed == null || trimmed.isEmpty,
      ),
      customer: current.customer,
      items: current.items,
      payment: current.payment,
      handoverProof: current.handoverProof,
    );
    storedDetails[index] = updated;
    return updated;
  }

  @override
  Future<PetugasOrderDetail> updateActualQuantities({
    required String orderId,
    required Map<String, double> actualQuantitiesByItemId,
  }) async {
    updateQuantitiesCount++;
    if (onUpdateActualQuantities != null) {
      return onUpdateActualQuantities!(
        orderId: orderId,
        actualQuantitiesByItemId: actualQuantitiesByItemId,
      );
    }
    final index = storedDetails.indexWhere((d) => d.order.id == orderId);
    if (index == -1) {
      throw const PetugasOrderFailureException('Pesanan tidak ditemukan.');
    }
    final current = storedDetails[index];
    final updatedItems = current.items.map((item) {
      final newQty = actualQuantitiesByItemId[item.id];
      if (newQty == null) return item;
      final subtotal = double.parse((item.unitPrice * newQty).toStringAsFixed(2));
      return item.copyWith(actualQty: newQty, subtotal: subtotal);
    }).toList();

    final finalTotal = double.parse(
      updatedItems.fold<double>(0, (sum, e) => sum + e.subtotal).toStringAsFixed(2),
    );
    final updated = PetugasOrderDetail(
      order: current.order.copyWith(finalTotal: finalTotal),
      customer: current.customer,
      items: updatedItems,
      payment: current.payment == null
          ? null
          : OrderPaymentSummary(
              id: current.payment!.id,
              orderId: current.payment!.orderId,
              amount: finalTotal,
              method: current.payment!.method,
              status: current.payment!.status,
              confirmedAt: current.payment!.confirmedAt,
            ),
      handoverProof: current.handoverProof,
    );
    storedDetails[index] = updated;
    return updated;
  }

  @override
  Future<PetugasOrderDetail> advanceOrderStatus({
    required String orderId,
    required OrderStatus expectedCurrentStatus,
    required OrderStatus nextStatus,
  }) async {
    advanceStatusCount++;
    if (onAdvanceOrderStatus != null) {
      return onAdvanceOrderStatus!(
        orderId: orderId,
        expectedCurrentStatus: expectedCurrentStatus,
        nextStatus: nextStatus,
      );
    }
    final index = storedDetails.indexWhere((d) => d.order.id == orderId);
    if (index == -1) {
      throw const PetugasOrderFailureException('Pesanan tidak ditemukan.');
    }
    final current = storedDetails[index];
    final updated = PetugasOrderDetail(
      order: current.order.copyWith(status: nextStatus),
      customer: current.customer,
      items: current.items,
      payment: current.payment,
      handoverProof: current.handoverProof,
    );
    storedDetails[index] = updated;
    return updated;
  }
}

class _FakeLocationRepository implements LocationRepository {
  LocationPoint? lastOpenedLocation;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermissionStatus> checkPermission() async =>
      LocationPermissionStatus.granted;

  @override
  Future<LocationPermissionStatus> requestPermission() async =>
      LocationPermissionStatus.granted;

  @override
  Future<LocationFetchResult> getCurrentLocation() async =>
      const LocationFetchResult(
        status: LocationFetchOutcomeStatus.success,
        isServiceEnabled: true,
        permissionStatus: LocationPermissionStatus.granted,
        coordinates: LocationCoordinates(latitude: -8.112, longitude: 115.088),
      );

  @override
  Future<void> openExternalMaps(LocationPoint location) async {
    lastOpenedLocation = location;
  }

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<bool> openAppSettings() async => true;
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

PetugasOrderDetail _makeOrderDetail({
  required String id,
  OrderStatus status = OrderStatus.menungguKonfirmasi,
  DeliveryMethod deliveryMethod = DeliveryMethod.ambilSendiri,
  String customerName = 'Sinta Dewi',
  String? customerPhone = '081234567890',
  String? address = 'Jl. Ahmad Yani No. 12',
  double? latitude = -8.112233,
  double? longitude = 115.088123,
  String? customerNotes = 'Tolong pisahkan baju putih',
  String? staffNotes,
  String? rejectionReason,
  double estimatedTotal = 16000,
  double? finalTotal,
  double? actualQty,
  bool isPaid = false,
  bool hasHandoverProof = false,
}) {
  final order = Order(
    id: id,
    customerId: 'cust-1',
    status: status,
    deliveryMethod: deliveryMethod,
    address: address,
    latitude: latitude,
    longitude: longitude,
    customerNotes: customerNotes,
    staffNotes: staffNotes,
    rejectionReason: rejectionReason,
    estimatedTotal: estimatedTotal,
    finalTotal: finalTotal,
    createdAt: DateTime(2026, 12, 18, 9, 30),
  );
  final item = OrderItem(
    id: 'item-$id',
    orderId: id,
    serviceId: 'svc-1',
    serviceName: 'Cuci Setrika',
    unitPrice: 8000,
    estimatedQty: 2,
    actualQty: actualQty,
    subtotal: actualQty != null ? actualQty * 8000 : 16000,
  );
  final payment = OrderPaymentSummary(
    id: 'pay-$id',
    orderId: id,
    amount: finalTotal ?? estimatedTotal,
    method: 'tunai',
    status: isPaid ? 'Sudah Dibayar' : 'Belum Dibayar',
    confirmedAt: isPaid ? DateTime(2026, 12, 18, 12, 0) : null,
  );
  final proof = hasHandoverProof
      ? HandoverProofSummary(
          id: 'proof-$id',
          orderId: id,
          uploadedAt: DateTime(2026, 12, 18, 11, 55),
        )
      : null;

  return PetugasOrderDetail(
    order: order,
    customer: PetugasCustomerInfo(
      id: 'cust-1',
      fullName: customerName,
      phone: customerPhone,
    ),
    items: <OrderItem>[item],
    payment: payment,
    handoverProof: proof,
  );
}

void main() {
  late _FakePetugasOrderRepository repo;

  setUp(() {
    repo = _FakePetugasOrderRepository();
  });

  group('PetugasOrderProvider', () {
    test('1. Berhasil memuat daftar antrean pesanan', () async {
      repo.storedDetails.addAll(<PetugasOrderDetail>[
        _makeOrderDetail(id: 'ord-1', status: OrderStatus.menungguKonfirmasi),
        _makeOrderDetail(id: 'ord-2', status: OrderStatus.sedangDiproses),
      ]);

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadOrders();

      expect(success, isTrue);
      expect(provider.hasLoadedOrders, isTrue);
      expect(provider.isLoadingOrders, isFalse);
      expect(provider.ordersErrorMessage, isNull);
      expect(provider.orders.length, 2);
      expect(provider.pendingConfirmationCount, 1);
      expect(provider.activeProcessingCount, 1);
    });

    test('2. Menangani antrean pesanan kosong dengan benar', () async {
      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadOrders();

      expect(success, isTrue);
      expect(provider.hasLoadedOrders, isTrue);
      expect(provider.orders, isEmpty);
      expect(provider.filteredOrders, isEmpty);
      expect(provider.ordersErrorMessage, isNull);
    });

    test('3. Menangani kegagalan mengambil data antrean', () async {
      repo.onFetchOrders = () async => throw const PetugasOrderFailureException(
        'Tidak dapat memuat antrean pesanan.',
      );

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadOrders();

      expect(success, isFalse);
      expect(provider.isLoadingOrders, isFalse);
      expect(provider.hasOrdersError, isTrue);
      expect(
        provider.ordersErrorMessage,
        'Tidak dapat memuat antrean pesanan.',
      );
    });

    test('4. Berhasil mengambil detail pesanan dan menangani tidak ditemukan', () async {
      repo.storedDetails.add(_makeOrderDetail(id: 'ord-1'));

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);

      final found = await provider.loadOrderDetail('ord-1');
      expect(found, isTrue);
      expect(provider.selectedOrder?.order.id, 'ord-1');
      expect(provider.detailNotFound, isFalse);
      expect(provider.isLoadingDetail, isFalse);

      final missing = await provider.loadOrderDetail('ord-tidak-ada');
      expect(missing, isFalse);
      expect(provider.selectedOrder, isNull);
      expect(provider.detailNotFound, isTrue);
    });

    test('5. Berhasil menerima pesanan (Menunggu Konfirmasi -> Dikonfirmasi)', () async {
      repo.storedDetails.add(
        _makeOrderDetail(id: 'ord-1', status: OrderStatus.menungguKonfirmasi),
      );

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();
      await provider.loadOrderDetail('ord-1');

      final accepted = await provider.acceptOrder('ord-1');

      expect(accepted, isTrue);
      expect(provider.isOperating, isFalse);
      expect(provider.selectedOrder?.order.status, OrderStatus.dikonfirmasi);
      expect(provider.orders.single.order.status, OrderStatus.dikonfirmasi);
      expect(provider.actionSuccessMessage, 'Pesanan berhasil dikonfirmasi.');
      expect(repo.acceptOrderCount, 1);
    });

    test('6. Menolak alasan penolakan kosong atau hanya spasi', () async {
      repo.storedDetails.add(
        _makeOrderDetail(id: 'ord-1', status: OrderStatus.menungguKonfirmasi),
      );

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrderDetail('ord-1');

      final emptyResult = await provider.rejectOrder('ord-1', '   ');

      expect(emptyResult, isFalse);
      expect(provider.actionErrorMessage, 'Alasan penolakan wajib diisi.');
      expect(repo.rejectOrderCount, 0);
      expect(
        provider.selectedOrder?.order.status,
        OrderStatus.menungguKonfirmasi,
      );
    });

    test('7. Berhasil menolak pesanan dengan alasan valid', () async {
      repo.storedDetails.add(
        _makeOrderDetail(id: 'ord-1', status: OrderStatus.menungguKonfirmasi),
      );

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();
      await provider.loadOrderDetail('ord-1');

      final rejected = await provider.rejectOrder(
        'ord-1',
        '  Kapasitas mesin cuci penuh hari ini  ',
      );

      expect(rejected, isTrue);
      expect(provider.selectedOrder?.order.status, OrderStatus.ditolak);
      expect(
        provider.selectedOrder?.order.rejectionReason,
        'Kapasitas mesin cuci penuh hari ini',
      );
      expect(provider.orders.single.order.status, OrderStatus.ditolak);
    });

    test('8. Berhasil memperbarui staff_notes tanpa menimpa customer_notes', () async {
      repo.storedDetails.add(
        _makeOrderDetail(
          id: 'ord-1',
          status: OrderStatus.diterimaLaundry,
          customerNotes: 'Jangan pakai pewangi menyengat',
        ),
      );

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrderDetail('ord-1');

      final updated = await provider.updateStaffNotes(
        'ord-1',
        'Pakai deterjen sensitif',
      );

      expect(updated, isTrue);
      expect(
        provider.selectedOrder?.order.staffNotes,
        'Pakai deterjen sensitif',
      );
      expect(
        provider.selectedOrder?.order.customerNotes,
        'Jangan pakai pewangi menyengat',
      );
    });

    test('9. Memvalidasi jumlah aktual penimbangan (negatif, nol, kosong, sudah lunas)', () async {
      repo.storedDetails.add(
        _makeOrderDetail(id: 'ord-1', status: OrderStatus.diterimaLaundry),
      );

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrderDetail('ord-1');

      final negative = await provider.updateActualQuantities(
        'ord-1',
        <String, double>{'item-ord-1': -1.5},
      );
      expect(negative, isFalse);
      expect(
        provider.actionErrorMessage,
        'Jumlah aktual tidak boleh bernilai negatif.',
      );

      final zero = await provider.updateActualQuantities(
        'ord-1',
        <String, double>{'item-ord-1': 0},
      );
      expect(zero, isFalse);
      expect(
        provider.actionErrorMessage,
        'Jumlah aktual hasil penimbangan harus lebih besar dari 0.',
      );

      final empty = await provider.updateActualQuantities(
        'ord-1',
        <String, double>{},
      );
      expect(empty, isFalse);
      expect(repo.updateQuantitiesCount, 0);

      // Pesanan yang sudah dibayar tidak boleh diubah penimbangannya
      repo.storedDetails[0] = _makeOrderDetail(
        id: 'ord-1',
        status: OrderStatus.diterimaLaundry,
        isPaid: true,
      );
      await provider.loadOrderDetail('ord-1');
      final afterPaid = await provider.updateActualQuantities(
        'ord-1',
        <String, double>{'item-ord-1': 3.5},
      );
      expect(afterPaid, isFalse);
      expect(repo.updateQuantitiesCount, 0);
    });

    test('10. Berhasil menyimpan hasil penimbangan dan memperbarui subtotal & final_total', () async {
      repo.storedDetails.add(
        _makeOrderDetail(
          id: 'ord-1',
          status: OrderStatus.diterimaLaundry,
          estimatedTotal: 16000,
        ),
      );

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();
      await provider.loadOrderDetail('ord-1');

      final saved = await provider.updateActualQuantities(
        'ord-1',
        <String, double>{'item-ord-1': 3.5},
      );

      expect(saved, isTrue);
      expect(provider.selectedOrder?.items.single.actualQty, 3.5);
      expect(provider.selectedOrder?.items.single.subtotal, 28000);
      expect(provider.selectedOrder?.order.finalTotal, 28000);
      expect(provider.orders.single.order.finalTotal, 28000);
      expect(provider.selectedOrder?.order.estimatedTotal, 16000);
    });

    test('11. Menangani kegagalan update dari Repository dan mengembalikan loading state', () async {
      repo.storedDetails.add(
        _makeOrderDetail(id: 'ord-1', status: OrderStatus.menungguKonfirmasi),
      );
      repo.onAcceptOrder = (_) async => throw const PetugasOrderFailureException(
        'Pesanan tidak dapat diproses karena statusnya sudah berubah.',
      );

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrderDetail('ord-1');

      final accepted = await provider.acceptOrder('ord-1');

      expect(accepted, isFalse);
      expect(provider.isOperating, isFalse);
      expect(provider.actionSuccessMessage, isNull);
      expect(
        provider.actionErrorMessage,
        'Pesanan tidak dapat diproses karena statusnya sudah berubah.',
      );
    });

    test('12. Memperbarui state setelah operasi status berhasil', () async {
      repo.storedDetails.add(
        _makeOrderDetail(
          id: 'ord-1',
          status: OrderStatus.dikonfirmasi,
          deliveryMethod: DeliveryMethod.ambilSendiri,
        ),
      );

      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrders();
      await provider.loadOrderDetail('ord-1');

      final moved = await provider.advanceOrderStatus('ord-1');

      expect(moved, isTrue);
      expect(
        provider.selectedOrder?.order.status,
        OrderStatus.menungguDiantarKeLaundry,
      );
      expect(
        provider.orders.single.order.status,
        OrderStatus.menungguDiantarKeLaundry,
      );
    });

    test('13. Mencegah operasi ganda selama request berlangsung dan aman setelah dispose', () async {
      repo.storedDetails.add(
        _makeOrderDetail(id: 'ord-1', status: OrderStatus.menungguKonfirmasi),
      );

      final completer = Completer<PetugasOrderDetail>();
      repo.onAcceptOrder = (_) => completer.future;

      final provider = PetugasOrderProvider(repository: repo);
      await provider.loadOrderDetail('ord-1');

      final firstCall = provider.acceptOrder('ord-1');
      final secondCall = await provider.acceptOrder('ord-1');

      expect(secondCall, isFalse);
      expect(repo.acceptOrderCount, 1);
      expect(provider.isOperating, isTrue);

      var notificationsAfterDispose = 0;
      provider.addListener(() {
        notificationsAfterDispose++;
      });
      provider.dispose();

      completer.complete(
        _makeOrderDetail(id: 'ord-1', status: OrderStatus.dikonfirmasi),
      );
      expect(await firstCall, isFalse);
      expect(notificationsAfterDispose, 0);
    });

    test('14. Menegakkan state machine transisi status (ambil_sendiri, diantar_petugas, larangan lompat & syarat Selesai)', () async {
      // ambil_sendiri: Siap Diambil / Siap Diantar -> langsung Diserahkan (tanpa Dalam Pengantaran)
      expect(
        OrderStatusStateMachine.nextStatusFor(
          OrderStatus.siapDiambilAtauDiantar,
          DeliveryMethod.ambilSendiri,
        ),
        OrderStatus.diserahkan,
      );
      expect(
        OrderStatusStateMachine.canTransition(
          from: OrderStatus.siapDiambilAtauDiantar,
          to: OrderStatus.dalamPengantaran,
          deliveryMethod: DeliveryMethod.ambilSendiri,
        ),
        isFalse,
      );

      // diantar_petugas: wajib melalui Dalam Pengantaran sebelum Diserahkan
      expect(
        OrderStatusStateMachine.nextStatusFor(
          OrderStatus.siapDiambilAtauDiantar,
          DeliveryMethod.diantarPetugas,
        ),
        OrderStatus.dalamPengantaran,
      );
      expect(
        OrderStatusStateMachine.canTransition(
          from: OrderStatus.siapDiambilAtauDiantar,
          to: OrderStatus.diserahkan,
          deliveryMethod: DeliveryMethod.diantarPetugas,
        ),
        isFalse,
      );

      // Tolak lompatan status di Provider
      repo.storedDetails.add(
        _makeOrderDetail(
          id: 'ord-jump',
          status: OrderStatus.dikonfirmasi,
          deliveryMethod: DeliveryMethod.ambilSendiri,
        ),
      );
      final provider = PetugasOrderProvider(repository: repo);
      addTearDown(provider.dispose);
      await provider.loadOrderDetail('ord-jump');

      final jumpAttempt = await provider.advanceOrderStatus(
        'ord-jump',
        explicitNextStatus: OrderStatus.sedangDiproses,
      );
      expect(jumpAttempt, isFalse);
      expect(repo.advanceStatusCount, 0);

      // Tolak status Selesai bila bukti penyerahan T14 atau pembayaran T10 belum siap
      repo.storedDetails.add(
        _makeOrderDetail(
          id: 'ord-finish',
          status: OrderStatus.diserahkan,
          isPaid: false,
          hasHandoverProof: false,
        ),
      );
      await provider.loadOrderDetail('ord-finish');
      final finishWithoutProof = await provider.advanceOrderStatus('ord-finish');
      expect(finishWithoutProof, isFalse);
      expect(repo.advanceStatusCount, 0);

      // Tolak penolakan setelah pesanan sudah dikonfirmasi
      await provider.loadOrderDetail('ord-jump');
      final rejectAfterConfirm = await provider.rejectOrder(
        'ord-jump',
        'Terlambat ditolak',
      );
      expect(rejectAfterConfirm, isFalse);
      expect(repo.rejectOrderCount, 0);
    });
  });

  group('Petugas Screens & Route Guard T09', () {
    Widget wrapWithProviders({
      required Widget child,
      required PetugasOrderProvider petugasOrderProvider,
      LocationProvider? locationProvider,
      UserProfile? currentProfile,
    }) {
      final connectivityProvider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        onConnectivityChanged: () =>
            const Stream<List<ConnectivityResult>>.empty(),
      );
      final authProvider = AuthProvider(
        authRepository: _StubAuthRepository(
          user: currentProfile != null
              ? AuthSessionUser(
                  id: currentProfile.id,
                  email: currentProfile.email,
                )
              : null,
        ),
        profileRepository: _StubProfileRepository(profile: currentProfile),
      );
      final effectiveLocationProvider =
          locationProvider ??
          LocationProvider(locationRepository: _FakeLocationRepository());

      return MultiProvider(
        providers: [
          ChangeNotifierProvider<ConnectivityProvider>.value(
            value: connectivityProvider,
          ),
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<PetugasOrderProvider>.value(
            value: petugasOrderProvider,
          ),
          ChangeNotifierProvider<LocationProvider>.value(
            value: effectiveLocationProvider,
          ),
        ],
        child: MaterialApp(home: child),
      );
    }

    testWidgets(
      'PetugasOrdersScreen menampilkan antrean, filter status, dan EmptyStateWidget saat kosong',
      (WidgetTester tester) async {
        final emptyProvider = PetugasOrderProvider(repository: repo);
        addTearDown(emptyProvider.dispose);

        await tester.pumpWidget(
          wrapWithProviders(
            petugasOrderProvider: emptyProvider,
            child: const PetugasOrdersScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(EmptyStateWidget), findsOneWidget);
        expect(find.text('Belum Ada Antrean Pesanan'), findsOneWidget);

        repo.storedDetails.addAll(<PetugasOrderDetail>[
          _makeOrderDetail(
            id: 'ord-11112222',
            customerName: 'Budi Santoso',
            status: OrderStatus.menungguKonfirmasi,
          ),
          _makeOrderDetail(
            id: 'ord-33334444',
            customerName: 'Ani Wijaya',
            status: OrderStatus.sedangDiproses,
          ),
        ]);

        final filledProvider = PetugasOrderProvider(repository: repo);
        addTearDown(filledProvider.dispose);

        await tester.pumpWidget(
          wrapWithProviders(
            petugasOrderProvider: filledProvider,
            child: PetugasOrdersScreen(key: UniqueKey()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LaundryTrackLogo), findsOneWidget);
        expect(find.text('Operasional Pesanan Laundry'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);
        final ordersScrollable = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('Ani Wijaya'),
          200,
          scrollable: ordersScrollable,
        );
        expect(find.text('Ani Wijaya'), findsOneWidget);
      },
    );

    testWidgets(
      'PetugasOrderDetailScreen menampilkan Terima/Tolak pada Menunggu Konfirmasi, Maps T12, slot T10/T14, dan penimbangan setelah dikonfirmasi',
      (WidgetTester tester) async {
        repo.storedDetails.add(
          _makeOrderDetail(
            id: 'ord-detail-1',
            status: OrderStatus.menungguKonfirmasi,
            deliveryMethod: DeliveryMethod.diantarPetugas,
            latitude: -8.112233,
            longitude: 115.088123,
            address: 'Jl. Singaraja No. 9',
          ),
        );

        final provider = PetugasOrderProvider(repository: repo);
        addTearDown(provider.dispose);
        final locationRepo = _FakeLocationRepository();
        final locationProvider = LocationProvider(
          locationRepository: locationRepo,
        );
        addTearDown(locationProvider.dispose);

        await tester.pumpWidget(
          wrapWithProviders(
            petugasOrderProvider: provider,
            locationProvider: locationProvider,
            child: const PetugasOrderDetailScreen(orderId: 'ord-detail-1'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(OpenMapsButton), findsOneWidget);

        final detailScrollable = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;

        await tester.scrollUntilVisible(
          find.text('Terima Pesanan'),
          200,
          scrollable: detailScrollable,
        );
        expect(find.text('Terima Pesanan'), findsOneWidget);
        expect(find.text('Tolak Pesanan'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Pembayaran Tunai'),
          250,
          scrollable: detailScrollable,
        );
        expect(find.text('Pembayaran Tunai'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Bukti Penyerahan'),
          250,
          scrollable: detailScrollable,
        );
        expect(find.text('Bukti Penyerahan'), findsOneWidget);

        // Kembali ke bagian tindakan Petugas dan terima pesanan melalui dialog konfirmasi
        await tester.scrollUntilVisible(
          find.text('Terima Pesanan'),
          -250,
          scrollable: detailScrollable,
        );
        await tester.ensureVisible(find.text('Terima Pesanan'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Terima Pesanan'));
        await tester.pumpAndSettle();
        expect(find.text('Terima Pesanan?'), findsOneWidget);
        await tester.tap(find.text('Ya, Terima'));
        await tester.pumpAndSettle();

        expect(provider.selectedOrder?.order.status, OrderStatus.dikonfirmasi);
        expect(find.text('Tolak Pesanan'), findsNothing);

        await tester.scrollUntilVisible(
          find.text('Simpan Hasil Penimbangan'),
          250,
          scrollable: detailScrollable,
        );
        expect(find.text('Simpan Hasil Penimbangan'), findsOneWidget);
      },
    );

    testWidgets(
      'PetugasOrderDetailScreen menampilkan pesan Lokasi Customer belum tersedia jika koordinat kosong',
      (WidgetTester tester) async {
        repo.storedDetails.add(
          _makeOrderDetail(
            id: 'ord-nocoord',
            status: OrderStatus.dikonfirmasi,
            deliveryMethod: DeliveryMethod.ambilSendiri,
            address: null,
            latitude: null,
            longitude: null,
          ),
        );

        final provider = PetugasOrderProvider(repository: repo);
        addTearDown(provider.dispose);

        await tester.pumpWidget(
          wrapWithProviders(
            petugasOrderProvider: provider,
            child: const PetugasOrderDetailScreen(orderId: 'ord-nocoord'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Lokasi Customer belum tersedia.'), findsOneWidget);
        expect(find.byType(OpenMapsButton), findsNothing);
      },
    );

    testWidgets(
      'AppRouter mengizinkan Petugas mengakses /petugas/orders dan /petugas/orders/:id serta menolak Customer & Admin',
      (WidgetTester tester) async {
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

        final customerAuth = AuthProvider(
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
            requestedRoute: AppRoutes.petugasOrders,
            auth: customerAuth,
          ),
          AppRoutes.customerHome,
        );
        expect(
          AppRouter.resolveGuardedRoute(
            requestedRoute: AppRoutes.petugasOrderDetail('ord-1'),
            auth: customerAuth,
          ),
          AppRoutes.customerHome,
        );

        final petugasAuth = AuthProvider(
          authRepository: _StubAuthRepository(
            user: const AuthSessionUser(
              id: 'pet-1',
              email: 'petugas@laundrytrack.id',
            ),
          ),
          profileRepository: _StubProfileRepository(
            profile: const UserProfile(
              id: 'pet-1',
              email: 'petugas@laundrytrack.id',
              fullName: 'Made Petugas',
              role: UserRole.petugas,
              isActive: true,
            ),
          ),
        );
        await petugasAuth.initialize();
        addTearDown(petugasAuth.dispose);

        expect(
          AppRouter.resolveGuardedRoute(
            requestedRoute: AppRoutes.petugasOrders,
            auth: petugasAuth,
          ),
          AppRoutes.petugasOrders,
        );
        expect(
          AppRouter.resolveGuardedRoute(
            requestedRoute: AppRoutes.petugasOrderDetail('ord-1'),
            auth: petugasAuth,
          ),
          AppRoutes.petugasOrderDetail('ord-1'),
        );

        repo.storedDetails.add(_makeOrderDetail(id: 'ord-1'));
        final petugasOrderProvider = PetugasOrderProvider(repository: repo);
        addTearDown(petugasOrderProvider.dispose);

        final router = AppRouter(authProvider: petugasAuth);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ConnectivityProvider>.value(
                value: connectivityProvider,
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: petugasAuth),
              ChangeNotifierProvider<PetugasOrderProvider>.value(
                value: petugasOrderProvider,
              ),
              ChangeNotifierProvider<LocationProvider>(
                create: (_) => LocationProvider(
                  locationRepository: _FakeLocationRepository(),
                ),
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
                      ).pushNamed(AppRoutes.petugasOrders),
                      child: const Text('Buka Antrean Petugas'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Antrean Petugas'));
        await tester.pumpAndSettle();

        expect(find.byType(PetugasOrdersScreen), findsOneWidget);
      },
    );
  });
}
