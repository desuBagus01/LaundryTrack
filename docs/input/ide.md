# IDE AWAL APLIKASI LAUNDRYTRACK

## 1. Gambaran Umum Aplikasi

LaundryTrack merupakan aplikasi berbasis mobile yang dikembangkan untuk membantu proses pemesanan dan pengelolaan layanan laundry. Aplikasi ini dirancang agar pelanggan dapat melakukan pemesanan laundry, memperoleh informasi mengenai perkembangan pesanan, serta melihat bukti penyerahan laundry. Di sisi lain, aplikasi menyediakan fitur pengelolaan bagi Admin dan Petugas Laundry untuk mendukung kegiatan administrasi dan operasional.

Aplikasi LaundryTrack dikembangkan menggunakan Flutter dengan bahasa pemrograman Dart dan menggunakan Supabase sebagai layanan backend untuk pengelolaan data serta penyimpanan foto.

LaundryTrack ditargetkan dapat digunakan pada perangkat Android dan iOS.

## 2. Pengguna dan Role Aplikasi

LaundryTrack memiliki tiga jenis pengguna, yaitu Admin, Petugas Laundry, dan Customer. Setiap role memiliki hak akses dan tanggung jawab yang berbeda sesuai dengan kebutuhan penggunaan aplikasi.

### 2.1 Admin

Admin merupakan pengguna yang bertanggung jawab terhadap pengelolaan utama aplikasi, termasuk mengelola akun pengguna dan memantau kegiatan laundry. Hak dan aktivitas Admin meliputi:

- Melakukan login ke aplikasi.
- Mengelola akun Customer dan Petugas Laundry.
- Menambahkan akun Petugas Laundry.
- Melihat, mengubah, dan menonaktifkan akun pengguna sesuai kebutuhan.
- Mengelola daftar layanan dan harga laundry.
- Melihat seluruh data pesanan yang masuk.
- Memantau perkembangan dan status pesanan laundry.
- Melihat informasi transaksi dan pembayaran.
- Memantau aktivitas operasional Petugas Laundry.
- Melihat rekapitulasi data pesanan dan pembayaran.

### 2.2 Petugas Laundry

Petugas Laundry merupakan pengguna yang bertanggung jawab terhadap kegiatan operasional laundry, mulai dari pemeriksaan pesanan hingga penyerahan laundry kepada pelanggan. Hak dan aktivitas Petugas Laundry meliputi:

- Melakukan login ke aplikasi.
- Melihat pesanan pelanggan yang masuk.
- Memeriksa dan mengonfirmasi pesanan.
- Menerima atau menolak pesanan dengan memberikan alasan penolakan.
- Memberikan catatan terkait pesanan pelanggan, seperti informasi harga atau estimasi pengerjaan.
- Melihat informasi pelanggan dan lokasi penjemputan atau pengantaran.
- Memproses pesanan laundry.
- Memperbarui status pesanan sesuai perkembangan proses pengerjaan.
- Mengambil dan mengunggah foto sebagai bukti penyerahan laundry kepada pelanggan.
- Menerima pembayaran tunai secara langsung dari pelanggan.
- Mengonfirmasi pembayaran yang telah diterima melalui aplikasi.

### 2.3 Customer

Customer merupakan pengguna yang menggunakan aplikasi untuk melakukan pemesanan dan memantau layanan laundry. Hak dan aktivitas Customer meliputi:

- Melakukan registrasi dan login.
- Melihat daftar layanan laundry beserta harga yang tersedia.
- Memilih layanan laundry.
- Membuat pesanan laundry.
- Menentukan metode pengambilan atau pengantaran laundry.
- Memberikan informasi alamat atau lokasi penjemputan dan pengantaran.
- Menggunakan fitur lokasi saat ini untuk membantu menentukan titik lokasi.
- Memantau perkembangan status pesanan.
- Melihat catatan dari Petugas Laundry terkait pesanan.
- Melihat riwayat pesanan.
- Melihat foto bukti penyerahan laundry melalui riwayat pesanan.
- Melakukan pembayaran secara langsung kepada Petugas Laundry ketika laundry diserahkan.

## 3. Permasalahan yang Ingin Diselesaikan

Pengelolaan layanan laundry membutuhkan pencatatan pesanan, informasi layanan, dan data transaksi yang terorganisasi. Pelanggan juga membutuhkan kemudahan dalam melakukan pemesanan serta memperoleh informasi mengenai perkembangan pesanannya.

Selain itu, diperlukan proses konfirmasi pesanan agar Petugas Laundry dapat memeriksa permintaan pelanggan sebelum pesanan dikerjakan. Informasi lokasi juga dibutuhkan untuk mendukung layanan penjemputan dan pengantaran laundry.

Di sisi pengelolaan, diperlukan pembagian hak akses antara Admin dan Petugas Laundry. Admin bertanggung jawab terhadap pengelolaan akun, layanan, dan pemantauan kegiatan laundry, sedangkan Petugas Laundry berfokus pada pelaksanaan proses operasional.

Di sisi lain, diperlukan dokumentasi sebagai bukti bahwa pesanan laundry telah diserahkan kepada pelanggan serta pencatatan pembayaran untuk membantu pengelolaan transaksi.

## 4. Tujuan Pengembangan Aplikasi

Pengembangan aplikasi LaundryTrack bertujuan untuk:

1. Memudahkan Customer dalam melakukan pemesanan layanan laundry melalui aplikasi.
2. Membantu Customer memantau perkembangan status pesanan secara terstruktur.
3. Membantu Petugas Laundry dalam memeriksa, mengelola, dan memperbarui status pesanan.
4. Memudahkan Admin dalam mengelola akun Customer dan Petugas Laundry serta informasi layanan laundry.
5. Membantu pengelolaan data pesanan dan pembayaran secara lebih terorganisasi.
6. Menyediakan informasi lokasi untuk mendukung proses penjemputan dan pengantaran laundry.
7. Menyediakan foto sebagai bukti penyerahan laundry kepada Customer.

## 5. Data yang Dikelola Aplikasi

Data yang direncanakan untuk dikelola dalam aplikasi LaundryTrack meliputi:

1. **Data pengguna:** Informasi akun Admin, Petugas Laundry, dan Customer, termasuk identitas serta hak akses berdasarkan role.
2. **Data layanan:** Nama layanan, deskripsi, dan harga laundry.
3. **Data pesanan:** Informasi pelanggan, layanan yang dipilih, tanggal, dan detail pesanan.
4. **Data catatan pesanan:** Informasi atau keterangan yang diberikan Petugas Laundry ketika memeriksa dan mengonfirmasi pesanan pelanggan.
5. **Data lokasi:** Alamat serta koordinat latitude dan longitude yang digunakan untuk kebutuhan penjemputan atau pengantaran.
6. **Data foto bukti penyerahan:** Foto yang diambil dan diunggah oleh Petugas Laundry ketika laundry diserahkan kepada pelanggan. Foto dikaitkan dengan ID pesanan dan disimpan menggunakan Supabase Storage.
7. **Data status pesanan:** Informasi perkembangan proses laundry mulai dari pesanan diterima hingga selesai.
8. **Data pembayaran:** Informasi ID pesanan, nominal pembayaran, metode pembayaran tunai, status pembayaran, waktu konfirmasi, dan identitas Petugas Laundry yang mengonfirmasi.

## 6. Fitur Utama Aplikasi

Fitur awal yang direncanakan dalam pengembangan LaundryTrack meliputi:

- Registrasi dan login pengguna.
- Pengelolaan hak akses berdasarkan tiga role, yaitu Admin, Petugas Laundry, dan Customer.
- Pengelolaan akun pengguna oleh Admin.
- Pengelolaan daftar layanan dan harga laundry oleh Admin.
- Pembuatan dan pengelolaan pesanan oleh Customer.
- Pemeriksaan dan konfirmasi pesanan oleh Petugas Laundry.
- Pemberian catatan dari Petugas Laundry terkait pesanan.
- Pemilihan metode pengambilan atau pengantaran.
- Penggunaan GPS untuk menentukan titik lokasi pelanggan.
- Membuka lokasi pelanggan melalui aplikasi Maps.
- Pemantauan status dan riwayat pesanan.
- Pembaruan status pesanan oleh Petugas Laundry.
- Pengambilan dan pengunggahan foto bukti penyerahan laundry oleh Petugas Laundry.
- Penyimpanan foto bukti penyerahan menggunakan Supabase Storage.
- Penampilan foto bukti penyerahan pada riwayat pesanan Customer.
- Pencatatan pembayaran tunai.
- Konfirmasi pembayaran yang diterima secara langsung oleh Petugas Laundry.
- Pemantauan data pesanan dan pembayaran oleh Admin.

## 7. Batasan Aplikasi

Batasan awal pengembangan LaundryTrack adalah sebagai berikut:

1. Aplikasi memiliki tiga role, yaitu Admin, Petugas Laundry, dan Customer.
2. Admin bertanggung jawab terhadap pengelolaan akun pengguna, layanan, serta pemantauan data pesanan dan pembayaran.
3. Petugas Laundry berfokus pada kegiatan operasional, termasuk pemeriksaan pesanan, pemrosesan laundry, pembaruan status, penyerahan laundry, dan konfirmasi pembayaran.
4. Customer dapat melakukan registrasi secara mandiri, sedangkan pengelolaan akun Petugas Laundry dilakukan oleh Admin.
5. Setiap pesanan harus melalui proses pemeriksaan dan konfirmasi oleh Petugas Laundry sebelum diproses.
6. Pembayaran dilakukan secara tunai dan langsung kepada Petugas Laundry ketika laundry diserahkan kepada pelanggan.
7. Pembayaran dapat dilakukan di lokasi laundry ketika pelanggan mengambil pesanan atau di lokasi pelanggan ketika Petugas Laundry mengantarkan laundry.
8. Aplikasi tidak menyediakan pembayaran online maupun integrasi payment gateway.
9. Fitur lokasi menggunakan layanan lokasi perangkat melalui Flutter dan dapat membuka aplikasi Maps eksternal.
10. Apabila akses GPS tidak tersedia atau tidak diizinkan, pelanggan tetap dapat memasukkan alamat secara manual.
11. Foto bukti penyerahan hanya diambil dan diunggah oleh Petugas Laundry. Customer hanya dapat melihat foto tersebut melalui riwayat pesanan.
12. Foto bukti penyerahan disimpan menggunakan Supabase Storage.
13. Aplikasi dikembangkan untuk perangkat Android dan iOS.
14. Pengembangan disesuaikan dengan ruang lingkup dan waktu pengerjaan proyek.

## 8. Keputusan dan Mekanisme Pengembangan Awal

Berdasarkan hasil diskusi kelompok, beberapa keputusan awal mengenai mekanisme operasional aplikasi LaundryTrack adalah sebagai berikut.

### 8.1 Pengelolaan Role dan Hak Akses

Aplikasi LaundryTrack menggunakan tiga role dengan hak akses yang berbeda.

1. **Admin:** Mengelola akun Customer dan Petugas Laundry, mengelola layanan dan harga, serta memantau data pesanan dan pembayaran.
2. **Petugas Laundry:** Menjalankan kegiatan operasional, seperti memeriksa pesanan, memproses laundry, memperbarui status, mengunggah foto bukti penyerahan, dan mengonfirmasi pembayaran.
3. **Customer:** Melakukan pemesanan, memilih layanan, menentukan lokasi, memantau status pesanan, dan melihat riwayat pesanan.

Setiap pengguna hanya dapat mengakses fitur dan data sesuai dengan hak akses role yang dimilikinya.

### 8.2 Konfirmasi Pesanan

Setiap pesanan yang dikirim oleh Customer tidak langsung masuk ke tahap pengerjaan. Petugas Laundry terlebih dahulu memeriksa dan mengonfirmasi pesanan tersebut.

Petugas dapat memberikan catatan terkait pesanan, seperti informasi harga, estimasi pengerjaan, atau hal lain yang perlu diketahui pelanggan. Apabila pesanan tidak dapat diterima, Petugas Laundry dapat menolak pesanan dengan menyertakan alasan penolakan.

Setelah pesanan dikonfirmasi, pesanan dapat dilanjutkan ke tahap berikutnya.

### 8.3 Urutan Status Pesanan

Status pesanan yang direncanakan dalam aplikasi adalah:

1. **Menunggu Konfirmasi:** Pesanan telah dikirim oleh Customer dan menunggu pemeriksaan Petugas Laundry.
2. **Dikonfirmasi:** Pesanan telah diperiksa dan disetujui oleh Petugas Laundry. Petugas dapat memberikan catatan terkait pesanan.
3. **Menunggu Penjemputan / Menunggu Diantar ke Laundry:** Status disesuaikan dengan metode layanan yang dipilih Customer.
4. **Diterima Laundry:** Pakaian telah diterima oleh pihak laundry.
5. **Sedang Diproses:** Pesanan sedang dikerjakan oleh Petugas Laundry.
6. **Siap Diambil / Siap Diantar:** Proses pengerjaan telah selesai dan laundry siap diserahkan kepada Customer.
7. **Dalam Pengantaran:** Pesanan sedang diantarkan kepada Customer apabila menggunakan layanan pengantaran.
8. **Diserahkan:** Laundry telah diserahkan kepada Customer dan Petugas Laundry telah mengunggah foto bukti penyerahan.
9. **Selesai:** Pesanan telah diselesaikan dan proses pembayaran telah dikonfirmasi.

Selain status tersebut, sistem menyediakan status **Ditolak** apabila Petugas Laundry tidak dapat menerima pesanan. Petugas wajib memberikan alasan penolakan.

Status proses pesanan dan status pembayaran dicatat secara terpisah agar perkembangan pengerjaan laundry tidak tercampur dengan informasi pembayaran.

### 8.4 Mekanisme GPS dan Maps

Penggunaan lokasi dalam LaundryTrack direncanakan menggunakan fitur geolokasi Flutter dengan bantuan package Geolocator.

Mekanisme penggunaannya meliputi:

1. Customer memasukkan alamat lokasi penjemputan atau pengantaran.
2. Customer dapat menggunakan fitur lokasi saat ini untuk memperoleh koordinat lokasi perangkat.
3. Sistem mengambil koordinat latitude dan longitude menggunakan layanan lokasi perangkat.
4. Informasi alamat dan koordinat disimpan bersama data pesanan di Supabase.
5. Petugas dapat membuka lokasi pelanggan melalui aplikasi Maps pada perangkat untuk melihat titik lokasi dan memperoleh petunjuk arah.

Apabila akses lokasi tidak tersedia atau tidak diizinkan, Customer tetap dapat memasukkan alamat secara manual.

Untuk tahap awal, aplikasi menggunakan aplikasi Maps eksternal melalui tautan lokasi agar implementasinya lebih praktis dan tidak memerlukan pembuatan peta interaktif di dalam aplikasi.

### 8.5 Penyimpanan dan Penampilan Foto Bukti Penyerahan

Foto bukti penyerahan laundry hanya diambil dan diunggah oleh Petugas Laundry.

Mekanisme penyimpanannya adalah sebagai berikut:

1. Petugas mengambil foto ketika laundry diserahkan kepada Customer, baik melalui pengantaran maupun pengambilan langsung.
2. Foto diunggah ke Supabase Storage.
3. Lokasi file foto atau path penyimpanannya dicatat dan dihubungkan dengan ID pesanan di database Supabase.
4. Customer dapat melihat foto bukti penyerahan tersebut melalui riwayat pesanan.

Customer hanya memiliki akses untuk melihat foto bukti penyerahan dan tidak dapat mengambil atau mengunggah foto tersebut.

### 8.6 Mekanisme Pencatatan dan Konfirmasi Pembayaran Tunai

Pembayaran LaundryTrack dilakukan secara langsung menggunakan uang tunai tanpa menggunakan pembayaran online atau payment gateway.

Mekanisme pembayaran meliputi:

1. Sistem mencatat total biaya pesanan Customer.
2. Customer melakukan pembayaran secara langsung kepada Petugas Laundry ketika laundry diserahkan.
3. Pembayaran dilakukan di lokasi laundry apabila Customer mengambil pesanan sendiri atau di lokasi Customer apabila laundry diantarkan oleh petugas.
4. Setelah menerima pembayaran, Petugas Laundry membuka detail pesanan dan melakukan konfirmasi pembayaran melalui aplikasi.
5. Sistem mengubah status pembayaran menjadi Sudah Dibayar dan mencatat waktu serta petugas yang melakukan konfirmasi.
6. Admin dapat melihat informasi pembayaran untuk keperluan pemantauan transaksi.

Status pembayaran terdiri atas:

- **Belum Dibayar:** Pembayaran belum diterima atau belum dikonfirmasi oleh Petugas Laundry.
- **Sudah Dibayar:** Pembayaran tunai telah diterima dan dikonfirmasi oleh Petugas Laundry.

Data pembayaran yang disimpan meliputi ID pesanan, nominal pembayaran, metode pembayaran, status pembayaran, waktu konfirmasi, dan identitas petugas yang mengonfirmasi.

### 8.7 Target Platform dan Teknologi

Aplikasi LaundryTrack dikembangkan menggunakan Flutter dengan bahasa pemrograman Dart. Supabase digunakan sebagai layanan backend untuk pengelolaan autentikasi, database, dan penyimpanan foto bukti penyerahan melalui Supabase Storage.

Aplikasi ditargetkan untuk perangkat Android dan iOS dengan menggunakan satu basis kode utama serta penyesuaian konfigurasi izin perangkat dan pengujian pada masing-masing platform.

## 9. Persetujuan Anggota Kelompok

Dokumen ide awal ini disusun berdasarkan hasil diskusi kelompok dan menjadi landasan awal dalam pengembangan aplikasi LaundryTrack. Perubahan terhadap ruang lingkup dan pembagian hak akses aplikasi akan disesuaikan berdasarkan kesepakatan seluruh anggota kelompok.

| No. | Nama Anggota                 | NIM        | Persetujuan |
| --- | ---------------------------- | ---------- | ----------- |
| 1   | Gede Supadma                 | 2415051014 | Setuju      |
| 2   | Putu Agus Dedy Putra Adnyana | 2415051104 | Setuju      |
| 3   | Komang Candra Aryadinata     | 2415051085 | Setuju      |
| 4   | I Putu Eka Bawa Utama        | 2415051008 | Setuju      |

**Status Dokumen: Draf revisi untuk ditinjau dan disepakati kembali oleh seluruh anggota kelompok.**
