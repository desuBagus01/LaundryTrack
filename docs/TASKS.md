# TASKS.md — Rencana Pekerjaan LaundryTrack

Dokumen ini mengatur pembagian pekerjaan pengembangan aplikasi **LaundryTrack** berdasarkan [PRD.md](PRD.md), [ARCHITECTURE.md](ARCHITECTURE.md), dan [AGENTS.md](../AGENTS.md).

---

## 1. Identitas Anggota Kelompok

| No. | Nama Anggota | NIM | Peran Umum |
| :-: | :--- | :---: | :--- |
| 1 | Gede Supadma | 2415051014 | Ketua Kelompok & Integrator Utama |
| 2 | Putu Agus Dedy Putra Adnyana | 2415051104 | Anggota Pengembang & Penguji Alur Bisnis |
| 3 | Komang Candra Aryadinata | 2415051085 | Anggota Pengembang & Penguji Keamanan RLS |
| 4 | I Putu Eka Bawa Utama | 2415051008 | Anggota Pengembang & Penyiap Build Rilis |

---

## 2. Prinsip Pembagian Tugas Individu

1. **Satu Task = Satu PIC Utama:** Setiap task (`T01`–`T15`) hanya dimiliki dan dikerjakan oleh **satu** anggota kelompok sebagai PIC pelaksana. Tidak ada PIC gabungan.
2. **Vertical Slice Penuh:** Setiap anggota mengerjakan fitur secara utuh dari **Screen/UI → Provider → Repository → Supabase / Device API** beserta unit/widget test terkait.
3. **Pemisahan Pelaksana dan Reviewer:** Reviewer bertugas memeriksa kesesuaian arsitektur, kode, dan DoD, bukan menjadi pelaksana bersama.
4. **Pemisahan Integrasi & Pengujian Akhir:** Integrasi lintas modul, pengujian E2E perangkat, audit runtime RLS/Storage, serta build APK rilis dipisah menjadi task individual dengan satu PIC masing-masing.
5. **Inventaris File Nyata vs Rencana:**
   - **File/Folder yang Sudah Ada:** `lib/main.dart`, `test/widget_test.dart`, `pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, `README.md`, `AGENTS.md`, `android/app/src/main/AndroidManifest.xml`, `docs/PRD.md`, `docs/ARCHITECTURE.md`, `docs/input/ide.md`, `docs/ai-log/*.md`, `supabase/migrations/001_init.sql`.
   - **File/Folder yang Direncanakan (Belum Ada):** `lib/config/`, `lib/theme/`, `lib/routes/`, `lib/models/`, `lib/repositories/`, `lib/providers/`, `lib/screens/`, `lib/widgets/`, `supabase/functions/admin-create-user/`, serta berkas test per fitur di `test/`.

---

## 3. Ringkasan Seluruh Task dan PIC

| ID | Nama Task | PIC Utama (Nama & NIM) | Reviewer (Nama & NIM) | Dependensi | Status |
| :---: | :--- | :--- | :--- | :---: | :---: |
| **T01** | Fondasi Project, Konfigurasi Supabase, Theme, Routing, & Deteksi Koneksi | Gede Supadma (`2415051014`) | Putu Agus Dedy Putra Adnyana (`2415051104`) | — | `TODO` |
| **T02** | Autentikasi, Session, Profil, Role Guard, & Halaman About | Gede Supadma (`2415051014`) | Komang Candra Aryadinata (`2415051085`) | T01 | `TODO` |
| **T03** | Integrasi Penuh Lintas Modul & Perbaikan Bug Integrasi | Gede Supadma (`2415051014`) | I Putu Eka Bawa Utama (`2415051008`) | T01, T02, T04–T06, T08–T10, T12–T14 | `TODO` |
| **T04** | Katalog Layanan Customer & Pengelolaan Layanan oleh Admin | Putu Agus Dedy Putra Adnyana (`2415051104`) | Gede Supadma (`2415051014`) | T01, T02 | `TODO` |
| **T05** | Riwayat, Pelacakan Status, & Detail Pesanan Customer | Putu Agus Dedy Putra Adnyana (`2415051104`) | Gede Supadma (`2415051014`) | T02, T13 | `TODO` |
| **T06** | Dashboard Rekapitulasi & Pemantauan Pesanan/Transaksi Admin | Putu Agus Dedy Putra Adnyana (`2415051104`) | Gede Supadma (`2415051014`) | T04, T08, T09, T10, T14 | `TODO` |
| **T07** | Pengujian End-to-End (E2E) Alur Bisnis & Kondisi Khusus di Android | Putu Agus Dedy Putra Adnyana (`2415051104`) | Gede Supadma (`2415051014`) | T03 | `TODO` |
| **T08** | Pengelolaan Akun Pengguna oleh Admin (`admin-create-user`) | Komang Candra Aryadinata (`2415051085`) | Gede Supadma (`2415051014`) | T01, T02 | `TODO` |
| **T09** | Pemeriksaan, Konfirmasi/Tolak, & Pengelolaan Proses Laundry Petugas | Komang Candra Aryadinata (`2415051085`) | Gede Supadma (`2415051014`) | T02, T12, T13 | `TODO` |
| **T10** | Pencatatan & Konfirmasi Pembayaran Tunai | Komang Candra Aryadinata (`2415051085`) | Gede Supadma (`2415051014`) | T05, T09 | `TODO` |
| **T11** | Audit & Pengujian Runtime RLS, Trigger, & Supabase Storage | Komang Candra Aryadinata (`2415051085`) | Gede Supadma (`2415051014`) | T03 | `TODO` |
| **T12** | Layanan GPS, Alamat Manual, & Pembukaan Maps Eksternal | I Putu Eka Bawa Utama (`2415051008`) | Gede Supadma (`2415051014`) | T01 | `TODO` |
| **T13** | Pembuatan Pesanan Customer & Pengelolaan Draft Lokal | I Putu Eka Bawa Utama (`2415051008`) | Gede Supadma (`2415051014`) | T02, T04, T12 | `TODO` |
| **T14** | Bukti Penyerahan Foto (Supabase Storage) & Penampil Bukti Customer | I Putu Eka Bawa Utama (`2415051008`) | Gede Supadma (`2415051014`) | T05, T09 | `TODO` |
| **T15** | Build APK Release, Verifikasi Instalasi Perangkat, & Finalisasi Rilis | I Putu Eka Bawa Utama (`2415051008`) | Gede Supadma (`2415051014`) | T03, T07, T11 | `TODO` |

---

## 4. Pembagian Task Berdasarkan Anggota

### A. Tugas Gede Supadma (`2415051014`)
- **T01** — Fondasi Project, Konfigurasi Supabase, Theme, Routing, & Deteksi Koneksi
- **T02** — Autentikasi, Session, Profil, Role Guard, & Halaman About
- **T03** — Integrasi Penuh Lintas Modul & Perbaikan Bug Integrasi

### B. Tugas Putu Agus Dedy Putra Adnyana (`2415051104`)
- **T04** — Katalog Layanan Customer & Pengelolaan Layanan oleh Admin
- **T05** — Riwayat, Pelacakan Status, & Detail Pesanan Customer
- **T06** — Dashboard Rekapitulasi & Pemantauan Pesanan/Transaksi Admin
- **T07** — Pengujian End-to-End (E2E) Alur Bisnis & Kondisi Khusus di Android

### C. Tugas Komang Candra Aryadinata (`2415051085`)
- **T08** — Pengelolaan Akun Pengguna oleh Admin (`admin-create-user`)
- **T09** — Pemeriksaan, Konfirmasi/Tolak, & Pengelolaan Proses Laundry Petugas
- **T10** — Pencatatan & Konfirmasi Pembayaran Tunai
- **T11** — Audit & Pengujian Runtime RLS, Trigger, & Supabase Storage

### D. Tugas I Putu Eka Bawa Utama (`2415051008`)
- **T12** — Layanan GPS, Alamat Manual, & Pembukaan Maps Eksternal
- **T13** — Pembuatan Pesanan Customer & Pengelolaan Draft Lokal
- **T14** — Bukti Penyerahan Foto (Supabase Storage) & Penampil Bukti Customer
- **T15** — Build APK Release, Verifikasi Instalasi Perangkat, & Finalisasi Rilis

---

## 5. Rincian Lengkap Setiap Task

### A. Tugas Gede Supadma (`2415051014`)

#### T01 — Fondasi Project, Konfigurasi Supabase, Theme, Routing, & Deteksi Koneksi
- **PIC Utama:** Gede Supadma (`2415051014`) | **Reviewer:** Putu Agus Dedy Putra Adnyana (`2415051104`)
- **Tujuan Pekerjaan:** Membangun fondasi aplikasi Flutter dengan konfigurasi aman `--dart-define`, tema UI, kerangka router, serta deteksi status jaringan dan widget panduan gangguan koneksi.
- **User Story & AC:** PRD Bab 4 (Keandalan & Kemudahan), PRD 3.1, PRD 7.1 (Koneksi Internet Terputus).
- **Ruang Lingkup Pekerjaan:**
  1. Menambahkan package yang disetujui di `ARCHITECTURE.md` (`provider`, `supabase_flutter`, `geolocator`, `url_launcher`, `image_picker`, `connectivity_plus`) setelah disetujui kelompok.
  2. Membaca `SUPABASE_URL` dan `SUPABASE_ANON_KEY` dari `String.fromEnvironment` tanpa hardcode secret/key.
  3. Menyiapkan `AppTheme`, kerangka `AppRouter`, `ConnectivityProvider`, `NetworkErrorBanner`, dan `EmptyStateWidget`.
  4. Menambahkan izin `INTERNET` di AndroidManifest.
- **Hasil / File yang Harus Dibuat:** `lib/config/supabase_config.dart`, `lib/theme/app_theme.dart`, `lib/routes/app_router.dart`, `lib/providers/connectivity_provider.dart`, `lib/widgets/network_error_banner.dart`, `lib/widgets/empty_state_widget.dart`, `test/connectivity_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** `pubspec.yaml`, `lib/main.dart`, `android/app/src/main/AndroidManifest.xml`, serta file rencana pada poin hasil di atas.
- **Dependensi:** Tidak ada *(prasyarat manual: migration `supabase/migrations/001_init.sql` telah dijalankan di Supabase)*.
- **Langkah Pengujian di Emulator / HP:** Jalankan `flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`, matikan Wi-Fi/data di Android untuk memverifikasi banner gangguan koneksi & panduan troubleshooting tampil, lalu nyalakan kembali untuk memastikan status pulih.
- **Definition of Done (DoD):** Tidak ada `service_role`/secret; `flutter analyze` & `flutter test` lulus; teruji di perangkat/emulator; AI-log ditambahkan ke `docs/ai-log/2415051014.md`.
- **Status:** `TODO`

#### T02 — Autentikasi, Session, Profil, Role Guard, & Halaman About
- **PIC Utama:** Gede Supadma (`2415051014`) | **Reviewer:** Komang Candra Aryadinata (`2415051085`)
- **Tujuan Pekerjaan:** Menyediakan alur autentikasi penuh (`SplashScreen`, `LoginScreen`, `RegisterScreen`), pembacaan profil & validasi `is_active`, Route Guard per role, logout, serta halaman `AboutScreen`.
- **User Story & AC:** US01 (`US01-AC1`, `US01-AC2`), Kebutuhan Nonfungsional #1, `AGENTS.md` Bab 8.
- **Ruang Lingkup Pekerjaan:**
  1. Membuat model `UserProfile`, `AuthRepository`, `ProfileRepository`, dan `AuthProvider`.
  2. Mengimplementasikan `SplashScreen` (`/`), `LoginScreen` (`/login`), dan `RegisterScreen` (`/register` khusus Customer).
  3. Menolak sesi akun nonaktif (`is_active = false`), mengarahkan tiap role ke beranda masing-masing, serta menegakkan Route Guard di `AppRouter`.
  4. Membuat `AboutScreen` (`/about`) yang menampilkan nama dan NIM keempat anggota kelompok sesuai `AGENTS.md` Bab 8.
- **Hasil / File yang Harus Dibuat:** `lib/models/user_profile.dart`, `lib/repositories/auth_repository.dart`, `lib/repositories/profile_repository.dart`, `lib/providers/auth_provider.dart`, `lib/screens/auth/splash_screen.dart`, `lib/screens/auth/login_screen.dart`, `lib/screens/auth/register_screen.dart`, `lib/screens/common/about_screen.dart`, `test/auth_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** `lib/main.dart`, `lib/routes/app_router.dart`, serta file rencana pada poin hasil di atas.
- **Dependensi:** T01
- **Langkah Pengujian di Emulator / HP:** Daftar Customer baru dan cek `profiles.role = 'customer'`; uji login kredensial salah (`US01-AC2`); uji login `admin`, `petugas`, `customer`, dan akun `is_active = false`; buka `/about` dan cek keempat nama serta NIM.
- **Definition of Done (DoD):** Screen tidak akses Supabase langsung; loading/error state tertangani; `flutter analyze` & `flutter test` lulus; teruji di perangkat; AI-log diperbarui.
- **Status:** `TODO`

#### T03 — Integrasi Penuh Lintas Modul & Perbaikan Bug Integrasi
- **PIC Utama:** Gede Supadma (`2415051014`) | **Reviewer:** I Putu Eka Bawa Utama (`2415051008`)
- **Tujuan Pekerjaan:** Mengintegrasikan seluruh fitur `T04`–`T06`, `T08`–`T10`, `T12`–`T14` ke dalam satu aplikasi utuh tanpa konflik route/provider serta memperbaiki bug integrasi lintas modul.
- **User Story & AC:** Seluruh US01–US10, `AGENTS.md` Bab 4 & 7.
- **Ruang Lingkup Pekerjaan:**
  1. Menyatukan registrasi `MultiProvider` di `lib/main.dart` dan seluruh rute di `lib/routes/app_router.dart`.
  2. Memastikan navigasi antar-halaman di tiap role (`Customer`, `Petugas`, `Admin`) mulus, termasuk penyematan widget bukti serah terima (`T14`) dan pembayaran (`T10`) pada detail pesanan.
  3. Memperbaiki bug integrasi lintas fitur (termasuk temuan awal dari review kode tiap anggota) serta memverifikasi tidak ada impor `supabase_flutter` di folder `lib/screens/` dan `lib/widgets/`.
- **Hasil / File yang Harus Dibuat:** Laporan singkat hasil integrasi pada AI-log; pembaruan `test/` integrasi widget bila diperlukan.
- **File / Folder yang Boleh Diubah:** `lib/main.dart`, `lib/routes/app_router.dart`, serta penyesuaian integrasi terkoordinasi pada berkas `lib/` & `test/` terkait.
- **Dependensi:** T01, T02, T04, T05, T06, T08, T09, T10, T12, T13, T14
- **Langkah Pengujian di Emulator / HP:** Jalankan aplikasi hasil gabungan dari `SplashScreen`, login bergantian sebagai `customer`, `petugas`, dan `admin`, pastikan tidak ada error navigasi, provider null, maupun layar kosong tak tertangani; jalankan `flutter analyze` dan seluruh `flutter test`.
- **Definition of Done (DoD):** Seluruh modul terhubung rapi; nol error `flutter analyze`; seluruh `flutter test` lulus; teruji di HP/emulator; AI-log diperbarui.
- **Status:** `TODO`

---

### B. Tugas Putu Agus Dedy Putra Adnyana (`2415051104`)

#### T04 — Katalog Layanan Customer & Pengelolaan Layanan oleh Admin
- **PIC Utama:** Putu Agus Dedy Putra Adnyana (`2415051104`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Mengimplementasikan fitur katalog layanan laundry untuk Customer dan CRUD layanan/harga (termasuk aktivasi/nonaktifasi `is_active`) untuk Admin.
- **User Story & AC:** US03 (`US03-AC1`, `US03-AC2`), PRD 7.2 (data layanan kosong).
- **Ruang Lingkup Pekerjaan:**
  1. Membuat model `LaundryService`, `ServiceRepository`, dan `ServiceProvider`.
  2. Membangun `CustomerHomeScreen` (`/customer/home`) untuk menampilkan daftar layanan aktif dan harga.
  3. Membangun `AdminServicesScreen` (`/admin/services`) untuk menambah, mengubah nama/deskripsi/unit/harga, serta toggle `is_active` (soft delete).
  4. Menangani kondisi loading, data layanan kosong, dan kegagalan koneksi.
- **Hasil / File yang Harus Dibuat:** `lib/models/laundry_service.dart`, `lib/repositories/service_repository.dart`, `lib/providers/service_provider.dart`, `lib/screens/customer/customer_home_screen.dart`, `lib/screens/admin/admin_services_screen.dart`, `test/service_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** File rencana pada poin hasil di atas (+ pendaftaran route `/customer/home` & `/admin/services` di `app_router.dart` terkoordinasi dengan integrator).
- **Dependensi:** T01, T02
- **Langkah Pengujian di Emulator / HP:** Login `admin`, tambah layanan baru, ubah harga, nonaktifkan satu layanan (`US03-AC1`); login `customer`, cek hanya layanan aktif dengan harga terbaru yang tampil (`US03-AC2`), serta cek tampilan kosong saat layanan nonaktif semua.
- **Definition of Done (DoD):** Pola `Screen → Provider → Repository → Supabase` terpenuhi; `flutter analyze` & `flutter test` lulus; teruji di perangkat; AI-log ditambahkan ke `docs/ai-log/2415051104.md`.
- **Status:** `TODO`

#### T05 — Riwayat, Pelacakan Status, & Detail Pesanan Customer
- **PIC Utama:** Putu Agus Dedy Putra Adnyana (`2415051104`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Membangun halaman riwayat dan detail pesanan milik Customer sendiri agar Customer dapat memantau status proses, catatan petugas, alasan penolakan, dan total biaya.
- **User Story & AC:** US06 (`US06-AC2`), US09 (`US09-AC3`), US10 (`US10-AC1`, `US10-AC2`), PRD 7.2.
- **Ruang Lingkup Pekerjaan:**
  1. Membuat `CustomerOrderProvider` dan `OrderStatusBadge` (memetakan 10 status PRD 6.3 secara visual).
  2. Membangun `CustomerOrdersScreen` (`/customer/orders`) untuk daftar pesanan milik sendiri dengan filter/refresh & empty state.
  3. Membangun `CustomerOrderDetailScreen` (`/customer/orders/:id`) untuk menampilkan item layanan, catatan petugas, alasan penolakan (jika `Ditolak`), serta menyediakan slot untuk widget status pembayaran (`T10`) dan bukti penyerahan (`T14`).
- **Hasil / File yang Harus Dibuat:** `lib/providers/customer_order_provider.dart`, `lib/screens/customer/customer_orders_screen.dart`, `lib/screens/customer/customer_order_detail_screen.dart`, `lib/widgets/order_status_badge.dart`, `test/customer_order_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** File rencana pada poin hasil di atas (+ registrasi route `/customer/orders` & `/customer/orders/:id`).
- **Dependensi:** T02, T13
- **Langkah Pengujian di Emulator / HP:** Login Customer A tanpa pesanan (empty state), buat pesanan, cek daftar hanya memuat pesanan Customer A (`US10-AC1`) dan status terbaru (`US06-AC2`); login Customer B, verifikasi pesanan Customer A tidak dapat diakses (`US10-AC2`).
- **Definition of Done (DoD):** Loading/empty/error tertangani; isolasi pesanan Customer teruji; `flutter analyze` & `flutter test` lulus; AI-log diperbarui.
- **Status:** `TODO`

#### T06 — Dashboard Rekapitulasi & Pemantauan Pesanan/Transaksi Admin
- **PIC Utama:** Putu Agus Dedy Putra Adnyana (`2415051104`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Membangun panel pemantauan Admin yang menampilkan rekapitulasi pesanan dan pembayaran tunai serta daftar seluruh pesanan beserta aksi pembersihan pesanan kosong `Menunggu Konfirmasi`.
- **User Story & AC:** PRD 2.1, US09 (`US09-AC2`), US10 (`US10-AC3`), PRD 7.2.
- **Ruang Lingkup Pekerjaan:**
  1. Membuat `AdminReportRepository` dan `AdminDashboardProvider`.
  2. Membangun `AdminDashboardScreen` (`/admin/dashboard`) untuk menampilkan ringkasan jumlah pesanan per status dan total transaksi `Sudah Dibayar`/`Belum Dibayar`.
  3. Membangun `AdminOrdersScreen` (`/admin/orders`) untuk memantau seluruh pesanan, detail item, bukti penyerahan, pembayaran, serta tombol hapus khusus pesanan kosong berstatus `Menunggu Konfirmasi`.
- **Hasil / File yang Harus Dibuat:** `lib/repositories/admin_report_repository.dart`, `lib/providers/admin_dashboard_provider.dart`, `lib/screens/admin/admin_dashboard_screen.dart`, `lib/screens/admin/admin_orders_screen.dart`, `test/admin_dashboard_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** File rencana pada poin hasil di atas (+ registrasi route `/admin/dashboard` & `/admin/orders`).
- **Dependensi:** T04, T08, T09, T10, T14
- **Langkah Pengujian di Emulator / HP:** Login `admin`, cek kesesuaian angka rekap dashboard dengan database (`US09-AC2`); buka daftar pesanan (`US10-AC3`), hapus satu pesanan kosong `Menunggu Konfirmasi` (PRD 7.2), dan pastikan pesanan `Ditolak` atau yang memiliki item tidak bisa dihapus.
- **Definition of Done (DoD):** Admin tidak memiliki aksi ubah status operasional maupun hapus `Ditolak`; `flutter analyze` & `flutter test` lulus; teruji di perangkat; AI-log diperbarui.
- **Status:** `TODO`

#### T07 — Pengujian End-to-End (E2E) Alur Bisnis & Kondisi Khusus di Android
- **PIC Utama:** Putu Agus Dedy Putra Adnyana (`2415051104`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Melakukan pengujian fungsional menyeluruh (E2E) seluruh skenario User Story (`US01`–`US10`) dan kondisi khusus (PRD Bab 7) di emulator/HP Android setelah integrasi `T03`.
- **User Story & AC:** Seluruh US01–US10 (`US01-AC1` s.d. `US10-AC3`), PRD 7.1–7.7.
- **Ruang Lingkup Pekerjaan:**
  1. Menjalankan skenario bisnis lengkap dari awal sampai akhir untuk jalur `ambil_sendiri`, `diantar_petugas`, dan pesanan `Ditolak`.
  2. Menguji kondisi khusus: koneksi internet terputus, data layanan/pesanan kosong, izin GPS ditolak, izin kamera ditolak, dan unggah foto gagal + coba lagi.
  3. Mendokumentasikan hasil uji setiap AC dan melaporkan bug (jika ada) kepada PIC/integrator untuk diperbaiki sebelum `T15`.
- **Hasil / File yang Harus Dibuat:** Catatan hasil pengujian E2E lengkap pada `docs/ai-log/2415051104.md` (atau berkas checklist uji di `test/` jika menambah widget test E2E).
- **File / Folder yang Boleh Diubah:** `docs/ai-log/2415051104.md` (dan penambahan test di `test/` bila diperlukan).
- **Dependensi:** T03
- **Langkah Pengujian di Emulator / HP:** Jalankan aplikasi terintegrasi di emulator & HP Android, eksekusi seluruh skenario bisnis Customer → Petugas → Admin dengan data uji nyata, dan catat PASS/FAIL tiap AC.
- **Definition of Done (DoD):** Seluruh AC US01–US10 dan PRD Bab 7 teruji nyata; tidak ada bug kritis/tinggi tersisa; hasil uji terdokumentasi jelas.
- **Status:** `TODO`

---

### C. Tugas Komang Candra Aryadinata (`2415051085`)

#### T08 — Pengelolaan Akun Pengguna oleh Admin (`admin-create-user`)
- **PIC Utama:** Komang Candra Aryadinata (`2415051085`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Mengimplementasikan fitur Admin untuk mengelola akun Customer & Petugas serta menambahkan akun Petugas secara aman melalui Supabase Edge Function.
- **User Story & AC:** US02 (`US02-AC1`, `US02-AC2`), `AGENTS.md` Bab 5.
- **Ruang Lingkup Pekerjaan:**
  1. Membuat Supabase Edge Function `admin-create-user` (memverifikasi JWT `admin` aktif sebelum memanggil Auth Admin API dengan `SUPABASE_SERVICE_ROLE_KEY` di server).
  2. Membuat `UserManagementRepository`, `UserManagementProvider`, dan `AdminUsersScreen` (`/admin/users`).
  3. Menyediakan form tambah akun Petugas, ubah nama/telepon/role, serta nonaktifkan/aktifkan akun (`is_active`).
- **Hasil / File yang Harus Dibuat:** `supabase/functions/admin-create-user/index.ts`, `lib/repositories/user_management_repository.dart`, `lib/providers/user_management_provider.dart`, `lib/screens/admin/admin_users_screen.dart`, `test/user_management_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** File rencana pada poin hasil di atas (+ registrasi route `/admin/users`).
- **Dependensi:** T01, T02
- **Langkah Pengujian di Emulator / HP:** Deploy `admin-create-user` ke Supabase; login `admin`, tambah akun Petugas (`US02-AC1`), lalu login memakai akun baru tersebut; nonaktifkan satu akun (`US02-AC2`) dan pastikan akun tersebut ditolak saat login/akses data.
- **Definition of Done (DoD):** Tidak ada `service_role key` di kode Flutter; Edge Function menolak non-Admin; `flutter analyze` & `flutter test` lulus; AI-log dicatat ke `docs/ai-log/2415051085.md`.
- **Status:** `TODO`

#### T09 — Pemeriksaan, Konfirmasi/Tolak, & Pengelolaan Proses Laundry Petugas
- **PIC Utama:** Komang Candra Aryadinata (`2415051085`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Membangun alur operasional Petugas Laundry untuk melihat antrian pesanan, menerima/menolak pesanan, memperbarui catatan dan penimbangan, membuka lokasi Customer, serta memajukan status proses secara berurutan.
- **User Story & AC:** US05 (`US05-AC1`, `US05-AC2`, `US05-AC3`), US06 (`US06-AC1`), US07 (`US07-AC3`), US10 (`US10-AC3`), PRD 6.3 & 7.3.
- **Ruang Lingkup Pekerjaan:**
  1. Membuat `PetugasOrderRepository` (atau perluasan metode operasional di `OrderRepository` secara terkoordinasi), `PetugasOrderProvider`, `PetugasOrdersScreen` (`/petugas/orders`), dan `PetugasOrderDetailScreen` (`/petugas/orders/:id`).
  2. Mengimplementasikan aksi terima (`Dikonfirmasi`) dan tolak dengan alasan wajib (`Ditolak`), input `staff_notes`, penyesuaian `actual_qty`/`final_total` saat penimbangan, serta tombol `OpenMapsButton` (`T12`).
  3. Membatasi tombol aksi status agar selalu mengikuti urutan sah per `delivery_method`, serta menyediakan slot untuk widget bukti penyerahan (`T14`) dan pembayaran (`T10`).
- **Hasil / File yang Harus Dibuat:** `lib/repositories/petugas_order_repository.dart`, `lib/providers/petugas_order_provider.dart`, `lib/screens/petugas/petugas_orders_screen.dart`, `lib/screens/petugas/petugas_order_detail_screen.dart`, `test/petugas_order_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** File rencana pada poin hasil di atas (+ registrasi route `/petugas/orders` & `/petugas/orders/:id`).
- **Dependensi:** T02, T12, T13
- **Langkah Pengujian di Emulator / HP:** Login `petugas`, tolak satu pesanan dengan alasan (`US05-AC2`), terima pesanan lain (`US05-AC1`), ubah `staff_notes` & `actual_qty`/`final_total` (`US05-AC3`), buka lokasi Customer via Maps (`US07-AC3`), dan majukan status tahap demi tahap untuk `ambil_sendiri` maupun `diantar_petugas` (`US06-AC1`).
- **Definition of Done (DoD):** Detail inti Customer terkunci; error transisi/penolakan dari DB ditampilkan jelas; `flutter analyze` & `flutter test` lulus; teruji di perangkat; AI-log diperbarui.
- **Status:** `TODO`

#### T10 — Pencatatan & Konfirmasi Pembayaran Tunai
- **PIC Utama:** Komang Candra Aryadinata (`2415051085`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Mengimplementasikan alur pembayaran tunai yang dicatat terpisah dari status pesanan: konfirmasi `Sudah Dibayar` oleh Petugas dan tampilan status pembayaran bagi Customer.
- **User Story & AC:** US09 (`US09-AC1`, `US09-AC2`, `US09-AC3`), PRD 6.4.
- **Ruang Lingkup Pekerjaan:**
  1. Membuat model `Payment`, `PaymentRepository`, `PaymentProvider`, dan widget `PaymentStatusSection`.
  2. Menyematkan konfirmasi pembayaran tunai di `PetugasOrderDetailScreen` (hanya aktif saat `Belum Dibayar` dan pesanan aktif; mengunci setelah `Sudah Dibayar`).
  3. Menyematkan tampilan status pembayaran, nominal, metode tunai, dan waktu konfirmasi pada `CustomerOrderDetailScreen`.
- **Hasil / File yang Harus Dibuat:** `lib/models/payment.dart`, `lib/repositories/payment_repository.dart`, `lib/providers/payment_provider.dart`, `lib/widgets/payment_status_section.dart`, `test/payment_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** File rencana pada poin hasil di atas (serta penyematan widget pada `PetugasOrderDetailScreen` dan `CustomerOrderDetailScreen` secara terkoordinasi).
- **Dependensi:** T05, T09
- **Langkah Pengujian di Emulator / HP:** Cek di sisi Customer status awal `Belum Dibayar` (`US09-AC3`); login `petugas` dan konfirmasi pembayaran tunai (`US09-AC1`) → nominal sesuai total pesanan, status menjadi `Sudah Dibayar`, dan tidak dapat dikonfirmasi ulang; uji penyelesaian pesanan (`Selesai`) setelah bukti foto (`T14`) tersedia.
- **Definition of Done (DoD):** Nominal tidak dimanipulasi klien; konfirmasi satu arah; `flutter analyze` & `flutter test` lulus; teruji di Android; AI-log diperbarui.
- **Status:** `TODO`

#### T11 — Audit & Pengujian Runtime RLS, Trigger, & Supabase Storage
- **PIC Utama:** Komang Candra Aryadinata (`2415051085`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Membuktikan secara runtime pada proyek Supabase live bahwa seluruh policy RLS, trigger penjaga, fungsi `is_internal_sync()`, dan keamanan bucket privat `handover-proofs` bekerja sesuai hasil audit Stage 3C.
- **User Story & AC:** US10 (`US10-AC1`, `US10-AC2`, `US10-AC3`), PRD Bab 4 (Keamanan & Privasi), Checklist Stage 3C.
- **Ruang Lingkup Pekerjaan:**
  1. Menguji 4 skenario keamanan wajib Stage 3C langsung terhadap API Supabase menggunakan akun uji berbeda (`anon`, `Customer A`, `Customer B`, `Petugas`, `Admin`).
  2. Memverifikasi snapshot harga `order_items`, sinkronisasi `is_internal_sync()`, penolakan status loncat/mundur, larangan `Selesai` tanpa bukti+bayar, larangan ubah `role`/`is_active` mandiri, serta akses Signed URL privat `handover-proofs`.
  3. Melaporkan setiap temuan runtime kepada integrator (`T03`) jika ada penyesuaian yang diperlukan.
- **Hasil / File yang Harus Dibuat:** Laporan hasil uji runtime RLS & Storage pada `docs/ai-log/2415051085.md`.
- **File / Folder yang Boleh Diubah:** `docs/ai-log/2415051085.md` *(tidak mengubah `001_init.sql` kecuali ditemukan bug dan disetujui kelompok)*.
- **Dependensi:** T03
- **Langkah Pengujian di Emulator / HP:** Eksekusi uji akses lintas akun melalui aplikasi di HP/emulator serta permintaan API langsung untuk membuktikan penolakan akses ilegal dan keberhasilan akses yang sah.
- **Definition of Done (DoD):** Keempat skenario keamanan Stage 3C, sinkronisasi harga/pembayaran, dan privasi Storage terbukti lulus di runtime Supabase; hasil uji tercatat jelas.
- **Status:** `TODO`

---

### D. Tugas I Putu Eka Bawa Utama (`2415051008`)

#### T12 — Layanan GPS, Alamat Manual, & Pembukaan Maps Eksternal
- **PIC Utama:** I Putu Eka Bawa Utama (`2415051008`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Membangun modul lokasi lintas peran menggunakan `geolocator` untuk koordinat GPS, fallback input alamat manual jika izin ditolak, dan `url_launcher` untuk membuka Maps eksternal.
- **User Story & AC:** US07 (`US07-AC1`, `US07-AC2`, `US07-AC3`), PRD 3.2, PRD 7.4.
- **Ruang Lingkup Pekerjaan:**
  1. Menambahkan izin lokasi (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`) dan `<queries>` Maps di `AndroidManifest.xml`.
  2. Membuat `LocationPoint`, `LocationRepository`, dan `LocationProvider`.
  3. Membuat `LocationPickerSection` (tombol ambil GPS + form alamat manual wajib saat izin ditolak/nonaktif) dan `OpenMapsButton` (buka koordinat atau alamat teks di Maps eksternal).
- **Hasil / File yang Harus Dibuat:** `lib/models/location_point.dart`, `lib/repositories/location_repository.dart`, `lib/providers/location_provider.dart`, `lib/widgets/location_picker_section.dart`, `lib/widgets/open_maps_button.dart`, `test/location_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** `android/app/src/main/AndroidManifest.xml`, serta file rencana pada poin hasil di atas.
- **Dependensi:** T01
- **Langkah Pengujian di Emulator / HP:** Uji ambil lokasi dengan izin GPS diizinkan (`US07-AC1`); uji dengan izin ditolak atau GPS mati dan input alamat manual (`US07-AC2`); uji tekan `OpenMapsButton` hingga aplikasi Maps eksternal terbuka (`US07-AC3`).
- **Definition of Done (DoD):** Tidak memakai peta interaktif in-app (sesuai Out of Scope PRD 3.2); `flutter analyze` & `flutter test` lulus; teruji di HP/emulator Android; AI-log dicatat ke `docs/ai-log/2415051008.md`.
- **Status:** `TODO`

#### T13 — Pembuatan Pesanan Customer & Pengelolaan Draft Lokal
- **PIC Utama:** I Putu Eka Bawa Utama (`2415051008`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Membangun fitur pembuatan pesanan Customer lengkap dengan pengelolaan draft sementara di state lokal sebelum dikirim dan penguncian setelah dikirim ke Supabase.
- **User Story & AC:** US04 (`US04-AC1`, `US04-AC2`, `US04-AC3`), PRD 6.1 & 6.2.
- **Ruang Lingkup Pekerjaan:**
  1. Membuat model `Order` & `OrderItem`, `OrderRepository` (submit order + items), dan `OrderDraftProvider`.
  2. Membangun `CreateOrderScreen` (`/customer/order/create`) untuk memilih layanan, mengubah/menghapus item draft lokal sebelum kirim (`US04-AC2`), memilih metode `ambil_sendiri` atau `diantar_petugas`, dan menyematkan `LocationPickerSection` (`T12`).
  3. Memastikan setelah pesanan terkirim (`Menunggu Konfirmasi`), draft dibersihkan dan Customer tidak dapat mengubah pesanan tersebut (`US04-AC1`, `US04-AC3`).
- **Hasil / File yang Harus Dibuat:** `lib/models/order.dart`, `lib/models/order_item.dart`, `lib/repositories/order_repository.dart`, `lib/providers/order_draft_provider.dart`, `lib/screens/customer/create_order_screen.dart`, `test/order_draft_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** File rencana pada poin hasil di atas (+ registrasi route `/customer/order/create`).
- **Dependensi:** T02, T04, T12
- **Langkah Pengujian di Emulator / HP:** Pilih beberapa layanan, ubah jumlah & hapus item sebelum dikirim (`US04-AC2`); uji validasi alamat wajib saat pilih `diantar_petugas`; kirim pesanan dan cek di Supabase `orders.status = 'Menunggu Konfirmasi'`, `order_items` memakai harga asli `services`, dan `payments.amount` terhitung otomatis (`US04-AC1`, `US04-AC3`).
- **Definition of Done (DoD):** Penanganan error jaringan saat submit aman; `flutter analyze` & `flutter test` lulus; teruji di perangkat; AI-log diperbarui.
- **Status:** `TODO`

#### T14 — Bukti Penyerahan Foto (Supabase Storage) & Penampil Bukti Customer
- **PIC Utama:** I Putu Eka Bawa Utama (`2415051008`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Mengimplementasikan pengambilan dan pengunggahan foto bukti penyerahan oleh Petugas ke bucket privat `handover-proofs`, mekanisme coba lagi saat gagal, serta penampil foto Signed URL untuk Customer.
- **User Story & AC:** US08 (`US08-AC1`, `US08-AC2`, `US08-AC3`), PRD 6.5, PRD 7.5, PRD 7.6.
- **Ruang Lingkup Pekerjaan:**
  1. Membuat model `HandoverProof`, `StorageRepository` (upload ke `<order_id>/<filename>`, insert/update tabel `handover_proofs` hanya setelah upload Storage berhasil, dan generate Signed URL), serta `HandoverProofProvider`.
  2. Membuat `HandoverProofUploadSection` (ambil foto via `image_picker`, info izin kamera ditolak PRD 7.5, tombol **Coba Lagi** saat unggah gagal PRD 7.6) untuk `PetugasOrderDetailScreen`.
  3. Membuat `HandoverProofViewer` (menampilkan foto via Signed URL) untuk `CustomerOrderDetailScreen` dan menjaga aturan bahwa `Selesai` diblokir sebelum foto terunggah (`US08-AC3`).
- **Hasil / File yang Harus Dibuat:** `lib/models/handover_proof.dart`, `lib/repositories/storage_repository.dart`, `lib/providers/handover_proof_provider.dart`, `lib/widgets/handover_proof_upload_section.dart`, `lib/widgets/handover_proof_viewer.dart`, `test/handover_proof_provider_test.dart`.
- **File / Folder yang Boleh Diubah:** `android/app/src/main/AndroidManifest.xml` (izin kamera bila diperlukan), serta file rencana pada poin hasil di atas (termasuk penyematan widget pada `PetugasOrderDetailScreen` & `CustomerOrderDetailScreen` secara terkoordinasi).
- **Dependensi:** T05, T09
- **Langkah Pengujian di Emulator / HP:** Tolak izin kamera → tampil pesan izin kamera (`PRD 7.5`); putus koneksi saat upload → muncul opsi **Coba Lagi** dan berhasil saat koneksi pulih (`PRD 7.6`); cek pesanan belum bisa `Selesai` tanpa foto (`US08-AC3`); setelah terunggah (`US08-AC1`), verifikasi foto tampil di akun Customer pemilik (`US08-AC2`) dan tidak bisa dibuka Customer lain.
- **Definition of Done (DoD):** Bucket tetap privat; menggunakan Signed URL; upload Storage selesai sebelum tulis `handover_proofs`; `flutter analyze` & `flutter test` lulus; AI-log diperbarui.
- **Status:** `TODO`

#### T15 — Build APK Release, Verifikasi Instalasi Perangkat, & Finalisasi Rilis
- **PIC Utama:** I Putu Eka Bawa Utama (`2415051008`) | **Reviewer:** Gede Supadma (`2415051014`)
- **Tujuan Pekerjaan:** Menghasilkan APK release Android yang bersih, menguji pemasangannya pada perangkat HP fisik, dan memastikan seluruh syarat Definition of Done rilis terpenuhi.
- **User Story & AC:** `AGENTS.md` Bab 7 (Definition of Done), `ARCHITECTURE.md` Bab 10.
- **Ruang Lingkup Pekerjaan:**
  1. Memastikan seluruh hasil perbaikan dari `T03`, `T07`, dan `T11` sudah tergabung dan `flutter analyze` + `flutter test` lulus 100%.
  2. Menjalankan `flutter build apk --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`.
  3. Memasang APK release di HP Android fisik, menguji login, akses GPS, kamera, Maps eksternal, dan koneksi Supabase pada build release, serta mencatat risiko/keterbatasan akhir.
- **Hasil / File yang Harus Dibuat:** Artefak build `build/app/outputs/flutter-apk/app-release.apk` (lokal, tidak di-commit) dan laporan verifikasi rilis pada `docs/ai-log/2415051008.md`.
- **File / Folder yang Boleh Diubah:** `docs/ai-log/2415051008.md` (serta penyesuaian minor konfigurasi build Android jika ditemukan kendala release mode, setelah persetujuan integrator).
- **Dependensi:** T03, T07, T11
- **Langkah Pengujian di Emulator / HP:** Install `app-release.apk` ke HP Android fisik (bukan debug mode), uji login 3 role, uji GPS, uji kamera upload foto bukti ke Storage, uji buka Maps eksternal, dan pastikan tidak ada error ProGuard/izin release.
- **Definition of Done (DoD):** APK release berjalan lancar di HP fisik; tidak ada secret di repository; seluruh AI-log anggota lengkap; daftar risiko/keterbatasan dilaporkan jelas.
- **Status:** `TODO`

---

## 6. Alur Dependensi Antar-Task

1. **Gelombang 1 (Fondasi):** `T01` (Gede) → membuka jalur `T02` (Gede) dan `T12` (Eka).
2. **Gelombang 2 (Layanan & Akun Paralel):** Setelah `T02`, dikerjakan paralel `T04` (Dedy — Layanan) dan `T08` (Candra — Akun Admin & Edge Function).
3. **Gelombang 3 (Alur Pesanan Inti):** Setelah `T02`, `T04`, dan `T12` siap → `T13` (Eka — Buat Pesanan & Draft Lokal).
4. **Gelombang 4 (Tracking & Operasional Paralel):** Setelah `T13` → `T05` (Dedy — Riwayat & Detail Customer) dan `T09` (Candra — Proses Laundry Petugas).
5. **Gelombang 5 (Bukti & Pembayaran Paralel):** Setelah `T05` dan `T09` → `T14` (Eka — Foto Bukti Storage) dan `T10` (Candra — Pembayaran Tunai).
6. **Gelombang 6 (Rekap Admin):** Setelah fitur operasional & transaksi lengkap → `T06` (Dedy — Dashboard & Pemantauan Admin).
7. **Gelombang 7 (Integrasi, Pengujian, & Rilis):** `T03` (Gede — Integrasi & Bugfix) → paralel `T07` (Dedy — Uji E2E Perangkat) & `T11` (Candra — Audit Runtime RLS/Storage) → `T15` (Eka — Build APK Release & Verifikasi Perangkat).

```mermaid
flowchart LR
    T01 --> T02
    T01 --> T12
    T02 --> T04
    T02 --> T08
    T02 --> T13
    T04 --> T13
    T12 --> T13
    T13 --> T05
    T13 --> T09
    T12 --> T09
    T05 --> T14
    T09 --> T14
    T05 --> T10
    T09 --> T10
    T04 --> T06
    T08 --> T06
    T09 --> T06
    T14 --> T06
    T10 --> T06
    T06 --> T03
    T03 --> T07
    T03 --> T11
    T07 --> T15
    T11 --> T15
```

---

## 7. Checklist Penyelesaian Pekerjaan Individu

### A. Gede Supadma (`2415051014`)
- [ ] **T01** selesai (`flutter analyze`, unit test koneksi, uji offline di Android, AI-log).
- [ ] **T02** selesai (Auth 3 role, Route Guard, `AboutScreen` 4 anggota, `flutter test`, AI-log).
- [ ] **T03** selesai (Seluruh fitur terintegrasi bersih, bug integrasi tertangani, nol akses Supabase di Screen, AI-log).
- [ ] Review seluruh PR anggota (`T04`–`T11`, `T12`–`T15`) selesai dilakukan.

### B. Putu Agus Dedy Putra Adnyana (`2415051104`)
- [ ] **T04** selesai (Layanan Customer & CRUD Layanan Admin, `flutter test`, uji Android, AI-log).
- [ ] **T05** selesai (Riwayat & Detail Pesanan Customer, isolasi akses teruji, `flutter test`, AI-log).
- [ ] **T06** selesai (Dashboard & Pemantauan Pesanan Admin + hapus kosong `Menunggu Konfirmasi`, `flutter test`, AI-log).
- [ ] **T07** selesai (Pengujian E2E US01–US10 & kondisi khusus PRD Bab 7 di Android, laporan uji terdokumentasi).
- [ ] Review **T01** selesai dilakukan.

### C. Komang Candra Aryadinata (`2415051085`)
- [ ] **T08** selesai (Manajemen Akun Admin + Edge Function `admin-create-user`, `flutter test`, AI-log).
- [ ] **T09** selesai (Operasional Petugas, konfirmasi/tolak, timbang, transisi status berurutan, `flutter test`, AI-log).
- [ ] **T10** selesai (Konfirmasi pembayaran tunai & tampilan status bayar Customer, `flutter test`, AI-log).
- [ ] **T11** selesai (Audit & pengujian runtime 4 skenario RLS, trigger, dan Storage di Supabase live, laporan terdokumentasi).
- [ ] Review **T02** selesai dilakukan.

### D. I Putu Eka Bawa Utama (`2415051008`)
- [ ] **T12** selesai (GPS `geolocator`, fallback alamat manual, buka Maps eksternal, AndroidManifest, `flutter test`, AI-log).
- [ ] **T13** selesai (Buat Pesanan Customer & `OrderDraftProvider`, terkunci setelah submit, `flutter test`, AI-log).
- [ ] **T14** selesai (Foto bukti Storage privat `handover-proofs`, retry gagal, Signed URL Customer, `flutter test`, AI-log).
- [ ] **T15** selesai (Build APK release `--dart-define`, verifikasi instalasi & fitur di HP Android fisik, AI-log).
- [ ] Review **T03** selesai dilakukan.
