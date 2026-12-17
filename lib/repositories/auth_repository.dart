import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Ringkasan informasi pengguna terautentikasi dari Supabase Auth tanpa
/// membocorkan tipe SDK ke layer Screen.
class AuthSessionUser {
  const AuthSessionUser({
    required this.id,
    this.email,
  });

  final String id;
  final String? email;
}

/// Jenis perubahan status autentikasi yang dipantau oleh `AuthProvider`.
enum AuthChangeKind {
  signedIn,
  signedOut,
  tokenRefreshed,
  userUpdated,
  other,
}

/// Event perubahan sesi autentikasi.
class AuthSessionEvent {
  const AuthSessionEvent({
    required this.kind,
    this.user,
  });

  final AuthChangeKind kind;
  final AuthSessionUser? user;
}

/// Hasil registrasi akun Customer baru.
class SignUpResult {
  const SignUpResult({
    this.user,
    required this.hasActiveSession,
  });

  final AuthSessionUser? user;

  /// Bernilai `true` hanya apabila backend langsung memberikan session aktif.
  /// Jika verifikasi email diaktifkan, nilai ini `false`.
  final bool hasActiveSession;
}

/// Exception autentikasi dengan pesan ramah pengguna tanpa detail sensitif.
class AuthFailureException implements Exception {
  const AuthFailureException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kontrak repository autentikasi untuk memisahkan logika Supabase Auth dari
/// Provider dan memudahkan pengujian unit.
abstract class AuthRepository {
  AuthSessionUser? get currentUser;

  Stream<AuthSessionEvent> get onAuthStateChange;

  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  });

  Future<SignUpResult> signUpCustomer({
    required String fullName,
    required String email,
    required String password,
  });

  Future<void> signOut();
}

/// Implementasi [AuthRepository] menggunakan `supabase_flutter`.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({this._client});

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  AuthSessionUser? get currentUser {
    final session = _supabase.auth.currentSession;
    final user = session?.user ?? _supabase.auth.currentUser;
    if (user == null) return null;
    return AuthSessionUser(id: user.id, email: user.email);
  }

  @override
  Stream<AuthSessionEvent> get onAuthStateChange {
    return _supabase.auth.onAuthStateChange.map((authState) {
      final user = authState.session?.user;
      return AuthSessionEvent(
        kind: _mapChangeEvent(authState.event),
        user: user != null
            ? AuthSessionUser(id: user.id, email: user.email)
            : null,
      );
    });
  }

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user ?? response.session?.user;
      if (user == null || response.session == null) {
        throw const AuthFailureException(
          'Gagal masuk ke akun. Silakan coba beberapa saat lagi.',
        );
      }
      return AuthSessionUser(id: user.id, email: user.email);
    } on AuthException catch (error) {
      throw AuthFailureException(_mapAuthErrorMessage(error));
    } on AuthFailureException {
      rethrow;
    } catch (_) {
      throw const AuthFailureException(
        'Tidak dapat terhubung ke layanan autentikasi. Periksa koneksi jaringan Anda.',
      );
    }
  }

  @override
  Future<SignUpResult> signUpCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async {
    try {
      // Role tidak pernah dikirim dari aplikasi. Trigger `handle_new_user()` di
      // Supabase selalu menetapkan role awal sebagai `customer`.
      final response = await _supabase.auth.signUp(
        email: email.trim(),
        password: password,
        data: <String, dynamic>{
          'full_name': fullName.trim(),
        },
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailureException(
          'Registrasi tidak dapat diproses. Silakan coba lagi.',
        );
      }

      return SignUpResult(
        user: AuthSessionUser(id: user.id, email: user.email),
        hasActiveSession: response.session != null,
      );
    } on AuthException catch (error) {
      throw AuthFailureException(_mapAuthErrorMessage(error));
    } on AuthFailureException {
      rethrow;
    } catch (_) {
      throw const AuthFailureException(
        'Tidak dapat terhubung ke layanan registrasi. Periksa koneksi jaringan Anda.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _supabase.auth.signOut();
    } on AuthException catch (error) {
      throw AuthFailureException(_mapAuthErrorMessage(error));
    } catch (_) {
      throw const AuthFailureException(
        'Gagal keluar dari sesi. Silakan coba lagi.',
      );
    }
  }

  AuthChangeKind _mapChangeEvent(AuthChangeEvent event) {
    switch (event) {
      case AuthChangeEvent.signedIn:
        return AuthChangeKind.signedIn;
      case AuthChangeEvent.signedOut:
        return AuthChangeKind.signedOut;
      case AuthChangeEvent.tokenRefreshed:
        return AuthChangeKind.tokenRefreshed;
      case AuthChangeEvent.userUpdated:
        return AuthChangeKind.userUpdated;
      default:
        return AuthChangeKind.other;
    }
  }

  String _mapAuthErrorMessage(AuthException error) {
    final msg = error.message.toLowerCase();
    if (msg.contains('invalid login credentials') ||
        msg.contains('invalid credentials')) {
      return 'Email atau password tidak sesuai.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Email Anda belum diverifikasi. Silakan cek kotak masuk email terlebih dahulu.';
    }
    if (msg.contains('user already registered') ||
        msg.contains('already been registered')) {
      return 'Email sudah terdaftar. Silakan masuk dengan akun tersebut.';
    }
    if (msg.contains('password') && msg.contains('least')) {
      return 'Password terlalu pendek. Gunakan minimal 6 karakter.';
    }
    if (msg.contains('rate limit') || msg.contains('too many requests')) {
      return 'Terlalu banyak percobaan. Tunggu beberapa saat sebelum mencoba lagi.';
    }
    if (msg.contains('network') || msg.contains('socket')) {
      return 'Koneksi jaringan bermasalah. Periksa internet Anda dan coba lagi.';
    }
    return 'Proses autentikasi gagal. Periksa kembali data Anda dan coba lagi.';
  }
}
