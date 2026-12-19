# LaundryTrack
Aplikasi manajemen layanan laundry berbasis Flutter

## Konfigurasi Awal Setelah Clone
1. Salin berkas template `.env.example` menjadi `.env` di root proyek:
   - PowerShell: `Copy-Item .env.example .env`
   - Bash/macOS/Linux: `cp .env.example .env`
2. Isi nilai `SUPABASE_URL` dan `SUPABASE_PUBLISHABLE_KEY` (atau `SUPABASE_ANON_KEY`) pada berkas `.env`. Berkas `.env` sudah diabaikan oleh `.gitignore`.
3. Jalankan perintah berikut tanpa parameter `--dart-define` tambahan:
   - `flutter pub get`
   - `flutter run`
   - `flutter build apk --release`
4. Dukungan `--dart-define` (`SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_ANON_KEY`) tetap tersedia dan akan diprioritaskan jika diberikan.
