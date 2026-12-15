# PRODUCT REQUIREMENTS DOCUMENT (PRD)

## Aplikasi LaundryTrack

### 1. Deskripsi dan Tujuan Produk

LaundryTrack merupakan aplikasi berbasis mobile yang dikembangkan menggunakan Flutter dan Supabase untuk membantu proses pemesanan, pengelolaan, dan pemantauan layanan laundry.

Aplikasi ini bertujuan untuk:

1. Memudahkan Customer melakukan pemesanan dan memantau perkembangan laundry.
2. Membantu Petugas Laundry mengelola pesanan dan menjalankan proses operasional.
3. Memudahkan Admin mengelola akun pengguna, layanan, harga, serta memantau pesanan dan transaksi.
4. Menyediakan informasi lokasi dan foto bukti penyerahan laundry.
5. Membantu pencatatan pembayaran tunai agar transaksi lebih terorganisasi.

### 2. Pengguna dan Role

LaundryTrack memiliki tiga role dengan hak akses berbeda.

**2.1 Admin**

- Mengelola akun Customer dan Petugas Laundry.
- Menambahkan, mengubah, dan menonaktifkan akun pengguna.
- Mengelola daftar layanan dan harga laundry.
- Melihat seluruh data pesanan.
- Memantau status pesanan dan transaksi pembayaran.
- Melihat rekapitulasi pesanan dan pembayaran.

**2.2 Petugas Laundry**

- Melihat pesanan yang masuk.
- Memeriksa dan menerima atau menolak pesanan.
- Memberikan serta memperbarui catatan pesanan.
- Melihat informasi dan lokasi Customer.
- Memproses laundry dan memperbarui status pesanan.
- Mengunggah foto bukti penyerahan.
- Menerima dan mengonfirmasi pembayaran tunai.

**2.3 Customer**

- Melakukan registrasi dan login.
- Melihat layanan dan harga laundry.
- Membuat pesanan.
- Menentukan metode pengambilan hasil laundry.
- Memasukkan alamat dan titik lokasi.
- Melihat status serta catatan pesanan.
- Melihat riwayat dan foto bukti penyerahan.
- Melakukan pembayaran tunai kepada Petugas.

### 3. Ruang Lingkup Produk

**3.1 Fitur yang Termasuk (In Scope)**

- Registrasi dan login pengguna.
- Pengaturan hak akses berdasarkan tiga role.
- Pengelolaan akun oleh Admin.
- Pengelolaan layanan dan harga oleh Admin.
- Pembuatan serta pengelolaan pesanan Customer.
- Pemeriksaan, penerimaan, dan penolakan pesanan oleh Petugas.
- Pemberian catatan terkait pesanan.
- Pengelolaan status proses laundry.
- Pemilihan pengambilan sendiri atau pengantaran oleh Petugas.
- Penggunaan GPS dan alamat manual.
- Pembukaan lokasi Customer melalui aplikasi Maps.
- Pengunggahan foto bukti penyerahan oleh Petugas.
- Penyimpanan foto menggunakan Supabase Storage.
- Riwayat dan pemantauan pesanan Customer.
- Pencatatan dan konfirmasi pembayaran tunai.
- Pemantauan pesanan dan pembayaran oleh Admin.
- Penanganan gangguan koneksi dan kegagalan unggah foto.

**3.2 Fitur yang Tidak Termasuk (Out of Scope)**

- Pembayaran online atau payment gateway.
- Penggunaan peta interaktif langsung di dalam aplikasi.
- Fitur penjemputan pakaian dari rumah Customer menuju toko laundry.
- Fitur pelacakan posisi Petugas secara real-time.
- Integrasi dengan layanan kurir pihak ketiga.

### 4. Kebutuhan Nonfungsional

1. **Keamanan:** Sistem harus menerapkan autentikasi dan pembatasan akses berdasarkan role. Customer tidak boleh melihat pesanan milik Customer lain.
2. **Keandalan:** Sistem harus memberikan penanganan ketika koneksi internet terputus atau proses pengunggahan foto mengalami kegagalan.
3. **Kemudahan Penggunaan:** Antarmuka harus mudah dipahami oleh Admin, Petugas Laundry, dan Customer.
4. **Kinerja:** Sistem diharapkan dapat menampilkan data pesanan dan layanan tanpa waktu tunggu yang berlebihan selama koneksi tersedia.
5. **Privasi:** Informasi akun, alamat, lokasi, pesanan, dan pembayaran hanya dapat diakses oleh pengguna yang memiliki kewenangan.

### 5. User Stories dan Acceptance Criteria

#### US01 — Autentikasi Pengguna

Sebagai pengguna, saya ingin melakukan login agar dapat mengakses fitur sesuai role saya.

- **US01-AC1:** Given pengguna memiliki akun, When memasukkan kredensial yang benar, Then sistem mengizinkan pengguna masuk.
- **US01-AC2:** Given kredensial tidak valid, When pengguna mencoba login, Then sistem menampilkan pesan kesalahan.

#### US02 — Pengelolaan Akun

Sebagai Admin, saya ingin mengelola akun Customer dan Petugas agar data pengguna terorganisasi.

- **US02-AC1:** Given Admin telah login, When Admin menambahkan akun Petugas, Then akun tersebut tersimpan dalam sistem.
- **US02-AC2:** Given terdapat akun pengguna, When Admin mengubah atau menonaktifkan akun, Then sistem memperbarui data akun tersebut.

#### US03 — Pengelolaan Layanan

Sebagai Admin, saya ingin mengelola layanan dan harga agar Customer mendapatkan informasi layanan yang tersedia.

- **US03-AC1:** Given Admin telah login, When Admin menambahkan atau mengubah layanan, Then perubahan ditampilkan pada daftar layanan.
- **US03-AC2:** Given layanan tersedia, When Customer membuka daftar layanan, Then sistem menampilkan informasi layanan dan harganya.

#### US04 — Pembuatan Pesanan

Sebagai Customer, saya ingin membuat pesanan agar dapat menggunakan layanan laundry.

- **US04-AC1:** Given Customer telah login, When Customer mengisi data pesanan yang valid dan mengirimkannya, Then sistem menyimpan pesanan dengan status Menunggu Konfirmasi.
- **US04-AC2:** Given pesanan belum dikirim, When Customer mengubah detail pesanan, Then sistem memperbarui detail tersebut.
- **US04-AC3:** Given pesanan telah dikirim, When Customer mencoba mengubah detail pesanan, Then sistem menolak perubahan tersebut.

#### US05 — Pemeriksaan dan Konfirmasi Pesanan

Sebagai Petugas, saya ingin memeriksa pesanan agar pesanan dapat diterima atau ditolak sesuai kondisi operasional.

- **US05-AC1:** Given terdapat pesanan baru, When Petugas menerima pesanan, Then status pesanan berubah menjadi Dikonfirmasi.
- **US05-AC2:** Given pesanan tidak dapat diterima, When Petugas menolak pesanan, Then sistem menyimpan status Ditolak beserta alasan penolakan.
- **US05-AC3:** Given pesanan telah dikirim, When Petugas memperbarui catatan, Then sistem menyimpan catatan terbaru tanpa mengubah detail utama pesanan.

#### US06 — Pengelolaan Proses Laundry

Sebagai Petugas, saya ingin memperbarui status pesanan agar Customer dapat mengetahui perkembangan laundry.

- **US06-AC1:** Given pesanan telah dikonfirmasi, When Petugas memperbarui status sesuai proses pengerjaan, Then sistem menyimpan status terbaru.
- **US06-AC2:** Given status pesanan berubah, When Customer membuka detail pesanan, Then sistem menampilkan status terbaru.

#### US07 — Pengelolaan Lokasi

Sebagai Customer, saya ingin memasukkan alamat dan titik lokasi agar Petugas dapat mengetahui lokasi pengantaran.

- **US07-AC1:** Given izin lokasi diberikan, When Customer menggunakan fitur GPS, Then sistem mengambil koordinat lokasi perangkat.
- **US07-AC2:** Given izin GPS ditolak, When Customer memasukkan alamat secara manual, Then sistem tetap menyimpan informasi alamat tersebut.
- **US07-AC3:** Given pesanan memiliki informasi lokasi, When Petugas membuka lokasi pesanan, Then sistem dapat mengarahkan Petugas ke aplikasi Maps.

#### US08 — Bukti Penyerahan Laundry

Sebagai Petugas, saya ingin mengunggah foto bukti penyerahan agar proses penyerahan dapat didokumentasikan.

- **US08-AC1:** Given laundry telah diserahkan kepada Customer, When Petugas mengambil dan mengunggah foto, Then foto tersimpan di Supabase Storage dan terhubung dengan pesanan.
- **US08-AC2:** Given foto bukti telah tersimpan, When Customer membuka riwayat pesanan, Then Customer dapat melihat foto tersebut.
- **US08-AC3:** Given foto bukti belum berhasil diunggah, When proses penyerahan belum memiliki bukti, Then pesanan tidak dapat dinyatakan selesai.

#### US09 — Pembayaran Tunai

Sebagai Petugas, saya ingin mencatat pembayaran tunai agar transaksi pesanan terdokumentasi.

- **US09-AC1:** Given Customer melakukan pembayaran tunai, When Petugas mengonfirmasi pembayaran, Then status pembayaran berubah menjadi Sudah Dibayar.
- **US09-AC2:** Given pembayaran telah dikonfirmasi, When Admin membuka informasi transaksi, Then sistem menampilkan data pembayaran.
- **US09-AC3:** Given pembayaran belum dikonfirmasi, When Customer melihat detail pesanan, Then sistem menampilkan status Belum Dibayar.

#### US10 — Riwayat dan Pembatasan Akses Pesanan

Sebagai Customer, saya ingin melihat riwayat pesanan milik saya sendiri agar informasi pesanan tetap terjaga.

- **US10-AC1:** Given Customer telah login, When membuka riwayat pesanan, Then sistem hanya menampilkan pesanan miliknya.
- **US10-AC2:** Given Customer mencoba mengakses pesanan Customer lain, When sistem memeriksa hak akses, Then akses ditolak.
- **US10-AC3:** Given Admin atau Petugas telah login, When membuka data pesanan sesuai kewenangannya, Then sistem menampilkan data yang diizinkan.

### 6. Aturan Bisnis

**6.1 Aturan Perubahan Pesanan**

- Detail pesanan dapat diubah selama pesanan belum dikirim oleh Customer.
- Setelah pesanan dikirim, Customer tidak dapat mengubah detail pesanan.
- Petugas dapat memperbarui catatan pesanan tanpa mengubah detail utama pesanan.

**6.2 Aturan Metode Layanan**

- Customer mengantarkan pakaian ke toko laundry.
- Setelah proses pengerjaan selesai, Customer dapat mengambil laundry sendiri di toko atau memilih layanan pengantaran oleh Petugas ke lokasi Customer.
- Penjemputan pakaian dari rumah Customer menuju toko laundry tidak termasuk ruang lingkup versi pertama.

**6.3 Aturan Status Pesanan**

Urutan status pesanan yang direncanakan:

1. Menunggu Konfirmasi.
2. Dikonfirmasi.
3. Menunggu Diantar ke Laundry.
4. Diterima Laundry.
5. Sedang Diproses.
6. Siap Diambil / Siap Diantar.
7. Dalam Pengantaran (jika menggunakan layanan pengantaran).
8. Diserahkan.
9. Selesai.

Pesanan juga dapat memiliki status Ditolak apabila tidak dapat diterima oleh Petugas, disertai alasan penolakan.

**6.4 Aturan Pembayaran**

- Pembayaran dilakukan secara tunai kepada Petugas.
- Pembayaran dilakukan ketika laundry diserahkan kepada Customer.
- Petugas bertanggung jawab mengonfirmasi pembayaran melalui aplikasi.
- Status pembayaran terdiri atas Belum Dibayar dan Sudah Dibayar.
- Status pembayaran dicatat secara terpisah dari status proses pesanan.

**6.5 Aturan Bukti Penyerahan**

- Foto bukti penyerahan wajib diambil dan diunggah oleh Petugas.
- Foto disimpan menggunakan Supabase Storage.
- Customer hanya dapat melihat foto bukti penyerahan miliknya sendiri.

**6.6 Aturan Kepemilikan Data**

- Customer hanya dapat melihat dan mengelola data pesanan miliknya sesuai hak akses.
- Petugas dapat mengakses data yang dibutuhkan untuk kegiatan operasional.
- Admin memiliki kewenangan untuk melihat dan mengelola data sesuai fungsi administrasinya.

### 7. Penanganan Kondisi Khusus dan Kesalahan

1. **Koneksi Internet Terputus:** Sistem menyediakan informasi gangguan dan panduan troubleshooting agar pengguna mengetahui tindakan yang perlu dilakukan ketika koneksi terputus.
2. **Data Pesanan atau Layanan Kosong:** Sistem menampilkan kondisi data kosong. Admin dapat memeriksa dan menghapus data pesanan kosong yang tidak diperlukan.
3. **Data Pesanan Tidak Valid:** Petugas dapat menolak pesanan yang tidak memenuhi ketentuan dengan menyertakan alasan penolakan.
4. **Izin GPS Ditolak:** Customer tetap dapat memasukkan alamat secara manual agar Petugas dapat mengetahui lokasi pengantaran.
5. **Izin Kamera Ditolak:** Pengguna akan mendapatkan pemberitahuan bahwa izin kamera harus diaktifkan untuk mengambil foto bukti penyerahan laundry.
6. **Foto Gagal Diunggah:** Sistem menyediakan penanganan atau troubleshooting pada proses penyimpanan agar Petugas dapat mencoba kembali pengunggahan foto.
7. **Akses Pesanan Customer Lain:** Sistem harus menolak akses Customer terhadap pesanan milik pengguna lain. Admin dan Petugas dapat mengakses data sesuai kewenangannya.

### 8. Catatan Pengembangan

PRD ini menjadi acuan kebutuhan pengembangan aplikasi LaundryTrack pada versi pertama. Implementasi fitur dilakukan berdasarkan ruang lingkup, user stories, acceptance criteria, dan aturan bisnis yang telah disepakati oleh kelompok.

Detail teknis untuk troubleshooting koneksi internet dan kegagalan unggah foto akan ditentukan pada tahap perancangan dan implementasi sistem.

**Status Dokumen: Draf PRD untuk ditinjau dan disetujui oleh seluruh anggota kelompok.**
