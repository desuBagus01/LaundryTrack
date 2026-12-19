import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Konfigurasi runtime Supabase yang dibaca melalui `--dart-define` atau
/// berkas aset `.env` lokal di root proyek.
///
/// Dilarang keras menyimpan URL, anon/publishable key, maupun `service_role`
/// key secara langsung (hardcode) di dalam kode sumber.
class SupabaseConfig {
  const SupabaseConfig._();

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String _envPublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Lokasi default aset `.env` yang didaftarkan pada `pubspec.yaml`.
  static const String defaultEnvAssetPath = '.env';

  static String _loadedUrl = '';
  static String _loadedKey = '';

  /// URL proyek Supabase dari `--dart-define=SUPABASE_URL=...` atau berkas `.env`.
  static String get supabaseUrl {
    final compileTimeUrl = _envUrl.trim();
    if (compileTimeUrl.isNotEmpty) {
      return compileTimeUrl;
    }
    return _loadedUrl.trim();
  }

  /// Publishable/Anon key Supabase dari `--dart-define` (`SUPABASE_ANON_KEY`
  /// atau `SUPABASE_PUBLISHABLE_KEY`) maupun berkas `.env`.
  static String get supabaseAnonKey {
    final compileTimeAnonKey = _envAnonKey.trim();
    if (compileTimeAnonKey.isNotEmpty) {
      return compileTimeAnonKey;
    }
    final compileTimePublishableKey = _envPublishableKey.trim();
    if (compileTimePublishableKey.isNotEmpty) {
      return compileTimePublishableKey;
    }
    return _loadedKey.trim();
  }

  /// Alias untuk publishable key agar kompatibel dengan penamaan `.env` baru.
  static String get supabasePublishableKey => supabaseAnonKey;

  /// Bernilai `true` apabila kedua nilai konfigurasi tersedia dan tidak kosong.
  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Memuat konfigurasi Supabase dari berkas aset `.env` lokal apabila
  /// `--dart-define` tidak diberikan saat build/run.
  ///
  /// Bila berkas `.env` kosong atau tidak tersedia, method ini tidak melempar
  /// exception secara langsung agar validasi terpusat pada [validate].
  static Future<void> load({
    AssetBundle? bundle,
    String assetPath = defaultEnvAssetPath,
  }) async {
    final targetBundle = bundle ?? rootBundle;
    var loadedUrl = '';
    var loadedKey = '';

    try {
      final content = await targetBundle.loadString(assetPath);
      final parsed = parseEnv(content);
      loadedUrl = parsed['SUPABASE_URL']?.trim() ?? '';
      final publishableKey = parsed['SUPABASE_PUBLISHABLE_KEY']?.trim() ?? '';
      final anonKey = parsed['SUPABASE_ANON_KEY']?.trim() ?? '';
      loadedKey = publishableKey.isNotEmpty ? publishableKey : anonKey;
    } catch (_) {
      // Abaikan jika berkas `.env` tidak tersedia agar error validasi ditangani `validate()`.
    }

    _loadedUrl = loadedUrl;
    _loadedKey = loadedKey;
  }

  /// Mem-parsing isi teks `.env` menjadi map key-value sederhana.
  @visibleForTesting
  static Map<String, String> parseEnv(String content) {
    final result = <String, String>{};
    for (final rawLine in content.split(RegExp(r'\r?\n'))) {
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) {
        continue;
      }

      final line = trimmed.startsWith('export ')
          ? trimmed.substring('export '.length).trimLeft()
          : trimmed;
      final separatorIndex = line.indexOf('=');
      if (separatorIndex <= 0) {
        continue;
      }

      final key = line.substring(0, separatorIndex).trim();
      var value = line.substring(separatorIndex + 1).trim();
      if (value.length >= 2 &&
          ((value.startsWith('"') && value.endsWith('"')) ||
              (value.startsWith("'") && value.endsWith("'")))) {
        value = value.substring(1, value.length - 1);
      }
      if (key.isNotEmpty) {
        result[key] = value;
      }
    }
    return result;
  }

  /// Mengosongkan state hasil pembacaan aset `.env` untuk keperluan unit test.
  @visibleForTesting
  static void resetLoadedForTesting() {
    _loadedUrl = '';
    _loadedKey = '';
  }

  /// Memvalidasi bahwa konfigurasi runtime Supabase telah diisi.
  static void validate() {
    final missingKeys = <String>[
      if (supabaseUrl.isEmpty) 'SUPABASE_URL',
      if (supabaseAnonKey.isEmpty)
        'SUPABASE_PUBLISHABLE_KEY / SUPABASE_ANON_KEY',
    ];

    if (missingKeys.isNotEmpty) {
      throw StateError(
        'Konfigurasi Supabase belum lengkap (${missingKeys.join(', ')} kosong). '
        'Salin .env.example menjadi .env di root proyek lalu isi nilainya, '
        'atau jalankan aplikasi dengan --dart-define=SUPABASE_URL=... dan '
        '--dart-define=SUPABASE_PUBLISHABLE_KEY=...',
      );
    }
  }
}
