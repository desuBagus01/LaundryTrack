import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';

/// Status utama siklus autentikasi aplikasi.
enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  error,
}

/// Hasil akhir proses registrasi akun Customer.
enum SignUpOutcome {
  authenticated,
  requiresEmailConfirmation,
  failed,
}

/// Provider pusat untuk mengelola sesi autentikasi, profil aktif, validasi
/// status `is_active`, dan logout sesuai pola Screen → Provider → Repository.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required this._authRepository,
    required this._profileRepository,
    this.isBackendReady = true,
    this.backendInitError,
  });

  final AuthRepository _authRepository;
  final ProfileRepository _profileRepository;
  final bool isBackendReady;
  final String? backendInitError;

  StreamSubscription<AuthSessionEvent>? _authSubscription;
  Future<void>? _initializeFuture;

  AuthStatus _status = AuthStatus.initial;
  UserProfile? _profile;
  String? _errorMessage;
  String? _infoMessage;
  bool _isSubmitting = false;
  bool _isHandlingAuthAction = false;
  bool _isDisposed = false;

  AuthStatus get status => _status;
  UserProfile? get profile => _profile;
  UserRole? get currentRole => _profile?.role;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;
  bool get isSubmitting => _isSubmitting;

  bool get isLoading =>
      _status == AuthStatus.initial ||
      _status == AuthStatus.loading ||
      _isSubmitting;

  bool get isAuthenticated =>
      _status == AuthStatus.authenticated &&
      _profile != null &&
      _profile!.isActive;

  /// Memeriksa session awal dan mulai memantau perubahan auth state Supabase.
  Future<void> initialize() {
    if (_initializeFuture != null) {
      return _initializeFuture!;
    }
    _initializeFuture = _runInitialize();
    return _initializeFuture!;
  }

  /// Mengulang pemeriksaan session ketika terjadi error saat startup.
  Future<void> retryInitialize() {
    _initializeFuture = null;
    return initialize();
  }

  Future<void> _runInitialize() async {
    if (_isDisposed) return;

    if (!isBackendReady) {
      _profile = null;
      _status = AuthStatus.error;
      _errorMessage =
          backendInitError ??
          'Layanan autentikasi belum siap. Periksa konfigurasi aplikasi.';
      _safeNotifyListeners();
      return;
    }

    _status = AuthStatus.loading;
    _errorMessage = null;
    _safeNotifyListeners();

    _authSubscription ??= _authRepository.onAuthStateChange.listen(
      _handleAuthStateEvent,
      onError: (_) {
        if (_isDisposed || _isHandlingAuthAction) return;
        _setErrorState(
          'Terjadi gangguan saat memantau sesi login. Silakan masuk kembali.',
        );
      },
    );

    final sessionUser = _authRepository.currentUser;
    if (sessionUser == null) {
      _setUnauthenticatedState();
      return;
    }

    await _loadAndValidateCurrentProfile();
  }

  /// Melakukan login dengan email dan password serta memvalidasi profil aktif.
  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    if (_isDisposed || _isSubmitting) return false;
    if (!isBackendReady) {
      _setErrorState(
        backendInitError ??
            'Konfigurasi Supabase belum lengkap. Aplikasi tidak dapat login.',
      );
      return false;
    }

    _isSubmitting = true;
    _isHandlingAuthAction = true;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();

    try {
      await _authRepository.signInWithPassword(
        email: email,
        password: password,
      );
      return await _loadAndValidateCurrentProfile();
    } on AuthFailureException catch (error) {
      _setErrorState(error.message);
      return false;
    } catch (_) {
      _setErrorState('Gagal login. Silakan coba lagi.');
      return false;
    } finally {
      _isHandlingAuthAction = false;
      _isSubmitting = false;
      _safeNotifyListeners();
    }
  }

  /// Mendaftarkan akun baru khusus Customer.
  Future<SignUpOutcome> signUpCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async {
    if (_isDisposed || _isSubmitting) return SignUpOutcome.failed;
    if (!isBackendReady) {
      _setErrorState(
        backendInitError ??
            'Konfigurasi Supabase belum lengkap. Registrasi tidak dapat diproses.',
      );
      return SignUpOutcome.failed;
    }

    _isSubmitting = true;
    _isHandlingAuthAction = true;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();

    try {
      final result = await _authRepository.signUpCustomer(
        fullName: fullName,
        email: email,
        password: password,
      );

      if (!result.hasActiveSession) {
        _profile = null;
        _status = AuthStatus.unauthenticated;
        _infoMessage =
            'Registrasi berhasil. Silakan periksa email Anda untuk verifikasi sebelum login.';
        return SignUpOutcome.requiresEmailConfirmation;
      }

      final valid = await _loadAndValidateCurrentProfile();
      return valid ? SignUpOutcome.authenticated : SignUpOutcome.failed;
    } on AuthFailureException catch (error) {
      _setErrorState(error.message);
      return SignUpOutcome.failed;
    } catch (_) {
      _setErrorState('Registrasi gagal. Silakan coba lagi.');
      return SignUpOutcome.failed;
    } finally {
      _isHandlingAuthAction = false;
      _isSubmitting = false;
      _safeNotifyListeners();
    }
  }

  /// Keluar dari sesi aktif dan mengosongkan data profil.
  Future<void> signOut() async {
    if (_isDisposed || _isSubmitting) return;

    _isSubmitting = true;
    _isHandlingAuthAction = true;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();

    try {
      if (isBackendReady) {
        await _authRepository.signOut();
      }
      _setUnauthenticatedState();
    } on AuthFailureException catch (error) {
      _setErrorState(error.message);
    } catch (_) {
      _setErrorState('Gagal keluar dari aplikasi. Silakan coba lagi.');
    } finally {
      _isHandlingAuthAction = false;
      _isSubmitting = false;
      _safeNotifyListeners();
    }
  }

  void clearMessages() {
    if (_errorMessage == null && _infoMessage == null) return;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotifyListeners();
  }

  Future<bool> _loadAndValidateCurrentProfile() async {
    try {
      final loadedProfile = await _profileRepository.fetchCurrentUserProfile();
      if (_isDisposed) return false;

      if (loadedProfile == null) {
        await _forceSignOutSilently();
        _setErrorState(
          'Profil pengguna tidak ditemukan. Silakan hubungi Admin.',
        );
        return false;
      }

      if (!_profileRepository.isAccountActive(loadedProfile)) {
        await _forceSignOutSilently();
        _setErrorState(
          'Akun Anda sedang tidak aktif. Silakan hubungi Admin.',
        );
        return false;
      }

      _profile = loadedProfile;
      _status = AuthStatus.authenticated;
      _errorMessage = null;
      _safeNotifyListeners();
      return true;
    } on ProfileFailureException catch (error) {
      await _forceSignOutSilently();
      _setErrorState(error.message);
      return false;
    } catch (_) {
      await _forceSignOutSilently();
      _setErrorState('Gagal memuat profil pengguna. Silakan coba kembali.');
      return false;
    }
  }

  Future<void> _forceSignOutSilently() async {
    try {
      await _authRepository.signOut();
    } catch (_) {
      // Tetap lanjutkan reset state lokal meskipun signOut jaringan gagal.
    }
  }

  void _handleAuthStateEvent(AuthSessionEvent event) {
    if (_isDisposed || _isHandlingAuthAction) return;

    if (event.kind == AuthChangeKind.signedOut || event.user == null) {
      if (_status == AuthStatus.error && _profile == null) {
        return;
      }
      _setUnauthenticatedState();
      return;
    }

    if (event.kind == AuthChangeKind.signedIn ||
        event.kind == AuthChangeKind.tokenRefreshed ||
        event.kind == AuthChangeKind.userUpdated) {
      unawaited(_refreshSessionFromStream());
    }
  }

  Future<void> _refreshSessionFromStream() async {
    if (_isDisposed || _isHandlingAuthAction) return;
    _isHandlingAuthAction = true;
    try {
      await _loadAndValidateCurrentProfile();
    } finally {
      _isHandlingAuthAction = false;
    }
  }

  void _setUnauthenticatedState() {
    _profile = null;
    _errorMessage = null;
    _status = AuthStatus.unauthenticated;
    _safeNotifyListeners();
  }

  void _setErrorState(String message) {
    _profile = null;
    _errorMessage = message;
    _status = AuthStatus.error;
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
    unawaited(_authSubscription?.cancel());
    _authSubscription = null;
    super.dispose();
  }
}
