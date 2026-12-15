# AGENTS.md - LaundryTrack

## 1. Konteks Proyek

LaundryTrack adalah aplikasi mobile untuk membantu proses pemesanan dan pengelolaan layanan laundry. Aplikasi dikembangkan menggunakan Flutter dan Dart dengan Supabase sebagai backend dan database.

Aplikasi memiliki tiga role pengguna:

- **Admin:** Mengelola akun pengguna, layanan, harga, pesanan, dan memantau transaksi.
- **Petugas Laundry:** Mengelola pesanan, memproses laundry, memperbarui status, mengunggah bukti penyerahan, dan mengonfirmasi pembayaran tunai.
- **Customer:** Melihat layanan, membuat pesanan, memberikan informasi lokasi, memantau status, dan melihat riwayat serta bukti penyerahan.

Dokumen acuan yang wajib dibaca:

- `docs/PRD.md` - kebutuhan dan ruang lingkup produk.
- `docs/ARCHITECTURE.md` - rancangan arsitektur dan database.
- `docs/TASKS.md` - daftar pekerjaan dan pembagian tugas.

Jika terdapat perbedaan antara instruksi pengguna dan dokumen proyek, hentikan perubahan dan minta klarifikasi terlebih dahulu.

## 2. Aturan Cara Kerja Agen AI

1. Kerjakan hanya satu task dalam satu permintaan.
2. Jangan mengubah file di luar cakupan task yang sedang dikerjakan.
3. Sebelum melakukan perubahan besar, buat rencana dan jelaskan file yang akan terdampak.
4. Gunakan solusi paling sederhana yang memenuhi kebutuhan PRD.
5. Jangan menambahkan package atau dependency baru tanpa persetujuan mahasiswa.
6. Jangan membuat fitur yang tidak tercantum dalam PRD atau TASKS.
7. Jangan menghapus atau menimpa perubahan yang sudah dibuat anggota kelompok lain tanpa persetujuan.
8. Jelaskan perubahan yang dilakukan agar mahasiswa memahami kode dan keputusan teknisnya.
9. Jangan melakukan commit secara otomatis. Tunggu persetujuan mahasiswa.

## 3. Teknologi yang Digunakan

- Flutter sebagai framework aplikasi mobile.
- Dart sebagai bahasa pemrograman.
- Provider untuk pengelolaan state.
- Supabase untuk autentikasi, database, dan penyimpanan file.
- Supabase Storage untuk foto bukti penyerahan laundry.

Penggunaan teknologi atau package tambahan harus mendapatkan persetujuan mahasiswa terlebih dahulu.

## 4. Arsitektur Wajib

Seluruh implementasi harus mengikuti pola:

**Screen → Provider → Repository → Supabase**

Ketentuan:

- Screen bertanggung jawab terhadap tampilan dan interaksi pengguna.
- Provider mengelola state dan logika penghubung antara Screen dan Repository.
- Repository menangani proses pengambilan dan pengiriman data.
- Supabase digunakan sebagai backend untuk autentikasi, database, dan penyimpanan file.

Screen tidak boleh mengakses Supabase secara langsung.

## 5. Aturan Keamanan

1. Jangan menuliskan API key rahasia, password, token, atau kredensial ke dalam kode maupun repository.
2. `service_role key` dilarang digunakan di aplikasi Flutter.
3. Aplikasi hanya menggunakan Supabase URL dan anon/publishable key melalui konfigurasi yang aman.
4. Hak akses data wajib ditegakkan di backend menggunakan Row Level Security (RLS).
5. Jangan hanya mengandalkan penyembunyian tombol atau halaman untuk membatasi hak akses.
6. Pengguna tidak boleh mengubah role atau hak aksesnya sendiri.
7. Customer hanya boleh mengakses data pesanan miliknya.
8. Petugas hanya boleh mengakses data yang diizinkan oleh kebijakan aplikasi.
9. Akses Admin harus mengikuti kebijakan yang ditetapkan dalam arsitektur dan database.
10. Supabase Storage harus memiliki aturan akses yang sesuai untuk foto bukti penyerahan.

## 6. Aturan Git dan Kolaborasi

1. Satu task dikerjakan dalam satu commit atau Pull Request.
2. Pesan commit wajib mencantumkan ID task.
3. Commit hanya dilakukan setelah mahasiswa memeriksa dan menyetujui hasil pekerjaan.
4. Jangan melakukan commit terhadap kode yang belum dipahami atau belum diuji.
5. Jangan mengubah pekerjaan anggota lain tanpa koordinasi.
6. Setiap anggota menggunakan akun GitHub masing-masing untuk menunjukkan kontribusinya.

Contoh pesan commit:

`T01: implementasi autentikasi pengguna`

## 7. Definition of Done

Sebuah task dinyatakan selesai apabila:

1. Implementasi sesuai dengan user story dan acceptance criteria pada PRD.
2. `flutter analyze` berhasil dijalankan tanpa masalah yang belum dijelaskan.
3. Pengujian relevan menggunakan `flutter test` telah dilakukan.
4. Aplikasi berhasil dijalankan dan diperiksa pada perangkat.
5. Acceptance criteria dari task telah diuji.
6. Kondisi loading, data kosong, dan kegagalan koneksi ditangani sesuai kebutuhan.
7. Catatan AI-log telah ditambahkan.
8. Mahasiswa memahami perubahan kode yang dibuat.
9. Risiko atau bagian yang belum diuji dilaporkan secara jelas.

## 8. Identitas Anggota Kelompok

Halaman About aplikasi wajib menampilkan seluruh identitas anggota berikut:

| No. | NIM        | Nama                         |
| --- | ---------- | ---------------------------- |
| 1   | 2415051014 | Gede Supadma                 |
| 2   | 2415051104 | Putu Agus Dedy Putra Adnyana |
| 3   | 2415051085 | Komang Candra Aryadinata     |
| 4   | 2415051008 | I Putu Eka Bawa Utama        |

## 9. Aturan Wajib Pencatatan AI-Log (Otomatis oleh Agen)

Setiap kali selesai mengerjakan satu task, fitur, atau perbaikan bug:

1. Agen WAJIB otomatis menambahkan catatan baru (append, jangan hapus catatan lama) ke berkas `docs/ai-log/<NIM_atau_Nama>.md`.
2. Isi setiap catatan wajib singkat dan memuat:
   - Tanggal & ID Task (misal: `2026-12-10 | T03 - Form Laporan`)
   - Prompt Asli: (salin persis perintah pengguna apa adanya, jangan diubah)
   - Tindakan Agen: (maks. 4 baris: ringkasan solusi & daftar file yang diubah)
   - Verifikasi Mahasiswa: [diisi mahasiswa setelah cek di HP & paham kodenya]
3. Dilarang menulis API key, token, atau password ke dalam ai-log.

**Catatan:** Jika anggota menggunakan AI versi web browser seperti ChatGPT atau Gemini Web, format catatan yang sama harus ditempel secara manual ke berkas `docs/ai-log/<NIM>.md` sebelum commit.

## 10. Larangan Implementasi Sebelum Perencanaan Disetujui

Sebelum `docs/ARCHITECTURE.md`, migration database, dan `docs/TASKS.md` disepakati oleh kelompok, agen tidak boleh membuat implementasi fitur aplikasi.

Agen hanya boleh membantu menyusun dokumen perencanaan, menjelaskan rancangan, dan melakukan audit terhadap hasilnya.
