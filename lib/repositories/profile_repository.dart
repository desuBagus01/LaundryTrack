import 'package:laundry_track/models/user_profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Exception saat mengambil atau memvalidasi profil pengguna.
class ProfileFailureException implements Exception {
  const ProfileFailureException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kontrak repository profil pengguna dari tabel `public.profiles`.
abstract class ProfileRepository {
  /// Mengambil profil pengguna yang sedang login berdasarkan UID session aktif.
  Future<UserProfile?> fetchCurrentUserProfile();

  /// Memvalidasi status aktif profil pengguna.
  bool isAccountActive(UserProfile profile);
}

/// Implementasi [ProfileRepository] menggunakan `supabase_flutter`.
class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository({this._client});

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  @override
  Future<UserProfile?> fetchCurrentUserProfile() async {
    final currentUser =
        _supabase.auth.currentSession?.user ?? _supabase.auth.currentUser;
    if (currentUser == null) {
      return null;
    }

    try {
      final data = await _supabase
          .from('profiles')
          .select(
            'id, email, full_name, phone, role, is_active, created_at, updated_at',
          )
          .eq('id', currentUser.id)
          .maybeSingle();

      if (data == null) {
        return null;
      }

      return UserProfile.fromJson(data);
    } on FormatException catch (error) {
      throw ProfileFailureException(error.message);
    } on PostgrestException {
      throw const ProfileFailureException(
        'Gagal membaca data profil pengguna dari server.',
      );
    } catch (_) {
      throw const ProfileFailureException(
        'Tidak dapat memuat profil pengguna. Periksa koneksi jaringan Anda.',
      );
    }
  }

  @override
  bool isAccountActive(UserProfile profile) => profile.isActive;
}
