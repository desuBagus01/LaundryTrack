# ARCHITECTURE.md — LaundryTrack

Dokumen rancangan arsitektur dan basis data aplikasi **LaundryTrack** berdasarkan `docs/PRD.md` dan `AGENTS.md`.

---

## 1. Arsitektur Aplikasi

Aplikasi menggunakan pola berlapis wajib: **Screen → Provider → Repository → Supabase**.

```text
[Screen (UI)] ──▶ [Provider (State & Logic)] ──▶ [Repository (Data Access)] ──▶ [Supabase / Device API]
```

| Layer | Tanggung Jawab | Aturan Komunikasi |
| :--- | :--- | :--- |
| **Screen** (`lib/screens/`, `lib/widgets/`) | Menampilkan UI, menerima input pengguna, memicu aksi ke Provider, serta merender state *loading*, *empty*, dan *error*. | Hanya berkomunikasi dengan **Provider**; **dilarang** memanggil Supabase atau SDK eksternal langsung. |
| **Provider** (`lib/providers/`) | Mengelola state UI (`ChangeNotifier`), validasi alur bisnis lokal (termasuk draft pesanan sebelum dikirim), dan memetakan error koneksi/unggahan menjadi pesan ramah pengguna. | Menerima perintah dari Screen dan memanggil **Repository**. |
| **Repository** (`lib/repositories/`) | Abstraksi akses data ke Supabase (PostgREST, Auth, Storage, Edge Functions) dan API perangkat (`geolocator`, `image_picker`, `url_launcher`), serta konversi model Dart. | Dipanggil oleh Provider; menjadi satu-satunya layer yang mengakses klien Supabase. |
| **Supabase** (Backend) | Autentikasi (`auth.users`), database PostgreSQL + penegakan hak akses Row Level Security (RLS), penyimpanan foto privat (Storage), dan Edge Function khusus Admin. | Menerima request terautentikasi menggunakan URL & `anon/publishable key`. |

---

## 2. Daftar Route dan Halaman

| Route | Halaman | Role Diizinkan | Keterangan |
| :--- | :--- | :--- | :--- |
| `/` | `SplashScreen` | Semua | Cek sesi aktif, status `is_active`, lalu arahkan ke beranda role atau `/login`. |
| `/login` | `LoginScreen` | Publik (Guest) | Login akun Admin, Petugas, dan Customer (US01). |
| `/register` | `RegisterScreen` | Publik (Guest) | Registrasi mandiri khusus role Customer (US01). |
| `/about` | `AboutScreen` | Semua terautentikasi | Menampilkan identitas lengkap 4 anggota kelompok (AGENTS.md Bab 8). |
| `/customer/home` | `CustomerHomeScreen` | `customer` | Daftar layanan aktif & harga laundry (US03-AC2). |
| `/customer/order/create` | `CreateOrderScreen` | `customer` | Pilih layanan & estimasi, edit draft lokal, metode ambil/antar, GPS/alamat manual (US04, US07). |
| `/customer/orders` | `CustomerOrdersScreen` | `customer` | Riwayat pesanan milik Customer sendiri (US10-AC1). |
| `/customer/orders/:id` | `CustomerOrderDetailScreen` | `customer` | Pantau status, catatan petugas, status bayar, dan foto bukti penyerahan (US06, US08, US09). |
| `/petugas/orders` | `PetugasOrdersScreen` | `petugas` | Antrian pesanan masuk dan aktif (US05, US06). |
| `/petugas/orders/:id` | `PetugasOrderDetailScreen` | `petugas` | Terima/tolak + alasan, catatan & penyesuaian total final, update status, buka Maps, unggah bukti, konfirmasi tunai (US05–US09). |
| `/admin/dashboard` | `AdminDashboardScreen` | `admin` | Ringkasan operasional & rekapitulasi pesanan/pembayaran (PRD 2.1, US09-AC2). |
| `/admin/users` | `AdminUsersScreen` | `admin` | Kelola akun Customer & Petugas, tambah Petugas, ubah/nonaktifkan akun (US02). |
| `/admin/services` | `AdminServicesScreen` | `admin` | Tambah, ubah, dan aktif/nonaktifkan layanan & harga (US03). |
| `/admin/orders` | `AdminOrdersScreen` | `admin` | Pantau semua pesanan & transaksi, hapus pesanan kosong `Menunggu Konfirmasi` (PRD 2.1, 7.2). |

**Alur Navigasi & Pembatasan Akses:** Setelah login, `AuthProvider` membaca `role` dan `is_active` dari tabel `profiles`. Jika `is_active = false`, sesi ditolak/dihentikan. Route Guard di router aplikasi mengarahkan setiap role hanya ke grup route miliknya; seluruh batas akses data tetap ditegakkan oleh **RLS di Supabase** (bukan hanya menyembunyikan tombol/halaman).

---

## 3. Komponen dan Tanggung Jawab Tiap Layer

- **Models (`lib/models/`):** `UserProfile`, `LaundryService`, `Order`, `OrderItem`, `HandoverProof`, `Payment` (immutability + `fromJson`/`toJson`).
- **Repositories (`lib/repositories/`):** `AuthRepository`, `ProfileRepository`, `ServiceRepository`, `OrderRepository`, `StorageRepository`, `PaymentRepository`, `LocationRepository`.
- **Providers (`lib/providers/`):**
  - `AuthProvider`: login, register customer, logout, status sesi & role aktif.
  - `OrderDraftProvider`: menyimpan item & detail pesanan sementara secara lokal sebelum dikirim ke Supabase (memenuhi US04-AC2; setelah dikirim, item dikosongkan dan data masuk DB sebagai `Menunggu Konfirmasi` yang terkunci dari edit Customer sesuai US04-AC3).
  - `OrderProvider`: daftar pesanan per role, detail pesanan, update status berurutan/catatan/penolakan/`final_total` oleh Petugas, hapus pesanan kosong (`Menunggu Konfirmasi`) oleh Admin.
  - `ServiceProvider`, `UserManagementProvider`, `PaymentProvider`, `LocationProvider`: pengelolaan layanan, akun (termasuk pemanggilan Edge Function `admin-create-user`), konfirmasi pembayaran tunai, dan pengambilan koordinat GPS / peluncuran Maps eksternal.
- **Screens (`lib/screens/`):** Terdiri atas folder `auth/`, `customer/`, `petugas/`, `admin/`, `common/` yang hanya membaca state dari `Provider` (`context.watch` / `context.read`) dan tidak memiliki impor `supabase_flutter`.

---

## 4. Rancangan Database

Seluruh harga dan nominal menggunakan `numeric(12, 2)` untuk presisi desimal mata uang.

| Tabel | Kolom Utama & Tipe Data | Key & Constraint |
| :--- | :--- | :--- |
| **`profiles`** | `id uuid`, `email text`, `full_name text`, `phone text?`, `role text`, `is_active bool`, `created_at timestamptz`, `updated_at timestamptz` | PK `id` → FK `auth.users(id)` ON DELETE CASCADE; `email` UNIQUE; `role IN ('admin','petugas','customer')` DEFAULT `'customer'`. |
| **`services`** | `id uuid`, `name text`, `description text?`, `unit text`, `price numeric(12,2)`, `is_active bool`, `created_at`, `updated_at` | PK `id`; `unit` tidak kosong (mis. `kg`, `pcs`); `price >= 0`. |
| **`orders`** | `id uuid`, `customer_id uuid`, `confirmed_by uuid?`, `status text`, `delivery_method text`, `address text?`, `latitude double precision?`, `longitude double precision?`, `customer_notes text?`, `staff_notes text?`, `rejection_reason text?`, `estimated_total numeric(12,2)`, `final_total numeric(12,2)?`, `created_at`, `updated_at` | PK `id`; FK `customer_id` → `profiles(id)` RESTRICT; FK `confirmed_by` → `profiles(id)` SET NULL; CHECK 10 status PRD 6.3 (`Menunggu Konfirmasi` .. `Selesai` + `Ditolak`); CHECK `delivery_method IN ('ambil_sendiri','diantar_petugas')`; CHECK alamat wajib jika `diantar_petugas`; CHECK alasan wajib jika `Ditolak`; CHECK rentang lat/lng & nominal `>= 0`. |
| **`order_items`** | `id uuid`, `order_id uuid`, `service_id uuid`, `service_name text`, `unit_price numeric(12,2)`, `estimated_qty numeric(10,2)`, `actual_qty numeric(10,2)?`, `subtotal numeric(12,2)`, `created_at`, `updated_at` | PK `id`; FK `order_id` → `orders(id)` CASCADE; FK `service_id` → `services(id)` RESTRICT; `service_name`, `unit_price`, dan `subtotal` disnapshot & dihitung otomatis oleh trigger dari `services`; `estimated_qty > 0`; `actual_qty IS NULL OR actual_qty > 0`. |
| **`handover_proofs`** | `id uuid`, `order_id uuid`, `uploaded_by uuid`, `storage_path text`, `uploaded_at timestamptz` | PK `id`; `order_id` UNIQUE FK → `orders(id)` **RESTRICT**; FK `uploaded_by` → `profiles(id)` RESTRICT; CHECK `storage_path` wajib berformat `<order_id>/<filename>`. |
| **`payments`** | `id uuid`, `order_id uuid`, `amount numeric(12,2)`, `method text`, `status text`, `confirmed_by uuid?`, `confirmed_at timestamptz?`, `created_at`, `updated_at` | PK `id`; `order_id` UNIQUE FK → `orders(id)` CASCADE; FK `confirmed_by` → `profiles(id)` SET NULL; `method = 'tunai'`; `status IN ('Belum Dibayar','Sudah Dibayar')`; CHECK `confirmed_by` & `confirmed_at` wajib jika `Sudah Dibayar`. |

**Relasi & Indeks:**
- `profiles (1) ──< orders (N)` via `customer_id` dan `confirmed_by`; `orders (1) ──< order_items (N)`; `services (1) ──< order_items (N)`; `orders (1) ── (0..1) handover_proofs`; `orders (1) ── (1) payments`.
- Indeks dibuat pada: `profiles(role, is_active)`, `services(is_active)`, `orders(customer_id, created_at DESC)`, `orders(status, created_at DESC)`, `order_items(order_id)`, `order_items(service_id)`, `payments(status)`.
- **Integritas Trigger:**
  - `handle_new_user`: membuat profil ber-role `'customer'` saat signup; `guard_profile_update`: melarang non-Admin mengubah `role`/`is_active`/`email` serta melarang Admin menurunkan/menonaktifkan dirinya sendiri.
  - `prepare_order_insert` & `create_initial_payment`: mengunci status awal `'Menunggu Konfirmasi'` (`estimated_total = 0`) dan membuat baris `payments` (`Belum Dibayar`, `tunai`) otomatis.
  - `prepare_order_item_insert`, `guard_order_item_update`, & `sync_order_totals_from_items`: mengambil snapshot harga/nama asli dari `services`, menghitung `subtotal`, lalu menyinkronkan `orders.estimated_total`, `orders.final_total`, dan `payments.amount` (`Belum Dibayar`) menggunakan mekanisme aman `is_internal_sync()`.
  - `guard_order_update`: mengunci detail inti Customer, menegakkan transisi status berurutan (1→9 tanpa melompat/mundur; `Ditolak` hanya dari `Menunggu Konfirmasi`; `ambil_sendiri` melewati `Dalam Pengantaran`; `diantar_petugas` mewajibkan `Dalam Pengantaran`), serta mewajibkan `handover_proofs` **dan** `Sudah Dibayar` sebelum `Selesai`.
  - `guard_order_delete`, `guard_handover_proof_write`, & `guard_payment_update`: membatasi penghapusan hanya untuk pesanan kosong `Menunggu Konfirmasi`, mengunci `uploaded_by`/`order_id` bukti serah terima, dan memastikan konfirmasi pembayaran satu arah (`Belum Dibayar → Sudah Dibayar`) dengan `confirmed_by` & `confirmed_at` otomatis.

---

## 5. Matriks Hak Akses Database (RLS)

Pengguna belum login (`anon`) tidak memiliki akses (`SELECT/INSERT/UPDATE/DELETE`) ke tabel mana pun. Pengguna dengan `is_active = false` hanya dapat membaca baris profilnya sendiri agar aplikasi dapat menampilkan status penonaktifan.

| Tabel / Objek | Admin | Petugas Laundry | Customer |
| :--- | :--- | :--- | :--- |
| **`profiles`** | **S:** semua · **I:** via Edge Fn · **U:** semua · **D:** ✗ *(soft delete)* | **S:** sendiri & customer pemesan · **I:** ✗ · **U:** nama/telp sendiri · **D:** ✗ | **S:** sendiri · **I:** trigger signup · **U:** nama/telp sendiri · **D:** ✗ |
| **`services`** | **S:** semua · **I:** ✓ · **U:** ✓ (incl. `is_active`) · **D:** ✗ *(soft delete)* | **S:** semua · **I/U/D:** ✗ | **S:** `is_active = true` · **I/U/D:** ✗ |
| **`orders`** | **S:** semua · **I/U:** ✗ · **D:** hanya `Menunggu Konfirmasi` kosong *(tanpa item, bukti, & bayar Lunas; `Ditolak` disimpan)* | **S:** semua · **I:** ✗ · **U:** status berurut, catatan, alasan tolak, `final_total` (sblm `Selesai`/`Ditolak`) · **D:** ✗ | **S:** milik sendiri · **I:** milik sendiri (`Menunggu Konfirmasi`) · **U/D:** ✗ |
| **`order_items`** | **S:** semua · **I/U/D:** ✗ *(order yg boleh dihapus tidak punya item)* | **S:** semua · **I:** ✗ · **U:** `actual_qty` (order aktif & belum dibayar) · **D:** ✗ | **S:** milik order sendiri · **I:** order sendiri (`Menunggu Konfirmasi` & layanan aktif) · **U/D:** ✗ |
| **`handover_proofs`** | **S:** semua · **I/U/D:** ✗ *(FK `RESTRICT`)* | **S:** semua · **I:** ✓ · **U:** ✓ (sblm `Selesai`/`Ditolak`) · **D:** ✗ | **S:** milik order sendiri · **I/U/D:** ✗ |
| **`payments`** | **S:** semua · **I/U/D:** ✗ | **S:** semua · **I:** trigger · **U:** hanya `Belum Dibayar → Sudah Dibayar` (nominal terkunci) · **D:** ✗ | **S:** milik order sendiri · **I/U/D:** ✗ |
| **Storage (`handover-proofs`)** | **S:** semua · **I/U/D:** ✗ *(tidak ada policy DELETE)* | **S:** semua · **I:** ✓ · **U:** replace sblm `Selesai`/`Ditolak` · **D:** ✗ | **S:** hanya folder `order_id` miliknya · **I/U/D:** ✗ |

---

## 6. Supabase Storage (Bukti Penyerahan)

- **Bucket:** `handover-proofs` bersifat **privat** (`public = false`), batas ukuran 5 MB, MIME diizinkan `image/jpeg`, `image/png`, `image/webp`.
- **Struktur Path:** `<order_id>/<timestamp>_proof.jpg` dengan kedalaman folder tepat 1 level (`array_length(storage.foldername(name), 1) = 1`) sehingga segmen pertama selalu merujuk ke `orders.id`.
- **Aturan Upload & Akses:** Hanya `petugas` aktif yang dapat mengunggah (`INSERT`/`UPDATE` sebelum pesanan `Selesai`/`Ditolak`). Tidak ada policy `DELETE` untuk peran klien mana pun agar bukti penyerahan tidak terhapus. Customer melihat foto lewat **Signed URL** berdurasi pendek setelah RLS Storage memverifikasi `orders.customer_id = auth.uid()`. Jika unggah gagal, `OrderProvider` mempertahankan state lokal foto dan menyediakan tombol **Coba Lagi** sebelum pesanan dapat ditandai `Selesai` (US08-AC3, PRD 7.6).

---

## 7. GPS dan Alamat Manual

- **Geolocator (`US07-AC1`):** Pada `CreateOrderScreen`, Customer dapat menekan tombol *"Gunakan Lokasi Saat Ini"*. `LocationRepository` memeriksa status layanan GPS dan izin lokasi (`LocationPermission`). Jika diizinkan, koordinat `latitude` dan `longitude` diambil dan disimpan ke `orders`.
- **Fallback Alamat Manual (`US07-AC2`, PRD 7.4):** Jika izin GPS ditolak atau layanan lokasi mati, aplikasi menampilkan pesan informasi dan tetap mengizinkan Customer mengisi `address` secara manual (`latitude` & `longitude` bernilai `NULL`). Untuk metode `diantar_petugas`, kolom `address` wajib terisi.
- **Membuka Maps (`US07-AC3`):** Petugas membuka titik koordinat (`geo:` / URL Google Maps dengan `latitude,longitude`, atau kueri `address` jika koordinat kosong) melalui `url_launcher` ke aplikasi Maps eksternal (tanpa peta interaktif di dalam aplikasi sesuai PRD 3.2).

---

## 8. Konfigurasi Supabase dan Pembuatan Akun Petugas

- Kredensial koneksi hanya menggunakan `SUPABASE_URL` dan `SUPABASE_PUBLISHABLE_KEY` (atau `SUPABASE_ANON_KEY`) yang dibaca terlebih dahulu dari `--dart-define` jika tersedia, lalu dari berkas `.env` di root proyek melalui aset Flutter (`rootBundle`). **`service_role key` dilarang keras** ada di kode maupun aset Flutter.
- Berkas `.env` diabaikan oleh `.gitignore` sehingga tidak ikut ter-commit ke GitHub. Repository menyediakan `.env.example` sebagai template kosong agar setiap anggota kelompok dapat menyalinnya menjadi `.env` setelah melakukan `git clone`.
- Pembuatan akun **Petugas Laundry** oleh Admin (US02-AC1) dilakukan melalui Supabase Edge Function `admin-create-user` yang memverifikasi JWT pemanggil ber-role `admin` aktif, lalu memanggil Admin Auth API menggunakan `SUPABASE_SERVICE_ROLE_KEY` di lingkungan server Supabase.

---

## 9. Package yang Dibutuhkan

| Package | Alasan Penggunaan | Keterkaitan User Story / PRD |
| :--- | :--- | :--- |
| `provider` | Manajemen state reaktif antara Screen dan Repository (`AGENTS.md` Bab 3). | Seluruh US (US01–US10), draft lokal US04-AC2 |
| `supabase_flutter` | Klien resmi Auth, PostgreSQL (PostgREST), Storage privat, dan Edge Functions. | US01–US10, PRD 6.5 & 6.6 |
| `geolocator` | Memeriksa izin lokasi dan mengambil koordinat GPS perangkat. | US07-AC1, US07-AC2, PRD 7.4 |
| `url_launcher` | Membuka koordinat atau alamat Customer di aplikasi Maps eksternal. | US07-AC3, PRD 3.1 & 3.2 |
| `image_picker` | Mengambil foto bukti penyerahan dari kamera atau galeri & cek izin kamera. | US08-AC1, US08-AC3, PRD 7.5 |
| `connectivity_plus` | Mendeteksi putusnya koneksi internet untuk menampilkan panduan troubleshooting. | PRD 3.1, 4.2, 7.1 |

*(Seluruh penambahan package ke `pubspec.yaml` menunggu persetujuan kelompok pada tahap implementasi.)*

---

## 10. Panduan Menjalankan, Menguji, dan Build Aplikasi

1. **Konfigurasi:** Siapkan proyek Supabase, jalankan migration `supabase/migrations/001_init.sql`, dan deploy Edge Function `admin-create-user` (untuk pembuatan akun Petugas). Setelah `git clone`, salin `.env.example` menjadi `.env` di root proyek lalu isi `SUPABASE_URL` dan `SUPABASE_PUBLISHABLE_KEY` (atau `SUPABASE_ANON_KEY`):
   ```bash
   cp .env.example .env
   ```
   *(Di Windows PowerShell dapat menggunakan `Copy-Item .env.example .env`. Karena `.env` terdaftar sebagai aset di `pubspec.yaml`, pastikan berkas `.env` sudah dibuat sebelum menjalankan `flutter run` atau `flutter build`.)*
2. **Menjalankan Aplikasi:**
   ```bash
   flutter pub get
   flutter run
   ```
   Untuk override nilai `.env` saat build/run, `--dart-define` tetap didukung:
   ```bash
   flutter run --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>
   ```
3. **Menjalankan Pengujian & Analisis:**
   ```bash
   flutter analyze
   flutter test
   ```
4. **Build APK Android:**
   ```bash
   flutter build apk --release
   ```
   Atau dengan parameter eksplisit `--dart-define` apabila ingin menimpa nilai pada `.env`.
