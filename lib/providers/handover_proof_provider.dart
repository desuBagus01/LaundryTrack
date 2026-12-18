import 'package:flutter/foundation.dart';
import 'package:laundry_track/models/handover_proof.dart';
import 'package:laundry_track/repositories/storage_repository.dart';

/// Provider untuk mengelola pemilihan foto bukti penyerahan (`image_picker`),
/// pengunggahan ke bucket privat `handover-proofs`, mekanisme coba lagi saat
/// gagal, penyimpanan metadata `handover_proofs`, serta Signed URL bagi
/// Customer dan Petugas sesuai pola Screen/Widget → Provider → Repository.
class HandoverProofProvider extends ChangeNotifier {
  HandoverProofProvider({required this._storageRepository});

  final StorageRepository _storageRepository;

  String? _activeOrderId;
  HandoverProof? _proof;
  PickedImageFile? _selectedImage;
  String? _signedUrl;
  DateTime? _signedUrlExpiresAt;
  String? _pendingRetryPath;
  String? _lastOrphanStoragePath;

  bool _isLoading = false;
  bool _isLoadingSignedUrl = false;
  bool _isPicking = false;
  bool _isUploading = false;
  bool _canRetry = false;
  bool _hasLoaded = false;

  bool _isCameraPermissionDenied = false;
  bool _isCameraPermissionDeniedForever = false;
  bool _isPermissionDenied = false;
  bool _hasAttemptedExpiredRefresh = false;

  String? _errorMessage;
  String? _successMessage;
  int _loadRequestToken = 0;
  bool _isDisposed = false;

  String? get activeOrderId => _activeOrderId;
  HandoverProof? get proof => _proof;
  PickedImageFile? get selectedImage => _selectedImage;
  String? get signedUrl => _signedUrl;
  DateTime? get signedUrlExpiresAt => _signedUrlExpiresAt;
  String? get pendingRetryPath => _pendingRetryPath;
  String? get lastOrphanStoragePath => _lastOrphanStoragePath;

  bool get isLoading => _isLoading;
  bool get isLoadingSignedUrl => _isLoadingSignedUrl;
  bool get isPicking => _isPicking;
  bool get isUploading => _isUploading;
  bool get canRetry => _canRetry && _selectedImage != null;
  bool get hasLoaded => _hasLoaded;

  bool get isCameraPermissionDenied => _isCameraPermissionDenied;
  bool get isCameraPermissionDeniedForever => _isCameraPermissionDeniedForever;
  bool get isPermissionDenied => _isPermissionDenied;

  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  bool get hasError => _errorMessage != null;
  bool get hasSuccess => _successMessage != null;

  /// Bernilai `true` hanya apabila metadata bukti penyerahan benar-benar
  /// tercatat di `public.handover_proofs`. Foto preview lokal (`_selectedImage`)
  /// tidak pernah dianggap sebagai bukti tersimpan.
  bool get hasStoredProof => _proof != null;

  bool get hasSelectedPreview => _selectedImage != null;

  bool get isSignedUrlExpired {
    final expiresAt = _signedUrlExpiresAt;
    if (_signedUrl == null || expiresAt == null) return true;
    return DateTime.now().isAfter(expiresAt);
  }

  /// Memuat metadata bukti penyerahan untuk [orderId] dan (bila tersedia dan
  /// [loadSignedUrl] bernilai `true`) menghasilkan Signed URL sementara.
  Future<bool> loadHandoverProof(
    String orderId, {
    bool loadSignedUrl = true,
  }) async {
    if (_isDisposed) return false;

    final trimmedOrderId = orderId.trim();
    final requestToken = ++_loadRequestToken;

    if (_activeOrderId != trimmedOrderId) {
      _resetForOrderSwitch(trimmedOrderId);
    }

    if (trimmedOrderId.isEmpty) {
      _isLoading = false;
      _hasLoaded = true;
      _errorMessage = 'ID pesanan tidak valid.';
      _safeNotifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _isPermissionDenied = false;
    _safeNotifyListeners();

    try {
      final fetched = await _storageRepository.fetchHandoverProof(
        trimmedOrderId,
      );
      if (_isDisposed || requestToken != _loadRequestToken) return false;

      _proof = fetched;
      _hasLoaded = true;

      if (fetched == null) {
        _signedUrl = null;
        _signedUrlExpiresAt = null;
        return true;
      }

      if (loadSignedUrl) {
        await this.loadSignedUrl(trimmedOrderId, forceRefresh: true);
      }
      return true;
    } on StorageFailureException catch (error) {
      if (_isDisposed || requestToken != _loadRequestToken) return false;
      _isPermissionDenied = error.isPermissionDenied;
      _errorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed || requestToken != _loadRequestToken) return false;
      _errorMessage = 'Gagal memuat bukti penyerahan. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed && requestToken == _loadRequestToken) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Mengambil foto bukti penyerahan menggunakan kamera perangkat.
  Future<bool> pickImageFromCamera() =>
      _pickImage(_storageRepository.pickImageFromCamera);

  /// Memilih foto bukti penyerahan dari galeri perangkat.
  Future<bool> pickImageFromGallery() =>
      _pickImage(_storageRepository.pickImageFromGallery);

  /// Memulihkan gambar yang sempat diambil apabila Android menghentikan
  /// `MainActivity` saat kamera eksternal dibuka.
  Future<bool> recoverLostImageIfAny() async {
    if (_isDisposed || _isPicking || _isUploading) return false;

    final lost = await _storageRepository.retrieveLostImage();
    if (_isDisposed || lost == null) return false;

    return _applyPickResult(lost);
  }

  Future<bool> _pickImage(Future<ImagePickResult> Function() pickerFn) async {
    if (_isDisposed || _isPicking || _isUploading) return false;

    _isPicking = true;
    _errorMessage = null;
    _successMessage = null;
    _isCameraPermissionDenied = false;
    _isCameraPermissionDeniedForever = false;
    _safeNotifyListeners();

    try {
      final result = await pickerFn();
      if (_isDisposed) return false;
      return _applyPickResult(result);
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage = 'Gagal memilih foto bukti penyerahan. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isPicking = false;
        _safeNotifyListeners();
      }
    }
  }

  bool _applyPickResult(ImagePickResult result) {
    switch (result.status) {
      case ImagePickStatus.picked:
        final image = result.image;
        if (image == null) {
          _errorMessage = 'Foto tidak terbaca. Silakan pilih foto kembali.';
          return false;
        }
        try {
          StorageValidation.validateImageOrThrow(image);
        } on StorageFailureException catch (error) {
          _errorMessage = error.message;
          return false;
        }

        _selectedImage = image;
        _pendingRetryPath = null;
        _lastOrphanStoragePath = null;
        _canRetry = false;
        _errorMessage = null;
        _successMessage =
            'Foto berhasil dipilih. Silakan unggah bukti penyerahan.';
        return true;

      case ImagePickStatus.cancelled:
        return false;

      case ImagePickStatus.cameraPermissionDenied:
        _isCameraPermissionDenied = true;
        _isCameraPermissionDeniedForever = false;
        _errorMessage =
            result.message ??
            'Izin kamera diperlukan untuk mengambil foto bukti penyerahan.';
        return false;

      case ImagePickStatus.cameraPermissionDeniedForever:
        _isCameraPermissionDenied = true;
        _isCameraPermissionDeniedForever = true;
        _errorMessage =
            result.message ??
            'Izin kamera ditolak permanen. Aktifkan izin kamera pada pengaturan perangkat, atau pilih foto dari galeri.';
        return false;

      case ImagePickStatus.noCameraAvailable:
        _errorMessage =
            result.message ??
            'Kamera tidak tersedia pada perangkat ini. Silakan pilih foto dari galeri.';
        return false;

      case ImagePickStatus.error:
        _errorMessage =
            result.message ??
            'Tidak dapat mengambil foto. Silakan coba lagi atau pilih foto dari galeri.';
        return false;
    }
  }

  /// Mengunggah foto terpilih ke bucket privat `handover-proofs` dan menyimpan
  /// metadata `public.handover_proofs` hanya setelah upload Storage berhasil.
  Future<bool> uploadHandoverProof(String orderId) async {
    if (_isDisposed || _isUploading) return false;

    final trimmedOrderId = orderId.trim();
    if (trimmedOrderId.isEmpty) {
      _setError('ID pesanan tidak valid.');
      return false;
    }

    if (_proof != null && _proof!.orderId == trimmedOrderId) {
      _setError('Bukti penyerahan untuk pesanan ini sudah tersimpan.');
      return false;
    }

    final image = _selectedImage;
    if (image == null) {
      _canRetry = false;
      _setError('Pilih foto bukti penyerahan terlebih dahulu.');
      return false;
    }

    late final String normalizedMime;
    try {
      normalizedMime = StorageValidation.validateImageOrThrow(image);
    } on StorageFailureException catch (error) {
      _canRetry = false;
      _setError(error.message);
      return false;
    }

    final requestToken = _loadRequestToken;
    _activeOrderId = trimmedOrderId;
    _pendingRetryPath ??= _storageRepository.buildStoragePath(
      orderId: trimmedOrderId,
      mimeType: normalizedMime,
    );

    _isUploading = true;
    _errorMessage = null;
    _successMessage = null;
    _isPermissionDenied = false;
    _safeNotifyListeners();

    try {
      final savedProof = await _storageRepository.uploadHandoverProof(
        orderId: trimmedOrderId,
        image: image,
        targetStoragePath: _pendingRetryPath,
      );
      if (_isDisposed || requestToken != _loadRequestToken) return false;

      _proof = savedProof;
      _hasLoaded = true;
      _selectedImage = null;
      _pendingRetryPath = null;
      _lastOrphanStoragePath = null;
      _canRetry = false;
      _errorMessage = null;
      _successMessage = 'Foto berhasil diunggah dan tersimpan.';

      await loadSignedUrl(trimmedOrderId, forceRefresh: true);
      return true;
    } on StorageFailureException catch (error) {
      if (_isDisposed || requestToken != _loadRequestToken) return false;
      _isPermissionDenied = error.isPermissionDenied;
      if (error.orphanStoragePath != null) {
        _lastOrphanStoragePath = error.orphanStoragePath;
      }
      // Pertahankan `_selectedImage` dan `_pendingRetryPath` agar Petugas
      // dapat menekan Coba Lagi tanpa menggandakan file atau metadata.
      _canRetry = _selectedImage != null && !error.isValidationError;
      _errorMessage = error.message;
      _successMessage = null;
      return false;
    } catch (_) {
      if (_isDisposed || requestToken != _loadRequestToken) return false;
      _canRetry = _selectedImage != null;
      _errorMessage =
          'Pengunggahan bukti gagal. Periksa koneksi internet dan coba lagi.';
      _successMessage = null;
      return false;
    } finally {
      if (!_isDisposed && requestToken == _loadRequestToken) {
        _isUploading = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Mengulangi proses upload menggunakan foto dan path konsisten yang sama
  /// apabila percobaan sebelumnya gagal.
  Future<bool> retryUpload(String orderId) async {
    if (_isDisposed || _isUploading) return false;
    if (_selectedImage == null) {
      _canRetry = false;
      _setError(
        'File foto sementara sudah tidak tersedia. Silakan pilih foto kembali.',
      );
      return false;
    }
    return uploadHandoverProof(orderId);
  }

  /// Menghasilkan atau menyegarkan Signed URL dari bucket privat
  /// `handover-proofs` setelah metadata bukti tersedia.
  Future<String?> loadSignedUrl(
    String orderId, {
    bool forceRefresh = false,
  }) async {
    if (_isDisposed || _isLoadingSignedUrl) return _signedUrl;

    final trimmedOrderId = orderId.trim();
    if (_proof == null || _proof!.orderId != trimmedOrderId) {
      final loaded = await loadHandoverProof(trimmedOrderId, loadSignedUrl: false);
      if (!loaded || _isDisposed || _proof == null) {
        return null;
      }
    }

    if (!forceRefresh && _signedUrl != null && !isSignedUrlExpired) {
      return _signedUrl;
    }

    _isLoadingSignedUrl = true;
    _errorMessage = null;
    _isPermissionDenied = false;
    _safeNotifyListeners();

    try {
      final result = await _storageRepository.createSignedUrl(
        _proof!.storagePath,
      );
      if (_isDisposed) return null;

      _signedUrl = result.url;
      _signedUrlExpiresAt = result.expiresAt;
      if (!result.isExpired) {
        _hasAttemptedExpiredRefresh = false;
      }
      _errorMessage = null;
      return _signedUrl;
    } on StorageFailureException catch (error) {
      if (_isDisposed) return null;
      _isPermissionDenied = error.isPermissionDenied;
      _signedUrl = null;
      _signedUrlExpiresAt = null;
      _errorMessage = error.message;
      return null;
    } catch (_) {
      if (_isDisposed) return null;
      _signedUrl = null;
      _signedUrlExpiresAt = null;
      _errorMessage = 'Foto tidak dapat dimuat. Silakan coba muat ulang.';
      return null;
    } finally {
      if (!_isDisposed) {
        _isLoadingSignedUrl = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Menangani kegagalan pemuatan gambar (misalnya Signed URL kedaluwarsa)
  /// dengan membuat Signed URL baru apabila sebelumnya sudah kedaluwarsa atau
  /// memberi pesan agar Customer dapat memuat ulang.
  Future<void> handleImageLoadError(String orderId) async {
    if (_isDisposed) return;

    if (isSignedUrlExpired && !_hasAttemptedExpiredRefresh) {
      _hasAttemptedExpiredRefresh = true;
      await loadSignedUrl(orderId, forceRefresh: true);
      return;
    }

    _errorMessage = 'Foto tidak dapat dimuat. Silakan coba muat ulang.';
    _safeNotifyListeners();
  }

  /// Membersihkan preview foto lokal tanpa menghapus metadata atau bukti yang
  /// sudah tersimpan di database.
  void clearSelectedImage() {
    if (_isDisposed || _isUploading) return;
    _selectedImage = null;
    _pendingRetryPath = null;
    _lastOrphanStoragePath = null;
    _canRetry = false;
    _successMessage = null;
    _errorMessage = null;
    _safeNotifyListeners();
  }

  void clearMessages() {
    if (_isDisposed ||
        (_errorMessage == null &&
            _successMessage == null &&
            !_isCameraPermissionDenied)) {
      return;
    }
    _errorMessage = null;
    _successMessage = null;
    _isCameraPermissionDenied = false;
    _isCameraPermissionDeniedForever = false;
    _safeNotifyListeners();
  }

  void reset() {
    if (_isDisposed) return;
    _loadRequestToken++;
    _activeOrderId = null;
    _proof = null;
    _selectedImage = null;
    _signedUrl = null;
    _signedUrlExpiresAt = null;
    _pendingRetryPath = null;
    _lastOrphanStoragePath = null;
    _isLoading = false;
    _isLoadingSignedUrl = false;
    _isPicking = false;
    _isUploading = false;
    _canRetry = false;
    _hasLoaded = false;
    _isCameraPermissionDenied = false;
    _isCameraPermissionDeniedForever = false;
    _isPermissionDenied = false;
    _hasAttemptedExpiredRefresh = false;
    _errorMessage = null;
    _successMessage = null;
    _safeNotifyListeners();
  }

  void _resetForOrderSwitch(String nextOrderId) {
    _activeOrderId = nextOrderId;
    _proof = null;
    _selectedImage = null;
    _signedUrl = null;
    _signedUrlExpiresAt = null;
    _pendingRetryPath = null;
    _lastOrphanStoragePath = null;
    _canRetry = false;
    _hasLoaded = false;
    _isCameraPermissionDenied = false;
    _isCameraPermissionDeniedForever = false;
    _isPermissionDenied = false;
    _hasAttemptedExpiredRefresh = false;
    _errorMessage = null;
    _successMessage = null;
  }

  void _setError(String message) {
    if (_isDisposed) return;
    _successMessage = null;
    _errorMessage = message;
    _safeNotifyListeners();
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

