import 'dart:async';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:laundry_track/models/handover_proof.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Status hasil pengambilan gambar melalui kamera atau galeri.
enum ImagePickStatus {
  picked,
  cancelled,
  cameraPermissionDenied,
  cameraPermissionDeniedForever,
  noCameraAvailable,
  error,
}

/// Representasi file gambar lintas platform (Android & Web) tanpa
/// ketergantungan pada `dart:io`.
class PickedImageFile {
  const PickedImageFile({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
    required this.source,
  });

  final String fileName;
  final String mimeType;
  final Uint8List bytes;
  final ImageSource source;

  int get sizeBytes => bytes.length;
}

/// Hasil terstruktur dari pengambilan gambar perangkat.
class ImagePickResult {
  const ImagePickResult({
    required this.status,
    this.image,
    this.message,
  });

  final ImagePickStatus status;
  final PickedImageFile? image;
  final String? message;

  bool get isSuccess => status == ImagePickStatus.picked && image != null;
}

/// Hasil pembuatan Signed URL sementara untuk mengakses objek pada bucket privat.
class SignedUrlResult {
  const SignedUrlResult({
    required this.url,
    required this.expiresAt,
  });

  final String url;
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// Exception operasi Storage, pengambilan gambar, atau metadata `handover_proofs`.
class StorageFailureException implements Exception {
  const StorageFailureException(
    this.message, {
    this.isPermissionDenied = false,
    this.isSessionExpired = false,
    this.isNetworkError = false,
    this.isValidationError = false,
    this.storageUploadSucceeded = false,
    this.orphanStoragePath,
  });

  final String message;
  final bool isPermissionDenied;
  final bool isSessionExpired;
  final bool isNetworkError;
  final bool isValidationError;

  /// Bernilai `true` bila file sudah berhasil terunggah ke Storage, namun
  /// pencatatan metadata ke `handover_proofs` gagal.
  final bool storageUploadSucceeded;

  /// Path file di bucket yang baru diunggah namun metadata-nya gagal tersimpan,
  /// sehingga retry dapat memakai ulang path yang sama atau ditangani aman.
  final String? orphanStoragePath;

  @override
  String toString() => message;
}

/// Abstraksi pemilih gambar perangkat agar mudah diuji pada unit test tanpa
/// kamera atau galeri sungguhan.
abstract class ImagePickerGateway {
  Future<ImagePickResult> pickImage(ImageSource source);

  Future<ImagePickResult?> retrieveLostImage();
}

/// Implementasi [ImagePickerGateway] menggunakan plugin `image_picker`.
class DeviceImagePickerGateway implements ImagePickerGateway {
  DeviceImagePickerGateway({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<ImagePickResult> pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );

      if (picked == null) {
        return const ImagePickResult(status: ImagePickStatus.cancelled);
      }

      return await _toPickResult(picked, source);
    } on PlatformException catch (error) {
      return _mapPlatformException(error, source);
    } on UnimplementedError {
      return ImagePickResult(
        status: source == ImageSource.camera
            ? ImagePickStatus.noCameraAvailable
            : ImagePickStatus.error,
        message: source == ImageSource.camera
            ? 'Kamera tidak tersedia pada perangkat atau platform ini. Gunakan pilihan dari galeri.'
            : 'Pemilih galeri tidak tersedia pada platform ini.',
      );
    } catch (_) {
      return ImagePickResult(
        status: ImagePickStatus.error,
        message: source == ImageSource.camera
            ? 'Terjadi kesalahan saat membuka kamera. Anda dapat mencoba lagi atau memilih foto dari galeri.'
            : 'Gagal memilih foto dari galeri. Silakan coba lagi.',
      );
    }
  }

  @override
  Future<ImagePickResult?> retrieveLostImage() async {
    try {
      final response = await _picker.retrieveLostData();
      if (response.isEmpty) {
        return null;
      }

      final files = response.files;
      final file = response.file ??
          ((files != null && files.isNotEmpty) ? files.first : null);
      if (file != null) {
        return await _toPickResult(file, ImageSource.camera);
      }

      if (response.exception != null) {
        return _mapPlatformException(response.exception!, ImageSource.camera);
      }
      return null;
    } on UnimplementedError {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<ImagePickResult> _toPickResult(
    XFile file,
    ImageSource source,
  ) async {
    final bytes = await file.readAsBytes();
    final rawName = file.name.trim();
    final fileName = rawName.isNotEmpty
        ? rawName
        : 'proof_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final mimeType =
        StorageValidation.resolveAllowedMimeType(
          fileName: fileName,
          explicitMimeType: file.mimeType,
          bytes: bytes,
        ) ??
        'application/octet-stream';

    return ImagePickResult(
      status: ImagePickStatus.picked,
      image: PickedImageFile(
        fileName: fileName,
        mimeType: mimeType,
        bytes: bytes,
        source: source,
      ),
    );
  }

  ImagePickResult _mapPlatformException(
    PlatformException error,
    ImageSource source,
  ) {
    final code = error.code.toLowerCase();
    final msg = (error.message ?? '').toLowerCase();

    if (code == 'camera_access_denied' ||
        (source == ImageSource.camera &&
            (code.contains('permission') || msg.contains('permission')))) {
      final isPermanent =
          code.contains('permanently') ||
          msg.contains('permanently') ||
          msg.contains('never ask');
      return ImagePickResult(
        status: isPermanent
            ? ImagePickStatus.cameraPermissionDeniedForever
            : ImagePickStatus.cameraPermissionDenied,
        message: isPermanent
            ? 'Izin kamera ditolak permanen. Aktifkan izin kamera melalui Pengaturan aplikasi pada perangkat, atau pilih foto dari galeri.'
            : 'Izin kamera diperlukan untuk mengambil foto bukti penyerahan. Izinkan akses kamera atau pilih foto dari galeri.',
      );
    }

    if (code == 'photo_access_denied') {
      return const ImagePickResult(
        status: ImagePickStatus.error,
        message:
            'Izin akses galeri/foto ditolak. Aktifkan izin akses media pada pengaturan perangkat Anda.',
      );
    }

    if (code == 'no_available_camera' || msg.contains('no cameras available')) {
      return const ImagePickResult(
        status: ImagePickStatus.noCameraAvailable,
        message:
            'Kamera tidak tersedia pada perangkat ini. Silakan pilih foto dari galeri.',
      );
    }

    if (code == 'already_active') {
      return const ImagePickResult(
        status: ImagePickStatus.error,
        message:
            'Pemilih foto masih aktif. Selesaikan proses sebelumnya terlebih dahulu.',
      );
    }

    return ImagePickResult(
      status: ImagePickStatus.error,
      message: source == ImageSource.camera
          ? 'Tidak dapat membuka kamera perangkat. Coba ulangi atau pilih foto dari galeri.'
          : 'Tidak dapat membuka galeri perangkat. Silakan coba lagi.',
    );
  }
}

/// Helper validasi format dan ukuran file gambar sesuai konfigurasi bucket
/// privat `handover-proofs` pada `supabase/migrations/001_init.sql`.
class StorageValidation {
  const StorageValidation._();

  static const String bucketName = 'handover-proofs';
  static const int maxFileSizeBytes = 5 * 1024 * 1024; // 5 MB
  static const int defaultSignedUrlExpirySeconds = 300; // 5 menit

  static const Set<String> allowedMimeTypes = <String>{
    'image/jpeg',
    'image/png',
    'image/webp',
  };

  /// Mendeteksi MIME type valid (`image/jpeg`, `image/png`, `image/webp`) dari
  /// magic bytes, MIME eksplisit, atau ekstensi file.
  static String? resolveAllowedMimeType({
    required String fileName,
    String? explicitMimeType,
    Uint8List? bytes,
  }) {
    if (bytes != null && bytes.isNotEmpty) {
      final detectedFromMagic = _detectMimeFromBytes(bytes);
      if (detectedFromMagic != null) {
        return detectedFromMagic;
      }
    }

    final normalizedMime = explicitMimeType?.trim().toLowerCase();
    if (normalizedMime != null && normalizedMime.isNotEmpty) {
      if (normalizedMime == 'image/jpg') return 'image/jpeg';
      if (allowedMimeTypes.contains(normalizedMime)) {
        return normalizedMime;
      }
    }

    final lowerName = fileName.trim().toLowerCase();
    if (lowerName.endsWith('.jpg') || lowerName.endsWith('.jpeg')) {
      return 'image/jpeg';
    }
    if (lowerName.endsWith('.png')) {
      return 'image/png';
    }
    if (lowerName.endsWith('.webp')) {
      return 'image/webp';
    }
    return null;
  }

  static String? extensionForMimeType(String mimeType) {
    switch (mimeType.trim().toLowerCase()) {
      case 'image/jpeg':
      case 'image/jpg':
        return 'jpg';
      case 'image/png':
        return 'png';
      case 'image/webp':
        return 'webp';
      default:
        return null;
    }
  }

  /// Memvalidasi file foto terhadap ukuran dan MIME yang diizinkan bucket
  /// `handover-proofs`, lalu mengembalikan MIME type yang sudah dinormalisasi.
  static String validateImageOrThrow(PickedImageFile image) {
    if (image.bytes.isEmpty) {
      throw const StorageFailureException(
        'File foto kosong atau tidak terbaca. Silakan pilih foto lain.',
        isValidationError: true,
      );
    }

    if (image.sizeBytes > maxFileSizeBytes) {
      throw const StorageFailureException(
        'Ukuran foto melebihi batas maksimal 5 MB. Pilih foto lain atau kecilkan resolusi foto.',
        isValidationError: true,
      );
    }

    final mimeType = resolveAllowedMimeType(
      fileName: image.fileName,
      explicitMimeType: image.mimeType,
      bytes: image.bytes,
    );
    if (mimeType == null) {
      throw const StorageFailureException(
        'Format foto tidak didukung. Gunakan gambar berformat JPG, PNG, atau WebP.',
        isValidationError: true,
      );
    }

    return mimeType;
  }

  static String? _detectMimeFromBytes(Uint8List bytes) {
    // JPEG: FF D8 FF
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    // PNG: 89 50 4E 47 0D 0A 1A 0A
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }
    // WebP: RIFF....WEBP
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return null;
  }
}

/// Kontrak repository untuk pemilihan gambar, unggah bukti penyerahan ke
/// bucket privat `handover-proofs`, pencatatan metadata `public.handover_proofs`,
/// serta pembuatan Signed URL sesuai arsitektur Screen/Widget → Provider →
/// Repository → Supabase.
abstract class StorageRepository {
  Future<ImagePickResult> pickImageFromCamera();

  Future<ImagePickResult> pickImageFromGallery();

  Future<ImagePickResult?> retrieveLostImage();

  /// Menghasilkan path unik berformat `<order_id>/<filename>`.
  String buildStoragePath({
    required String orderId,
    required String mimeType,
    int? timestampMs,
  });

  /// Mengambil metadata bukti penyerahan dari `public.handover_proofs`.
  /// Mengembalikan `null` hanya jika bukti belum ada; kegagalan izin/RLS
  /// melempar [StorageFailureException].
  Future<HandoverProof?> fetchHandoverProof(String orderId);

  /// Mengunggah foto ke bucket privat `handover-proofs`, lalu mencatat
  /// metadata ke `public.handover_proofs` hanya setelah upload berhasil.
  Future<HandoverProof> uploadHandoverProof({
    required String orderId,
    required PickedImageFile image,
    String? targetStoragePath,
    bool storageAlreadyUploaded = false,
  });

  /// Menghasilkan Signed URL berbatas waktu untuk [storagePath] pada bucket privat.
  Future<SignedUrlResult> createSignedUrl(
    String storagePath, {
    int expiresInSeconds = StorageValidation.defaultSignedUrlExpirySeconds,
  });
}

/// Implementasi [StorageRepository] menggunakan `supabase_flutter` dan
/// `image_picker`.
class SupabaseStorageRepository implements StorageRepository {
  SupabaseStorageRepository({
    this._client,
    ImagePickerGateway? pickerGateway,
    this._requestTimeout = const Duration(seconds: 30),
  }) : _pickerGateway = pickerGateway ?? DeviceImagePickerGateway();

  final SupabaseClient? _client;
  final ImagePickerGateway _pickerGateway;
  final Duration _requestTimeout;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const String _proofColumns =
      'id, order_id, uploaded_by, storage_path, uploaded_at';

  @override
  Future<ImagePickResult> pickImageFromCamera() =>
      _pickerGateway.pickImage(ImageSource.camera);

  @override
  Future<ImagePickResult> pickImageFromGallery() =>
      _pickerGateway.pickImage(ImageSource.gallery);

  @override
  Future<ImagePickResult?> retrieveLostImage() =>
      _pickerGateway.retrieveLostImage();

  @override
  String buildStoragePath({
    required String orderId,
    required String mimeType,
    int? timestampMs,
  }) {
    final cleanOrderId = orderId.trim();
    final ext = StorageValidation.extensionForMimeType(mimeType) ?? 'jpg';
    final stamp = timestampMs ?? DateTime.now().millisecondsSinceEpoch;
    return '$cleanOrderId/${stamp}_proof.$ext';
  }

  String _requireCurrentUserId() {
    final user =
        _supabase.auth.currentSession?.user ?? _supabase.auth.currentUser;
    if (user == null || user.id.isEmpty) {
      throw const StorageFailureException(
        'Sesi login Anda telah berakhir. Silakan masuk kembali.',
        isSessionExpired: true,
      );
    }
    return user.id;
  }

  @override
  Future<HandoverProof?> fetchHandoverProof(String orderId) async {
    final trimmedOrderId = orderId.trim();
    if (trimmedOrderId.isEmpty) {
      throw const StorageFailureException(
        'ID pesanan tidak valid.',
        isValidationError: true,
      );
    }
    _requireCurrentUserId();

    try {
      final row = await _supabase
          .from('handover_proofs')
          .select(_proofColumns)
          .eq('order_id', trimmedOrderId)
          .maybeSingle()
          .timeout(_requestTimeout);

      if (row == null) {
        return null;
      }
      return HandoverProof.fromJson(Map<String, dynamic>.from(row));
    } on StorageFailureException {
      rethrow;
    } on TimeoutException {
      throw const StorageFailureException(
        'Waktu koneksi habis saat memeriksa bukti penyerahan. Coba muat ulang.',
        isNetworkError: true,
      );
    } on FormatException catch (error) {
      throw StorageFailureException(error.message);
    } on PostgrestException catch (error) {
      throw _mapPostgrestException(error);
    } catch (error) {
      throw _mapGenericNetworkException(
        error,
        fallbackMessage: 'Gagal memuat bukti penyerahan. Periksa koneksi Anda.',
      );
    }
  }

  @override
  Future<HandoverProof> uploadHandoverProof({
    required String orderId,
    required PickedImageFile image,
    String? targetStoragePath,
    bool storageAlreadyUploaded = false,
  }) async {
    final trimmedOrderId = orderId.trim();
    if (trimmedOrderId.isEmpty) {
      throw const StorageFailureException(
        'ID pesanan tidak valid.',
        isValidationError: true,
      );
    }

    final userId = _requireCurrentUserId();
    final mimeType = StorageValidation.validateImageOrThrow(image);

    // Pastikan belum ada bukti penyerahan valid yang tersimpan agar bukti lama
    // tidak pernah tertimpa atau terhapus secara sembarangan.
    final existingProof = await fetchHandoverProof(trimmedOrderId);
    if (existingProof != null) {
      throw const StorageFailureException(
        'Bukti penyerahan untuk pesanan ini sudah tersimpan.',
      );
    }

    final storagePath =
        (targetStoragePath != null && targetStoragePath.trim().isNotEmpty)
        ? targetStoragePath.trim()
        : buildStoragePath(orderId: trimmedOrderId, mimeType: mimeType);

    if (!storageAlreadyUploaded) {
      try {
        await _supabase.storage
            .from(StorageValidation.bucketName)
            .uploadBinary(
              storagePath,
              image.bytes,
              fileOptions: FileOptions(
                contentType: mimeType,
                upsert: false,
              ),
            )
            .timeout(_requestTimeout);
      } on TimeoutException {
        throw const StorageFailureException(
          'Waktu koneksi habis saat mengunggah foto. Periksa internet Anda dan coba lagi.',
          isNetworkError: true,
        );
      } on StorageException catch (error) {
        final alreadyExists = _isDuplicateStorageObject(error);
        if (!alreadyExists) {
          throw _mapStorageException(
            error,
            fallbackMessage:
                'Pengunggahan foto ke penyimpanan gagal. Periksa koneksi internet dan coba lagi.',
          );
        }
        // Jika retry menggunakan `targetStoragePath` yang sama dan objek sudah
        // berhasil masuk ke Storage pada percobaan sebelumnya, lanjutkan
        // penulisan metadata tanpa menggandakan file.
      } catch (error) {
        throw _mapGenericNetworkException(
          error,
          fallbackMessage:
              'Pengunggahan bukti gagal. Periksa koneksi internet dan coba lagi.',
        );
      }
    }

    // Tahap wajib berikutnya: catat metadata hanya setelah upload Storage
    // terkonfirmasi berhasil.
    try {
      final inserted = await _supabase
          .from('handover_proofs')
          .insert(<String, dynamic>{
            'order_id': trimmedOrderId,
            'uploaded_by': userId,
            'storage_path': storagePath,
          })
          .select(_proofColumns)
          .single()
          .timeout(_requestTimeout);

      return HandoverProof.fromJson(Map<String, dynamic>.from(inserted));
    } on TimeoutException {
      throw StorageFailureException(
        'Foto telah terunggah, tetapi pencatatan metadata mengalami timeout. Tekan Coba Lagi untuk menyelesaikannya.',
        isNetworkError: true,
        storageUploadSucceeded: true,
        orphanStoragePath: storagePath,
      );
    } on PostgrestException catch (error) {
      final mapped = _mapPostgrestException(error);
      await _bestEffortCleanupOrphan(storagePath);
      throw StorageFailureException(
        '${mapped.message} Tekan Coba Lagi untuk mengulang pencatatan bukti.',
        isPermissionDenied: mapped.isPermissionDenied,
        isSessionExpired: mapped.isSessionExpired,
        isNetworkError: mapped.isNetworkError,
        storageUploadSucceeded: true,
        orphanStoragePath: storagePath,
      );
    } on FormatException catch (error) {
      await _bestEffortCleanupOrphan(storagePath);
      throw StorageFailureException(
        error.message,
        storageUploadSucceeded: true,
        orphanStoragePath: storagePath,
      );
    } catch (error) {
      await _bestEffortCleanupOrphan(storagePath);
      final mapped = _mapGenericNetworkException(
        error,
        fallbackMessage:
            'Foto sudah terunggah namun gagal mencatat bukti penyerahan. Tekan Coba Lagi.',
      );
      throw StorageFailureException(
        mapped.message,
        isNetworkError: mapped.isNetworkError,
        storageUploadSucceeded: true,
        orphanStoragePath: storagePath,
      );
    }
  }

  /// Pembersihan terbaik untuk path baru yang baru saja diunggah apabila insert
  /// metadata gagal. Catatan: `001_init.sql` tidak menyediakan policy DELETE di
  /// `storage.objects`, sehingga penolakan RLS diabaikan dengan aman dan path
  /// orphan diteruskan lewat `orphanStoragePath` untuk retry/pembersihan.
  Future<void> _bestEffortCleanupOrphan(String newStoragePath) async {
    try {
      await _supabase.storage
          .from(StorageValidation.bucketName)
          .remove(<String>[newStoragePath]);
    } catch (_) {
      // Tidak menghapus bukti lama maupun menggagalkan penanganan error utama
      // ketika RLS menolak penghapusan di bucket privat.
    }
  }

  @override
  Future<SignedUrlResult> createSignedUrl(
    String storagePath, {
    int expiresInSeconds = StorageValidation.defaultSignedUrlExpirySeconds,
  }) async {
    final trimmedPath = storagePath.trim();
    if (trimmedPath.isEmpty) {
      throw const StorageFailureException(
        'Path foto bukti penyerahan tidak valid.',
        isValidationError: true,
      );
    }
    _requireCurrentUserId();

    try {
      final signedUrl = await _supabase.storage
          .from(StorageValidation.bucketName)
          .createSignedUrl(trimmedPath, expiresInSeconds)
          .timeout(_requestTimeout);

      if (signedUrl.trim().isEmpty) {
        throw const StorageFailureException(
          'Gagal membuat tautan foto bukti penyerahan.',
        );
      }

      return SignedUrlResult(
        url: signedUrl,
        expiresAt: DateTime.now().add(Duration(seconds: expiresInSeconds)),
      );
    } on StorageFailureException {
      rethrow;
    } on TimeoutException {
      throw const StorageFailureException(
        'Waktu koneksi habis saat memuat foto bukti penyerahan.',
        isNetworkError: true,
      );
    } on StorageException catch (error) {
      throw _mapStorageException(
        error,
        fallbackMessage: 'Foto tidak dapat dimuat. Silakan coba muat ulang.',
      );
    } catch (error) {
      throw _mapGenericNetworkException(
        error,
        fallbackMessage: 'Foto tidak dapat dimuat. Silakan coba muat ulang.',
      );
    }
  }

  bool _isDuplicateStorageObject(StorageException error) {
    final status = error.statusCode?.toString() ?? '';
    final msg = error.message.toLowerCase();
    return status == '409' ||
        msg.contains('already exists') ||
        msg.contains('duplicate');
  }

  StorageFailureException _mapStorageException(
    StorageException error, {
    required String fallbackMessage,
  }) {
    final status = error.statusCode?.toString() ?? '';
    final msg = error.message.toLowerCase();

    if (status == '401' || msg.contains('jwt') || msg.contains('expired')) {
      return const StorageFailureException(
        'Sesi login Anda telah kedaluwarsa. Silakan masuk kembali.',
        isSessionExpired: true,
      );
    }
    if (status == '403' ||
        msg.contains('row-level security') ||
        msg.contains('unauthorized') ||
        msg.contains('forbidden') ||
        msg.contains('permission')) {
      return const StorageFailureException(
        'Anda tidak memiliki izin untuk mengakses atau mengunggah bukti penyerahan ini.',
        isPermissionDenied: true,
      );
    }
    if (status == '413' || msg.contains('payload too large') || msg.contains('size')) {
      return const StorageFailureException(
        'Ukuran foto melebihi batas maksimal 5 MB.',
        isValidationError: true,
      );
    }
    if (msg.contains('mime') || msg.contains('content-type')) {
      return const StorageFailureException(
        'Format foto tidak didukung. Gunakan JPG, PNG, atau WebP.',
        isValidationError: true,
      );
    }
    if (msg.contains('network') || msg.contains('socket')) {
      return const StorageFailureException(
        'Pengunggahan bukti gagal. Periksa koneksi internet dan coba lagi.',
        isNetworkError: true,
      );
    }
    return StorageFailureException(fallbackMessage);
  }

  StorageFailureException _mapPostgrestException(PostgrestException error) {
    final code = error.code ?? '';
    final msg = error.message.toLowerCase();

    if (code == 'PGRST301' || msg.contains('jwt') || msg.contains('expired')) {
      return const StorageFailureException(
        'Sesi login Anda telah kedaluwarsa. Silakan masuk kembali.',
        isSessionExpired: true,
      );
    }
    if (code == '42501' ||
        msg.contains('row-level security') ||
        msg.contains('permission denied') ||
        msg.contains('only active petugas')) {
      return const StorageFailureException(
        'Anda tidak memiliki izin untuk mengakses bukti penyerahan ini.',
        isPermissionDenied: true,
      );
    }
    if (msg.contains('completed or rejected orders')) {
      return const StorageFailureException(
        'Bukti penyerahan tidak dapat diunggah pada pesanan yang sudah Selesai atau Ditolak.',
      );
    }
    if (code == '23505' || msg.contains('duplicate key')) {
      return const StorageFailureException(
        'Bukti penyerahan untuk pesanan ini sudah tercatat sebelumnya.',
      );
    }
    if (code == '22P02') {
      return const StorageFailureException(
        'Format ID pesanan tidak valid.',
        isValidationError: true,
      );
    }
    if (msg.contains('network') || msg.contains('socket')) {
      return const StorageFailureException(
        'Koneksi jaringan bermasalah. Periksa internet Anda dan coba lagi.',
        isNetworkError: true,
      );
    }
    return const StorageFailureException(
      'Gagal memproses data bukti penyerahan pada server.',
    );
  }

  StorageFailureException _mapGenericNetworkException(
    Object error, {
    required String fallbackMessage,
  }) {
    final msg = error.toString().toLowerCase();
    if (msg.contains('socket') ||
        msg.contains('network') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection') ||
        msg.contains('clientexception')) {
      return const StorageFailureException(
        'Pengunggahan bukti gagal. Periksa koneksi internet dan coba lagi.',
        isNetworkError: true,
      );
    }
    return StorageFailureException(fallbackMessage);
  }
}

