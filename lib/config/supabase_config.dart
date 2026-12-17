/// Konfigurasi runtime Supabase yang dibaca melalui `--dart-define`.
///
/// Dilarang keras menyimpan URL, anon/publishable key, maupun `service_role`
/// key secara langsung (hardcode) di dalam kode sumber.
class SupabaseConfig {
  const SupabaseConfig._();

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// URL proyek Supabase yang diberikan lewat `--dart-define=SUPABASE_URL=...`.
  static String get supabaseUrl => _envUrl.trim();

  /// Publishable/Anon key Supabase yang diberikan lewat
  /// `--dart-define=SUPABASE_ANON_KEY=...`.
  static String get supabaseAnonKey => _envAnonKey.trim();

  /// Bernilai `true` apabila kedua nilai konfigurasi tersedia dan tidak kosong.
  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Memvalidasi bahwa konfigurasi runtime Supabase telah diisi.
  static void validate() {
    final missingKeys = <String>[
      if (supabaseUrl.isEmpty) 'SUPABASE_URL',
      if (supabaseAnonKey.isEmpty) 'SUPABASE_ANON_KEY',
    ];

    if (missingKeys.isNotEmpty) {
      throw StateError(
        'Konfigurasi Supabase belum lengkap (${missingKeys.join(', ')} kosong). '
        'Jalankan aplikasi dengan --dart-define=SUPABASE_URL=... dan '
        '--dart-define=SUPABASE_ANON_KEY=...',
      );
    }
  }
}
