import 'dart:convert';

import 'package:laundry_track/models/user_profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Exception saat mengelola data akun pengguna oleh Admin.
class UserManagementFailureException implements Exception {
  const UserManagementFailureException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kontrak repository pengelolaan akun Customer dan Petugas untuk Admin
/// sesuai pola arsitektur Screen → Provider → Repository → Supabase.
abstract class UserManagementRepository {
  /// Mengambil daftar seluruh akun Customer dan Petugas (tidak termasuk Admin).
  Future<List<UserProfile>> fetchManagedUsers();

  /// Mengambil detail satu akun Customer atau Petugas berdasarkan [userId].
  Future<UserProfile?> fetchUserById(String userId);

  /// Membuat akun Petugas baru melalui Supabase Edge Function `admin-create-user`.
  Future<UserProfile> createPetugasAccount({
    required String fullName,
    required String email,
    String? phone,
    required String password,
  });

  /// Memperbarui nama lengkap, nomor telepon, dan role (`customer`/`petugas`).
  Future<UserProfile> updateUserProfile({
    required String userId,
    required String fullName,
    String? phone,
    required UserRole role,
  });

  /// Mengaktifkan atau menonaktifkan akun Customer/Petugas (`is_active`).
  Future<UserProfile> setUserActiveStatus({
    required String userId,
    required bool isActive,
  });
}

/// Implementasi [UserManagementRepository] menggunakan `supabase_flutter`.
class SupabaseUserManagementRepository implements UserManagementRepository {
  SupabaseUserManagementRepository({this._client});

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const String _selectColumns =
      'id, email, full_name, phone, role, is_active, created_at, updated_at';

  static const List<String> _managedRoles = <String>['customer', 'petugas'];

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _phoneRegex = RegExp(r'^[0-9+\-\s()]{8,20}$');

  @override
  Future<List<UserProfile>> fetchManagedUsers() {
    return _execute(
      () async {
        final rows = await _supabase
            .from('profiles')
            .select(_selectColumns)
            .inFilter('role', _managedRoles)
            .order('full_name', ascending: true);

        return rows
            .map(
              (row) => UserProfile.fromJson(
                Map<String, dynamic>.from(row as Map),
              ),
            )
            .where((user) => user.role != UserRole.admin)
            .toList();
      },
      fallbackMessage:
          'Tidak dapat memuat daftar pengguna. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<UserProfile?> fetchUserById(String userId) {
    final trimmedId = userId.trim();
    if (trimmedId.isEmpty) {
      throw const UserManagementFailureException('ID pengguna tidak valid.');
    }

    return _execute(
      () async {
        final data = await _supabase
            .from('profiles')
            .select(_selectColumns)
            .eq('id', trimmedId)
            .inFilter('role', _managedRoles)
            .maybeSingle();

        if (data == null) {
          return null;
        }
        return UserProfile.fromJson(data);
      },
      fallbackMessage:
          'Tidak dapat memuat detail pengguna. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<UserProfile> createPetugasAccount({
    required String fullName,
    required String email,
    String? phone,
    required String password,
  }) {
    final normalizedName = fullName.trim();
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedPhone = _normalizeOptionalPhone(phone);

    if (normalizedName.length < 2) {
      throw const UserManagementFailureException(
        'Nama lengkap wajib diisi minimal 2 karakter.',
      );
    }
    if (normalizedEmail.isEmpty || !_emailRegex.hasMatch(normalizedEmail)) {
      throw const UserManagementFailureException('Format email tidak valid.');
    }
    if (password.trim().isEmpty || password.length < 6) {
      throw const UserManagementFailureException(
        'Password minimal 6 karakter dan tidak boleh hanya berisi spasi.',
      );
    }
    if (normalizedPhone != null && !_phoneRegex.hasMatch(normalizedPhone)) {
      throw const UserManagementFailureException(
        'Format nomor telepon tidak valid.',
      );
    }

    return _execute(
      () async {
        final response = await _supabase.functions.invoke(
          'admin-create-user',
          body: <String, dynamic>{
            'full_name': normalizedName,
            'email': normalizedEmail,
            'phone': normalizedPhone,
            'password': password,
          },
        );

        final parsedBody = _parseFunctionResponseData(response.data);
        if (response.status >= 400) {
          throw UserManagementFailureException(
            _mapFunctionStatusMessage(
              status: response.status,
              serverMessage: _extractErrorMessage(parsedBody),
            ),
          );
        }

        final userJson = parsedBody?['user'];
        if (userJson is! Map) {
          throw const UserManagementFailureException(
            'Respons pembuatan akun Petugas dari server tidak valid.',
          );
        }

        final createdUser = UserProfile.fromJson(
          Map<String, dynamic>.from(userJson),
        );
        if (createdUser.role != UserRole.petugas) {
          throw const UserManagementFailureException(
            'Role akun yang dibuat bukan Petugas.',
          );
        }
        return createdUser;
      },
      fallbackMessage:
          'Gagal membuat akun Petugas. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<UserProfile> updateUserProfile({
    required String userId,
    required String fullName,
    String? phone,
    required UserRole role,
  }) {
    final trimmedId = userId.trim();
    final normalizedName = fullName.trim();
    final normalizedPhone = _normalizeOptionalPhone(phone);

    if (trimmedId.isEmpty) {
      throw const UserManagementFailureException('ID pengguna tidak valid.');
    }
    if (normalizedName.length < 2) {
      throw const UserManagementFailureException(
        'Nama lengkap wajib diisi minimal 2 karakter.',
      );
    }
    if (normalizedPhone != null && !_phoneRegex.hasMatch(normalizedPhone)) {
      throw const UserManagementFailureException(
        'Format nomor telepon tidak valid.',
      );
    }
    if (role == UserRole.admin) {
      throw const UserManagementFailureException(
        'Role Admin tidak dapat diberikan melalui menu pengelolaan pengguna.',
      );
    }

    return _execute(
      () async {
        final data = await _supabase
            .from('profiles')
            .update(<String, dynamic>{
              'full_name': normalizedName,
              'phone': normalizedPhone,
              'role': role.value,
            })
            .eq('id', trimmedId)
            .inFilter('role', _managedRoles)
            .select(_selectColumns)
            .maybeSingle();

        if (data == null) {
          throw const UserManagementFailureException(
            'Akun pengguna tidak ditemukan atau akun Admin tidak dapat diubah.',
          );
        }

        return UserProfile.fromJson(data);
      },
      fallbackMessage:
          'Gagal memperbarui data pengguna. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<UserProfile> setUserActiveStatus({
    required String userId,
    required bool isActive,
  }) {
    final trimmedId = userId.trim();
    if (trimmedId.isEmpty) {
      throw const UserManagementFailureException('ID pengguna tidak valid.');
    }

    final currentAuthUserId =
        _supabase.auth.currentSession?.user.id ?? _supabase.auth.currentUser?.id;
    if (currentAuthUserId != null &&
        currentAuthUserId == trimmedId &&
        !isActive) {
      throw const UserManagementFailureException(
        'Anda tidak dapat menonaktifkan akun Admin yang sedang digunakan.',
      );
    }

    return _execute(
      () async {
        final data = await _supabase
            .from('profiles')
            .update(<String, dynamic>{'is_active': isActive})
            .eq('id', trimmedId)
            .inFilter('role', _managedRoles)
            .select(_selectColumns)
            .maybeSingle();

        if (data == null) {
          throw const UserManagementFailureException(
            'Akun pengguna tidak ditemukan atau akun Admin tidak dapat diubah.',
          );
        }

        return UserProfile.fromJson(data);
      },
      fallbackMessage:
          'Gagal mengubah status akun pengguna. Periksa koneksi jaringan Anda.',
    );
  }

  Future<T> _execute<T>(
    Future<T> Function() action, {
    required String fallbackMessage,
  }) async {
    try {
      return await action();
    } on UserManagementFailureException {
      rethrow;
    } on FunctionException catch (error) {
      throw UserManagementFailureException(_mapFunctionException(error));
    } on FormatException catch (error) {
      throw UserManagementFailureException(error.message);
    } on PostgrestException catch (error) {
      throw UserManagementFailureException(_mapPostgrestError(error));
    } catch (_) {
      throw UserManagementFailureException(fallbackMessage);
    }
  }

  String? _normalizeOptionalPhone(String? rawPhone) {
    final trimmed = rawPhone?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  Map<String, dynamic>? _parseFunctionResponseData(dynamic data) {
    if (data is Map<String, dynamic>) {
      return data;
    }
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    if (data is String && data.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  String? _extractErrorMessage(Map<String, dynamic>? body) {
    final error = body?['error'];
    if (error is String && error.trim().isNotEmpty) {
      return error.trim();
    }
    return null;
  }

  String _mapFunctionException(FunctionException error) {
    final parsedDetails = _parseFunctionResponseData(error.details);
    final serverMessage = _extractErrorMessage(parsedDetails);
    return _mapFunctionStatusMessage(
      status: error.status,
      serverMessage: serverMessage,
    );
  }

  String _mapFunctionStatusMessage({
    required int status,
    String? serverMessage,
  }) {
    if (serverMessage != null && serverMessage.isNotEmpty) {
      return serverMessage;
    }

    switch (status) {
      case 400:
        return 'Data akun Petugas tidak valid. Periksa kembali input Anda.';
      case 401:
        return 'Sesi login Anda tidak valid atau telah berakhir. Silakan masuk kembali.';
      case 403:
        return 'Akses ditolak. Hanya Admin aktif yang dapat membuat akun Petugas.';
      case 409:
        return 'Email sudah terdaftar. Gunakan alamat email lain.';
      default:
        return 'Terjadi kesalahan pada server saat memproses akun Petugas.';
    }
  }

  String _mapPostgrestError(PostgrestException error) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();

    if (code == '42501' ||
        message.contains('row-level security') ||
        message.contains('permission denied')) {
      return 'Anda tidak memiliki izin untuk mengelola akun pengguna.';
    }
    if (message.contains('demote or deactivate')) {
      return 'Anda tidak dapat menurunkan role atau menonaktifkan akun sendiri.';
    }
    if (code == 'PGRST116') {
      return 'Data akun pengguna tidak ditemukan atau akses ditolak.';
    }
    if (code == '23514' || message.contains('check constraint')) {
      return 'Data pengguna tidak memenuhi ketentuan validasi sistem.';
    }
    if (message.contains('network') || message.contains('socket')) {
      return 'Koneksi jaringan bermasalah. Periksa internet Anda dan coba lagi.';
    }
    return 'Gagal memproses data akun pengguna pada server.';
  }
}
