import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:laundry_track/models/handover_proof.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/customer_order_provider.dart';
import 'package:laundry_track/providers/handover_proof_provider.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/providers/petugas_order_provider.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/repositories/location_repository.dart';
import 'package:laundry_track/repositories/petugas_order_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/repositories/storage_repository.dart';
import 'package:laundry_track/screens/customer/customer_order_detail_screen.dart';
import 'package:laundry_track/screens/petugas/petugas_order_detail_screen.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/handover_proof_upload_section.dart';
import 'package:laundry_track/widgets/handover_proof_viewer.dart';
import 'package:provider/provider.dart';

/// 1x1 PNG valid untuk preview `Image.memory` tanpa error codec pada test.
final Uint8List _validPngBytes = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

final Uint8List _validJpegBytes = Uint8List.fromList(<int>[
  0xFF,
  0xD8,
  0xFF,
  0xE0,
  0x00,
  0x10,
  0x4A,
  0x46,
]);

class _FakeStorageRepository implements StorageRepository {
  Future<ImagePickResult> Function()? onPickCamera;
  Future<ImagePickResult> Function()? onPickGallery;
  Future<ImagePickResult?> Function()? onRetrieveLost;
  Future<HandoverProof?> Function(String orderId)? onFetchProof;
  Future<HandoverProof> Function({
    required String orderId,
    required PickedImageFile image,
    String? targetStoragePath,
    bool storageAlreadyUploaded,
  })?
  onUploadProof;
  Future<SignedUrlResult> Function(String storagePath, int expiresInSeconds)?
  onCreateSignedUrl;

  final Map<String, HandoverProof> metadataByOrderId = <String, HandoverProof>{};
  final Set<String> storageObjects = <String>{};
  final Map<String, String> orderOwners = <String, String>{};
  String activeUserId = 'petugas-1';
  String activeRole = 'petugas';

  int uploadCalls = 0;
  int createSignedUrlCalls = 0;
  final List<String> uploadedPaths = <String>[];

  @override
  Future<ImagePickResult> pickImageFromCamera() async {
    if (onPickCamera != null) return onPickCamera!();
    return ImagePickResult(
      status: ImagePickStatus.picked,
      image: PickedImageFile(
        fileName: 'camera_proof.png',
        mimeType: 'image/png',
        bytes: _validPngBytes,
        source: ImageSource.camera,
      ),
    );
  }

  @override
  Future<ImagePickResult> pickImageFromGallery() async {
    if (onPickGallery != null) return onPickGallery!();
    return ImagePickResult(
      status: ImagePickStatus.picked,
      image: PickedImageFile(
        fileName: 'gallery_proof.png',
        mimeType: 'image/png',
        bytes: _validPngBytes,
        source: ImageSource.gallery,
      ),
    );
  }

  @override
  Future<ImagePickResult?> retrieveLostImage() async {
    if (onRetrieveLost != null) return onRetrieveLost!();
    return null;
  }

  @override
  String buildStoragePath({
    required String orderId,
    required String mimeType,
    int? timestampMs,
  }) {
    final ext = StorageValidation.extensionForMimeType(mimeType) ?? 'jpg';
    return '$orderId/${timestampMs ?? 1734500000000}_proof.$ext';
  }

  @override
  Future<HandoverProof?> fetchHandoverProof(String orderId) async {
    if (onFetchProof != null) return onFetchProof!(orderId);

    if (activeRole == 'customer') {
      final ownerId = orderOwners[orderId];
      if (ownerId != null && ownerId != activeUserId) {
        throw const StorageFailureException(
          'Anda tidak memiliki izin untuk mengakses bukti penyerahan ini.',
          isPermissionDenied: true,
        );
      }
    }
    return metadataByOrderId[orderId];
  }

  @override
  Future<HandoverProof> uploadHandoverProof({
    required String orderId,
    required PickedImageFile image,
    String? targetStoragePath,
    bool storageAlreadyUploaded = false,
  }) async {
    uploadCalls++;
    if (onUploadProof != null) {
      return onUploadProof!(
        orderId: orderId,
        image: image,
        targetStoragePath: targetStoragePath,
        storageAlreadyUploaded: storageAlreadyUploaded,
      );
    }

    if (activeRole != 'petugas') {
      throw const StorageFailureException(
        'Anda tidak memiliki izin untuk mengunggah bukti penyerahan.',
        isPermissionDenied: true,
      );
    }

    final mimeType = StorageValidation.validateImageOrThrow(image);
    final path =
        targetStoragePath ??
        buildStoragePath(orderId: orderId, mimeType: mimeType);

    storageObjects.add(path);
    uploadedPaths.add(path);

    final proof = HandoverProof(
      id: 'proof-$orderId',
      orderId: orderId,
      uploadedBy: activeUserId,
      storagePath: path,
      uploadedAt: DateTime.utc(2026, 12, 18, 12, 0),
    );
    metadataByOrderId[orderId] = proof;
    return proof;
  }

  @override
  Future<SignedUrlResult> createSignedUrl(
    String storagePath, {
    int expiresInSeconds = StorageValidation.defaultSignedUrlExpirySeconds,
  }) async {
    createSignedUrlCalls++;
    if (onCreateSignedUrl != null) {
      return onCreateSignedUrl!(storagePath, expiresInSeconds);
    }

    if (activeRole == 'customer') {
      final orderId = storagePath.split('/').first;
      final ownerId = orderOwners[orderId];
      if (ownerId != null && ownerId != activeUserId) {
        throw const StorageFailureException(
          'Anda tidak memiliki izin untuk mengakses atau mengunggah bukti penyerahan ini.',
          isPermissionDenied: true,
        );
      }
    }

    return SignedUrlResult(
      url: 'https://storage.example.supabase.co/sign/$storagePath?token=t$createSignedUrlCalls',
      expiresAt: DateTime.now().add(Duration(seconds: expiresInSeconds)),
    );
  }
}

class _FakePetugasOrderRepository implements PetugasOrderRepository {
  _FakePetugasOrderRepository(this.detail, {required this.storageRepository});

  PetugasOrderDetail detail;
  final _FakeStorageRepository storageRepository;

  @override
  Future<PetugasOrderDetail?> fetchOrderDetail(String orderId) async {
    if (detail.order.id != orderId) return null;
    final storedProof = storageRepository.metadataByOrderId[orderId];
    return PetugasOrderDetail(
      order: detail.order,
      customer: detail.customer,
      items: detail.items,
      payment: detail.payment,
      handoverProof: storedProof == null
          ? null
          : HandoverProofSummary(
              id: storedProof.id,
              orderId: storedProof.orderId,
              uploadedAt: storedProof.uploadedAt,
            ),
    );
  }

  @override
  Future<PetugasOrderDetail> advanceOrderStatus({
    required String orderId,
    required OrderStatus expectedCurrentStatus,
    required OrderStatus nextStatus,
  }) async {
    final refreshed = (await fetchOrderDetail(orderId))!;
    if (nextStatus == OrderStatus.selesai) {
      if (!refreshed.hasHandoverProof) {
        throw const PetugasOrderFailureException(
          'Order cannot be marked Selesai without a handover proof photo',
        );
      }
      if (!refreshed.isPaymentConfirmed) {
        throw const PetugasOrderFailureException(
          'Order cannot be marked Selesai before cash payment is confirmed',
        );
      }
    }
    detail = PetugasOrderDetail(
      order: refreshed.order.copyWith(status: nextStatus),
      customer: refreshed.customer,
      items: refreshed.items,
      payment: refreshed.payment,
      handoverProof: refreshed.handoverProof,
    );
    return detail;
  }

  @override
  Future<List<PetugasOrderSummary>> fetchOrders() async => const [];

  @override
  Future<PetugasOrderDetail> acceptOrder(String orderId) =>
      throw UnimplementedError();

  @override
  Future<PetugasOrderDetail> rejectOrder({
    required String orderId,
    required String reason,
  }) => throw UnimplementedError();

  @override
  Future<PetugasOrderDetail> updateActualQuantities({
    required String orderId,
    required Map<String, double> actualQuantitiesByItemId,
  }) => throw UnimplementedError();

  @override
  Future<PetugasOrderDetail> updateStaffNotes({
    required String orderId,
    String? staffNotes,
  }) => throw UnimplementedError();
}

class _FakeCustomerOrderRepository implements CustomerOrderRepository {
  _FakeCustomerOrderRepository(
    this.detail, {
    required this.activeCustomerId,
    required this.storageRepository,
  });

  final CustomerOrderDetail detail;
  final String activeCustomerId;
  final _FakeStorageRepository storageRepository;

  @override
  String? get currentCustomerId => activeCustomerId;

  @override
  Future<CustomerOrderDetail?> fetchCustomerOrderDetail(String orderId) async {
    if (detail.order.id != orderId) return null;
    if (detail.order.customerId != activeCustomerId) {
      return null;
    }
    final storedProof = storageRepository.metadataByOrderId[orderId];
    return CustomerOrderDetail(
      order: detail.order,
      items: detail.items,
      payment: detail.payment,
      handoverProof: storedProof == null
          ? detail.handoverProof
          : HandoverProofSummary(
              id: storedProof.id,
              orderId: storedProof.orderId,
              uploadedAt: storedProof.uploadedAt,
            ),
    );
  }

  @override
  Future<List<CustomerOrderSummary>> fetchCustomerOrders() async => const [];
}

class _FakeLocationRepository implements LocationRepository {
  @override
  Future<LocationPermissionStatus> checkPermission() async =>
      LocationPermissionStatus.granted;

  @override
  Future<LocationFetchResult> getCurrentLocation() => throw UnimplementedError();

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

class _StubAuthRepository implements AuthRepository {
  _StubAuthRepository(this.userId);
  final String userId;

  @override
  AuthSessionUser? get currentUser =>
      AuthSessionUser(id: userId, email: '$userId@laundrytrack.id');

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

class _StubProfileRepository implements ProfileRepository {
  _StubProfileRepository(this.profile);
  final UserProfile profile;

  @override
  Future<UserProfile?> fetchCurrentUserProfile() async => profile;

  @override
  bool isAccountActive(UserProfile profile) => profile.isActive;
}

void main() {
  const orderId = '11111111-1111-1111-1111-111111111111';

  group('Model HandoverProof & StorageValidation', () {
    test('HandoverProof.fromJson memvalidasi storage_path format <order_id>/<filename>', () {
      final proof = HandoverProof.fromJson(<String, dynamic>{
        'id': 'proof-1',
        'order_id': orderId,
        'uploaded_by': 'petugas-1',
        'storage_path': '$orderId/1734500000000_proof.jpg',
        'uploaded_at': '2026-12-18T12:00:00Z',
      });

      expect(proof.fileName, '1734500000000_proof.jpg');
      expect(proof.hasValidStoragePath, isTrue);
      expect(proof.toJson()['storage_path'], '$orderId/1734500000000_proof.jpg');

      expect(
        () => HandoverProof.fromJson(<String, dynamic>{
          'id': 'proof-2',
          'order_id': orderId,
          'uploaded_by': 'petugas-1',
          'storage_path': 'other-order/123.jpg',
        }),
        throwsFormatException,
      );
    });

    test('StorageValidation menolak file kosong, format tidak didukung, dan ukuran > 5 MB', () {
      expect(
        () => StorageValidation.validateImageOrThrow(
          PickedImageFile(
            fileName: 'empty.jpg',
            mimeType: 'image/jpeg',
            bytes: Uint8List(0),
            source: ImageSource.camera,
          ),
        ),
        throwsA(isA<StorageFailureException>()),
      );

      expect(
        () => StorageValidation.validateImageOrThrow(
          PickedImageFile(
            fileName: 'doc.pdf',
            mimeType: 'application/pdf',
            bytes: Uint8List.fromList(<int>[0x25, 0x50, 0x44, 0x46]),
            source: ImageSource.gallery,
          ),
        ),
        throwsA(isA<StorageFailureException>()),
      );

      expect(
        () => StorageValidation.validateImageOrThrow(
          PickedImageFile(
            fileName: 'huge.jpg',
            mimeType: 'image/jpeg',
            bytes: Uint8List(StorageValidation.maxFileSizeBytes + 1),
            source: ImageSource.camera,
          ),
        ),
        throwsA(isA<StorageFailureException>()),
      );

      expect(
        StorageValidation.validateImageOrThrow(
          PickedImageFile(
            fileName: 'ok.jpg',
            mimeType: 'application/octet-stream',
            bytes: _validJpegBytes,
            source: ImageSource.camera,
          ),
        ),
        equals('image/jpeg'),
      );
    });
  });

  group('A. Pemilihan Foto (Kamera, Galeri, Izin, Error)', () {
    test('1. berhasil memilih foto dari kamera', () async {
      final repo = _FakeStorageRepository();
      final provider = HandoverProofProvider(storageRepository: repo);

      final ok = await provider.pickImageFromCamera();

      expect(ok, isTrue);
      expect(provider.hasSelectedPreview, isTrue);
      expect(provider.selectedImage!.source, ImageSource.camera);
      expect(provider.hasStoredProof, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.successMessage, contains('Foto berhasil dipilih'));

      provider.dispose();
    });

    test('2. berhasil memilih foto dari galeri', () async {
      final repo = _FakeStorageRepository();
      final provider = HandoverProofProvider(storageRepository: repo);

      final ok = await provider.pickImageFromGallery();

      expect(ok, isTrue);
      expect(provider.hasSelectedPreview, isTrue);
      expect(provider.selectedImage!.source, ImageSource.gallery);
      expect(provider.errorMessage, isNull);

      provider.dispose();
    });

    test('3. pengguna membatalkan pemilihan foto tanpa merusak state', () async {
      final repo = _FakeStorageRepository()
        ..onPickCamera = () async =>
            const ImagePickResult(status: ImagePickStatus.cancelled);
      final provider = HandoverProofProvider(storageRepository: repo);

      final ok = await provider.pickImageFromCamera();

      expect(ok, isFalse);
      expect(provider.hasSelectedPreview, isFalse);
      expect(provider.errorMessage, isNull);

      provider.dispose();
    });

    test('4. izin kamera ditolak dan ditolak permanen ditangani sesuai PRD 7.5', () async {
      final repo = _FakeStorageRepository()
        ..onPickCamera = () async => const ImagePickResult(
          status: ImagePickStatus.cameraPermissionDenied,
          message: 'Izin kamera diperlukan untuk mengambil foto bukti penyerahan.',
        );
      final provider = HandoverProofProvider(storageRepository: repo);

      expect(await provider.pickImageFromCamera(), isFalse);
      expect(provider.isCameraPermissionDenied, isTrue);
      expect(provider.isCameraPermissionDeniedForever, isFalse);
      expect(provider.errorMessage, contains('Izin kamera'));

      repo.onPickCamera = () async => const ImagePickResult(
        status: ImagePickStatus.cameraPermissionDeniedForever,
        message:
            'Izin kamera ditolak permanen. Aktifkan izin kamera melalui Pengaturan aplikasi.',
      );
      expect(await provider.pickImageFromCamera(), isFalse);
      expect(provider.isCameraPermissionDenied, isTrue);
      expect(provider.isCameraPermissionDeniedForever, isTrue);

      // Pilihan galeri tetap tersedia dan berfungsi saat kamera ditolak.
      expect(await provider.pickImageFromGallery(), isTrue);
      expect(provider.isCameraPermissionDenied, isFalse);
      expect(provider.hasSelectedPreview, isTrue);

      provider.dispose();
    });

    test('5. kamera tidak tersedia menampilkan pesan informatif tanpa crash', () async {
      final repo = _FakeStorageRepository()
        ..onPickCamera = () async => const ImagePickResult(
          status: ImagePickStatus.noCameraAvailable,
          message:
              'Kamera tidak tersedia pada perangkat ini. Silakan pilih foto dari galeri.',
        );
      final provider = HandoverProofProvider(storageRepository: repo);

      expect(await provider.pickImageFromCamera(), isFalse);
      expect(provider.errorMessage, contains('Kamera tidak tersedia'));

      provider.dispose();
    });

    test('6. file foto tidak valid ditolak saat dipilih maupun diunggah', () async {
      final repo = _FakeStorageRepository()
        ..onPickGallery = () async => ImagePickResult(
          status: ImagePickStatus.picked,
          image: PickedImageFile(
            fileName: 'invalid.txt',
            mimeType: 'text/plain',
            bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
            source: ImageSource.gallery,
          ),
        );
      final provider = HandoverProofProvider(storageRepository: repo);

      expect(await provider.pickImageFromGallery(), isFalse);
      expect(provider.hasSelectedPreview, isFalse);
      expect(provider.errorMessage, contains('Format foto tidak didukung'));

      provider.dispose();
    });

    test('DeviceImagePickerGateway memetakan PlatformException camera_access_denied melalui mock platform channel', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('plugins.flutter.io/image_picker');
      var mockedCode = 'camera_access_denied';
      var mockedMessage = 'The user did not allow camera access.';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            throw PlatformException(
              code: mockedCode,
              message: mockedMessage,
            );
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final gateway = DeviceImagePickerGateway();
      final deniedResult = await gateway.pickImage(ImageSource.camera);

      expect(deniedResult.status, ImagePickStatus.cameraPermissionDenied);
      expect(deniedResult.message, contains('Izin kamera'));

      mockedCode = 'no_available_camera';
      mockedMessage = 'No cameras available for taking pictures.';
      final noCameraResult = await gateway.pickImage(ImageSource.camera);

      expect(noCameraResult.status, ImagePickStatus.noCameraAvailable);
      expect(noCameraResult.message, contains('Kamera tidak tersedia'));
    });
  });

  group('B. Upload, Kegagalan Metadata, Orphan, & Retry', () {
    test('7, 12, 13. upload berhasil menyimpan file ke Storage lalu mencatat metadata handover_proofs', () async {
      final repo = _FakeStorageRepository();
      final provider = HandoverProofProvider(storageRepository: repo);

      await provider.pickImageFromCamera();
      final ok = await provider.uploadHandoverProof(orderId);

      expect(ok, isTrue);
      expect(repo.uploadCalls, 1);
      expect(repo.storageObjects, hasLength(1));
      expect(repo.storageObjects.single, startsWith('$orderId/'));
      expect(provider.hasStoredProof, isTrue);
      expect(provider.proof!.orderId, orderId);
      expect(provider.hasSelectedPreview, isFalse);
      expect(provider.canRetry, isFalse);
      expect(provider.signedUrl, isNotNull);
      expect(provider.successMessage, 'Foto berhasil diunggah dan tersimpan.');

      provider.dispose();
    });

    test('8, 9, 10, 11, 12. upload gagal koneksi/Storage tidak menyimpan metadata dan retry berhasil tanpa duplikasi', () async {
      final repo = _FakeStorageRepository();
      var attempt = 0;
      repo.onUploadProof = ({
        required String orderId,
        required PickedImageFile image,
        String? targetStoragePath,
        bool storageAlreadyUploaded = false,
      }) async {
        attempt++;
        if (attempt == 1) {
          throw const StorageFailureException(
            'Pengunggahan bukti gagal. Periksa koneksi internet dan coba lagi.',
            isNetworkError: true,
          );
        }
        if (attempt == 2) {
          throw const StorageFailureException(
            'Pengunggahan foto ke penyimpanan gagal. Coba lagi.',
          );
        }
        final path = targetStoragePath ?? '$orderId/retry.png';
        repo.storageObjects.add(path);
        final proof = HandoverProof(
          id: 'proof-ok',
          orderId: orderId,
          uploadedBy: 'petugas-1',
          storagePath: path,
          uploadedAt: DateTime.utc(2026, 12, 18, 12, 5),
        );
        repo.metadataByOrderId[orderId] = proof;
        return proof;
      };

      final provider = HandoverProofProvider(storageRepository: repo);
      await provider.pickImageFromCamera();
      final selectedBeforeFail = provider.selectedImage;

      // Kegagalan 1 (koneksi)
      expect(await provider.uploadHandoverProof(orderId), isFalse);
      expect(provider.hasStoredProof, isFalse);
      expect(repo.metadataByOrderId, isEmpty);
      expect(provider.canRetry, isTrue);
      expect(provider.selectedImage, same(selectedBeforeFail));
      final firstPath = provider.pendingRetryPath;
      expect(firstPath, startsWith('$orderId/'));

      // Kegagalan 2 (Storage) via retryUpload
      expect(await provider.retryUpload(orderId), isFalse);
      expect(provider.hasStoredProof, isFalse);
      expect(repo.metadataByOrderId, isEmpty);
      expect(provider.pendingRetryPath, equals(firstPath));

      // Retry ke-3 berhasil menggunakan path konsisten yang sama tanpa duplikat
      expect(await provider.retryUpload(orderId), isTrue);
      expect(provider.hasStoredProof, isTrue);
      expect(repo.metadataByOrderId.length, 1);
      expect(repo.storageObjects.single, equals(firstPath));
      expect(provider.canRetry, isFalse);

      provider.dispose();
    });

    test('14. provider mencegah upload ganda saat proses upload masih berjalan', () async {
      final completer = Completer<HandoverProof>();
      final repo = _FakeStorageRepository()
        ..onUploadProof = ({
          required String orderId,
          required PickedImageFile image,
          String? targetStoragePath,
          bool storageAlreadyUploaded = false,
        }) => completer.future;

      final provider = HandoverProofProvider(storageRepository: repo);
      await provider.pickImageFromCamera();

      final firstUpload = provider.uploadHandoverProof(orderId);
      expect(provider.isUploading, isTrue);

      expect(await provider.uploadHandoverProof(orderId), isFalse);
      expect(await provider.retryUpload(orderId), isFalse);
      expect(repo.uploadCalls, 1);

      final proof = HandoverProof(
        id: 'proof-1',
        orderId: orderId,
        uploadedBy: 'petugas-1',
        storagePath: '$orderId/1.png',
      );
      repo.metadataByOrderId[orderId] = proof;
      completer.complete(proof);

      expect(await firstUpload, isTrue);
      expect(provider.isUploading, isFalse);

      provider.dispose();
    });

    test('15 & 16. kegagalan insert metadata setelah upload Storage ditandai aman dan menangani orphan path', () async {
      final repo = _FakeStorageRepository();
      var step = 0;
      repo.onUploadProof = ({
        required String orderId,
        required PickedImageFile image,
        String? targetStoragePath,
        bool storageAlreadyUploaded = false,
      }) async {
        step++;
        final path = targetStoragePath ?? '$orderId/orphan_test.png';
        repo.storageObjects.add(path);
        if (step == 1) {
          throw StorageFailureException(
            'Gagal mencatat metadata bukti penyerahan. Tekan Coba Lagi.',
            storageUploadSucceeded: true,
            orphanStoragePath: path,
          );
        }
        final proof = HandoverProof(
          id: 'proof-recovered',
          orderId: orderId,
          uploadedBy: 'petugas-1',
          storagePath: path,
        );
        repo.metadataByOrderId[orderId] = proof;
        return proof;
      };

      final provider = HandoverProofProvider(storageRepository: repo);
      await provider.pickImageFromCamera();

      expect(await provider.uploadHandoverProof(orderId), isFalse);
      expect(provider.hasStoredProof, isFalse);
      expect(provider.lastOrphanStoragePath, startsWith('$orderId/'));
      expect(provider.canRetry, isTrue);

      // Retry memakai path yang sama dan akhirnya mencatat metadata
      expect(await provider.retryUpload(orderId), isTrue);
      expect(provider.hasStoredProof, isTrue);
      expect(provider.lastOrphanStoragePath, isNull);
      expect(repo.storageObjects.length, 1);

      provider.dispose();
    });
  });

  group('C. Signed URL', () {
    test('17, 18, 19, 20. Signed URL dibuat dari path privat, menangani bukti kosong/gagal, dan memperbarui URL kedaluwarsa', () async {
      final repo = _FakeStorageRepository();
      final provider = HandoverProofProvider(storageRepository: repo);

      // 18. Metadata bukti tidak ditemukan -> tidak error dan signedUrl null
      expect(await provider.loadHandoverProof(orderId), isTrue);
      expect(provider.hasStoredProof, isFalse);
      expect(provider.signedUrl, isNull);

      // 17. Metadata tersedia -> Signed URL dibuat
      repo.metadataByOrderId[orderId] = HandoverProof(
        id: 'proof-1',
        orderId: orderId,
        uploadedBy: 'petugas-1',
        storagePath: '$orderId/saved.jpg',
        uploadedAt: DateTime.utc(2026, 12, 18, 13, 0),
      );

      expect(await provider.loadHandoverProof(orderId), isTrue);
      expect(provider.hasStoredProof, isTrue);
      expect(provider.signedUrl, contains('$orderId/saved.jpg'));
      expect(provider.isSignedUrlExpired, isFalse);

      // 20. Simulasi Signed URL kedaluwarsa lalu diperbarui otomatis lewat handleImageLoadError
      repo.onCreateSignedUrl = (path, expiresIn) async {
        if (repo.createSignedUrlCalls == 2) {
          return SignedUrlResult(
            url: 'https://storage.example.supabase.co/sign/$path?token=expired',
            expiresAt: DateTime.now().subtract(const Duration(seconds: 5)),
          );
        }
        return SignedUrlResult(
          url: 'https://storage.example.supabase.co/sign/$path?token=fresh',
          expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
        );
      };

      await provider.loadSignedUrl(orderId, forceRefresh: true);
      expect(provider.isSignedUrlExpired, isTrue);
      expect(provider.signedUrl, contains('token=expired'));

      await provider.handleImageLoadError(orderId);
      expect(provider.isSignedUrlExpired, isFalse);
      expect(provider.signedUrl, contains('token=fresh'));

      // 19. Signed URL gagal dibuat
      repo.onCreateSignedUrl = (_, _) async {
        throw const StorageFailureException(
          'Foto tidak dapat dimuat. Silakan coba muat ulang.',
        );
      };
      final failedUrl = await provider.loadSignedUrl(orderId, forceRefresh: true);
      expect(failedUrl, isNull);
      expect(provider.signedUrl, isNull);
      expect(provider.errorMessage, contains('Foto tidak dapat dimuat'));

      provider.dispose();
    });
  });

  group('D. Integrasi Status & Syarat Selesai (T09 & T10)', () {
    test('21, 22, 23, 24. preview/gagal upload tidak memenuhi syarat Selesai, hanya bukti tersimpan + pembayaran lunas (T10) yang mengizinkan Selesai', () async {
      final storageRepo = _FakeStorageRepository();
      final detail = PetugasOrderDetail(
        order: const Order(
          id: orderId,
          customerId: 'cust-a',
          status: OrderStatus.diserahkan,
          deliveryMethod: DeliveryMethod.diantarPetugas,
          address: 'Jl. Melati No. 1',
          estimatedTotal: 25000,
          finalTotal: 25000,
        ),
        customer: const PetugasCustomerInfo(id: 'cust-a', fullName: 'Budi'),
        items: const <OrderItem>[
          OrderItem(
            id: 'oi-1',
            orderId: orderId,
            serviceId: 'svc-1',
            serviceName: 'Cuci Reguler',
            unitPrice: 7000,
            estimatedQty: 3,
            actualQty: 3.5,
            subtotal: 25000,
          ),
        ],
        payment: const OrderPaymentSummary(
          id: 'pay-1',
          orderId: orderId,
          amount: 25000,
          method: 'tunai',
          status: 'Sudah Dibayar',
        ),
        handoverProof: null,
      );

      final petugasRepo = _FakePetugasOrderRepository(
        detail,
        storageRepository: storageRepo,
      );
      final petugasProvider = PetugasOrderProvider(repository: petugasRepo);
      final proofProvider = HandoverProofProvider(
        storageRepository: storageRepo,
      );

      await petugasProvider.loadOrderDetail(orderId);
      expect(petugasProvider.selectedOrder!.hasHandoverProof, isFalse);
      expect(petugasProvider.selectedOrder!.canCompleteOrder, isFalse);

      // 21. Baru memilih foto (preview lokal) tidak dianggap bukti tersimpan
      await proofProvider.pickImageFromCamera();
      expect(proofProvider.hasSelectedPreview, isTrue);
      expect(proofProvider.hasStoredProof, isFalse);
      expect(
        await petugasProvider.advanceOrderStatus(
          orderId,
          explicitNextStatus: OrderStatus.selesai,
        ),
        isFalse,
      );

      // 22. Upload gagal tidak memenuhi syarat Selesai
      storageRepo.onUploadProof = ({
        required String orderId,
        required PickedImageFile image,
        String? targetStoragePath,
        bool storageAlreadyUploaded = false,
      }) async {
        throw const StorageFailureException('Gagal upload', isNetworkError: true);
      };
      expect(await proofProvider.uploadHandoverProof(orderId), isFalse);
      await petugasProvider.loadOrderDetail(orderId);
      expect(petugasProvider.selectedOrder!.hasHandoverProof, isFalse);
      expect(petugasProvider.selectedOrder!.canCompleteOrder, isFalse);

      // 23. Upload berhasil -> refresh PetugasOrderProvider -> syarat bukti terpenuhi
      storageRepo.onUploadProof = null;
      expect(await proofProvider.retryUpload(orderId), isTrue);
      await petugasProvider.loadOrderDetail(orderId);
      expect(petugasProvider.selectedOrder!.hasHandoverProof, isTrue);
      expect(petugasProvider.selectedOrder!.isPaymentConfirmed, isTrue);
      expect(petugasProvider.selectedOrder!.canCompleteOrder, isTrue);
      expect(
        await petugasProvider.advanceOrderStatus(
          orderId,
          explicitNextStatus: OrderStatus.selesai,
        ),
        isTrue,
      );
      expect(petugasProvider.selectedOrder!.order.status, OrderStatus.selesai);

      // 24. Jika pembayaran T10 masih Belum Dibayar, Selesai tetap ditolak meski bukti T14 tersedia
      final unpaidOrderId = '22222222-2222-2222-2222-222222222222';
      storageRepo.metadataByOrderId[unpaidOrderId] = HandoverProof(
        id: 'proof-unpaid',
        orderId: unpaidOrderId,
        uploadedBy: 'petugas-1',
        storagePath: '$unpaidOrderId/proof.jpg',
      );
      final unpaidRepo = _FakePetugasOrderRepository(
        PetugasOrderDetail(
          order: detail.order.copyWith(id: unpaidOrderId),
          customer: detail.customer,
          items: detail.items,
          payment: OrderPaymentSummary(
            id: 'pay-2',
            orderId: unpaidOrderId,
            amount: 25000,
            method: 'tunai',
            status: 'Belum Dibayar',
          ),
        ),
        storageRepository: storageRepo,
      );
      final unpaidProvider = PetugasOrderProvider(repository: unpaidRepo);
      await unpaidProvider.loadOrderDetail(unpaidOrderId);
      expect(unpaidProvider.selectedOrder!.hasHandoverProof, isTrue);
      expect(unpaidProvider.selectedOrder!.isPaymentConfirmed, isFalse);
      expect(unpaidProvider.selectedOrder!.canCompleteOrder, isFalse);
      expect(
        await unpaidProvider.advanceOrderStatus(
          unpaidOrderId,
          explicitNextStatus: OrderStatus.selesai,
        ),
        isFalse,
      );

      petugasProvider.dispose();
      unpaidProvider.dispose();
      proofProvider.dispose();
    });
  });

  group('E. Isolasi Customer & Widget Integration T05 / T09', () {
    test('25 & 26. Customer pemilik memperoleh metadata & Signed URL; Customer lain ditolak oleh RLS', () async {
      final storageRepo = _FakeStorageRepository()
        ..orderOwners[orderId] = 'cust-a';
      storageRepo.metadataByOrderId[orderId] = HandoverProof(
        id: 'proof-1',
        orderId: orderId,
        uploadedBy: 'petugas-1',
        storagePath: '$orderId/evidence.jpg',
        uploadedAt: DateTime.utc(2026, 12, 18, 13, 0),
      );

      // Customer A (pemilik pesanan) -> sukses
      storageRepo.activeUserId = 'cust-a';
      storageRepo.activeRole = 'customer';
      final ownerProvider = HandoverProofProvider(
        storageRepository: storageRepo,
      );
      expect(await ownerProvider.loadHandoverProof(orderId), isTrue);
      expect(ownerProvider.hasStoredProof, isTrue);
      expect(ownerProvider.signedUrl, contains('$orderId/evidence.jpg'));
      expect(ownerProvider.isPermissionDenied, isFalse);
      ownerProvider.dispose();

      // Customer B (bukan pemilik pesanan) -> ditolak, tidak disamarkan jadi kosong
      storageRepo.activeUserId = 'cust-b';
      storageRepo.activeRole = 'customer';
      final intruderProvider = HandoverProofProvider(
        storageRepository: storageRepo,
      );
      expect(await intruderProvider.loadHandoverProof(orderId), isFalse);
      expect(intruderProvider.hasStoredProof, isFalse);
      expect(intruderProvider.signedUrl, isNull);
      expect(intruderProvider.isPermissionDenied, isTrue);
      expect(intruderProvider.errorMessage, contains('tidak memiliki izin'));
      intruderProvider.dispose();
    });

    testWidgets('PetugasOrderDetailScreen + HandoverProofUploadSection upload & retry lalu menyegarkan status bukti', (tester) async {
      final storageRepo = _FakeStorageRepository();
      var shouldFailOnce = true;
      storageRepo.onUploadProof = ({
        required String orderId,
        required PickedImageFile image,
        String? targetStoragePath,
        bool storageAlreadyUploaded = false,
      }) async {
        if (shouldFailOnce) {
          shouldFailOnce = false;
          throw const StorageFailureException(
            'Pengunggahan bukti gagal. Periksa koneksi internet dan coba lagi.',
            isNetworkError: true,
          );
        }
        final path = targetStoragePath ?? '$orderId/widget_proof.png';
        final proof = HandoverProof(
          id: 'proof-widget',
          orderId: orderId,
          uploadedBy: 'petugas-1',
          storagePath: path,
          uploadedAt: DateTime.utc(2026, 12, 18, 13, 30),
        );
        storageRepo.metadataByOrderId[orderId] = proof;
        return proof;
      };

      final petugasRepo = _FakePetugasOrderRepository(
        PetugasOrderDetail(
          order: const Order(
            id: orderId,
            customerId: 'cust-a',
            status: OrderStatus.diserahkan,
            deliveryMethod: DeliveryMethod.ambilSendiri,
            estimatedTotal: 14000,
            finalTotal: 14000,
          ),
          customer: const PetugasCustomerInfo(id: 'cust-a', fullName: 'Sinta'),
          items: const <OrderItem>[
            OrderItem(
              id: 'oi-1',
              orderId: orderId,
              serviceId: 'svc-1',
              serviceName: 'Cuci Reguler',
              unitPrice: 7000,
              estimatedQty: 2,
              actualQty: 2,
              subtotal: 14000,
            ),
          ],
          payment: const OrderPaymentSummary(
            id: 'pay-1',
            orderId: orderId,
            amount: 14000,
            method: 'tunai',
            status: 'Sudah Dibayar',
          ),
        ),
        storageRepository: storageRepo,
      );

      final petugasProvider = PetugasOrderProvider(repository: petugasRepo);
      final proofProvider = HandoverProofProvider(
        storageRepository: storageRepo,
      );
      final locationProvider = LocationProvider(
        locationRepository: _FakeLocationRepository(),
      );
      final connectivityProvider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        onConnectivityChanged: () => const Stream.empty(),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ConnectivityProvider>.value(
              value: connectivityProvider,
            ),
            ChangeNotifierProvider<PetugasOrderProvider>.value(
              value: petugasProvider,
            ),
            ChangeNotifierProvider<LocationProvider>.value(
              value: locationProvider,
            ),
            ChangeNotifierProvider<HandoverProofProvider>.value(
              value: proofProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: PetugasOrderDetailScreen(
              orderId: orderId,
              petugasOrderProvider: petugasProvider,
              locationProvider: locationProvider,
              handoverProofProvider: proofProvider,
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

      Future<void> scrollIntoView(Finder finder) async {
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: listScrollable,
        );
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await Scrollable.ensureVisible(
          tester.element(finder),
          alignment: 0.4,
        );
        await tester.pumpAndSettle();
      }

      await scrollIntoView(find.byType(HandoverProofUploadSection));
      final takePhotoFinder = find.widgetWithText(FilledButton, 'Ambil Foto');
      await scrollIntoView(takePhotoFinder);

      await tester.tap(takePhotoFinder);
      await tester.pumpAndSettle();

      final uploadFinder = find.widgetWithText(FilledButton, 'Unggah Bukti');
      expect(uploadFinder, findsOneWidget);
      await scrollIntoView(uploadFinder);
      await tester.tap(uploadFinder);
      await tester.pumpAndSettle();

      final retryFinder = find.widgetWithText(FilledButton, 'Coba Lagi');
      expect(retryFinder, findsOneWidget);
      expect(petugasProvider.selectedOrder!.hasHandoverProof, isFalse);

      await scrollIntoView(retryFinder);
      await tester.tap(retryFinder);
      await tester.pumpAndSettle();

      expect(find.text('Bukti Penyerahan Tersimpan'), findsOneWidget);
      expect(petugasProvider.selectedOrder!.hasHandoverProof, isTrue);

      petugasProvider.dispose();
      proofProvider.dispose();
      locationProvider.dispose();
      connectivityProvider.dispose();
    });

    testWidgets('CustomerOrderDetailScreen menyematkan HandoverProofViewer dan merender bukti via Signed URL', (tester) async {
      await HttpOverrides.runZoned(
        () async {
          final storageRepo = _FakeStorageRepository()
            ..activeUserId = 'cust-a'
            ..activeRole = 'customer'
            ..orderOwners[orderId] = 'cust-a';
          storageRepo.metadataByOrderId[orderId] = HandoverProof(
            id: 'proof-cust',
            orderId: orderId,
            uploadedBy: 'petugas-1',
            storagePath: '$orderId/cust_view.jpg',
            uploadedAt: DateTime.utc(2026, 12, 18, 14, 0),
          );

          final customerRepo = _FakeCustomerOrderRepository(
            CustomerOrderDetail(
              order: const Order(
                id: orderId,
                customerId: 'cust-a',
                status: OrderStatus.selesai,
                deliveryMethod: DeliveryMethod.ambilSendiri,
                estimatedTotal: 14000,
                finalTotal: 14000,
              ),
              items: const <OrderItem>[
                OrderItem(
                  id: 'oi-1',
                  orderId: orderId,
                  serviceId: 'svc-1',
                  serviceName: 'Cuci Reguler',
                  unitPrice: 7000,
                  estimatedQty: 2,
                  actualQty: 2,
                  subtotal: 14000,
                ),
              ],
              payment: const OrderPaymentSummary(
                id: 'pay-1',
                orderId: orderId,
                amount: 14000,
                method: 'tunai',
                status: 'Sudah Dibayar',
              ),
              handoverProof: HandoverProofSummary(
                id: 'proof-cust',
                orderId: orderId,
                uploadedAt: DateTime.utc(2026, 12, 18, 14, 0),
              ),
            ),
            activeCustomerId: 'cust-a',
            storageRepository: storageRepo,
          );

          final customerProvider = CustomerOrderProvider(
            repository: customerRepo,
          );
          final proofProvider = HandoverProofProvider(
            storageRepository: storageRepo,
          );
          final authProvider = AuthProvider(
            authRepository: _StubAuthRepository('cust-a'),
            profileRepository: _StubProfileRepository(
              const UserProfile(
                id: 'cust-a',
                email: 'cust-a@laundrytrack.id',
                fullName: 'Customer A',
                role: UserRole.customer,
                isActive: true,
              ),
            ),
          );
          await authProvider.initialize();
          final connectivityProvider = ConnectivityProvider(
            autoInitialize: false,
            checkConnectivity: () async => const <ConnectivityResult>[
              ConnectivityResult.wifi,
            ],
            onConnectivityChanged: () => const Stream.empty(),
          );

          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider<ConnectivityProvider>.value(
                  value: connectivityProvider,
                ),
                ChangeNotifierProvider<AuthProvider>.value(
                  value: authProvider,
                ),
                ChangeNotifierProvider<CustomerOrderProvider>.value(
                  value: customerProvider,
                ),
                ChangeNotifierProvider<HandoverProofProvider>.value(
                  value: proofProvider,
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: CustomerOrderDetailScreen(
                  orderId: orderId,
                  customerOrderProvider: customerProvider,
                  handoverProofProvider: proofProvider,
                  paymentSection: const SizedBox.shrink(),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          final listScrollable = find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            find.byType(HandoverProofViewer),
            250,
            scrollable: listScrollable,
          );
          await tester.pump();

          expect(find.byType(HandoverProofViewer), findsOneWidget);
          expect(proofProvider.hasStoredProof, isTrue);
          expect(proofProvider.signedUrl, contains('$orderId/cust_view.jpg'));
          expect(find.byType(Image), findsOneWidget);

          customerProvider.dispose();
          proofProvider.dispose();
          authProvider.dispose();
          connectivityProvider.dispose();
        },
        createHttpClient: (_) => _TestImageHttpClient(_validPngBytes),
      );
    });
  });
}

class _TestImageHttpClient implements HttpClient {
  _TestImageHttpClient(this._bytes);

  final Uint8List _bytes;

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _TestImageHttpClientRequest(_bytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestImageHttpClientRequest implements HttpClientRequest {
  _TestImageHttpClientRequest(this._bytes);

  final Uint8List _bytes;
  final HttpHeaders _headers = _TestImageHttpHeaders();

  @override
  HttpHeaders get headers => _headers;

  @override
  Future<HttpClientResponse> close() async =>
      _TestImageHttpClientResponse(_bytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestImageHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _TestImageHttpClientResponse(this._bytes);

  final Uint8List _bytes;

  @override
  int get statusCode => HttpStatus.ok;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_bytes).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestImageHttpHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

