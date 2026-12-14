# IDE AWAL APLIKASI LAUNDRYTRACK

## 1. Gambaran Umum Aplikasi

LaundryTrack merupakan aplikasi berbasis mobile yang dikembangkan untuk membantu proses pemesanan dan pengelolaan layanan laundry. Aplikasi ini dirancang agar pelanggan dapat melakukan pemesanan laundry, memperoleh informasi mengenai perkembangan pesanan, serta melihat bukti penyerahan laundry. Sementara itu, petugas laundry dapat mengelola pesanan, layanan, pembayaran, dan menjalankan proses operasional laundry melalui aplikasi.

Aplikasi dikembangkan menggunakan Flutter dengan bahasa pemrograman Dart dan menggunakan Supabase sebagai layanan backend untuk pengelolaan data serta penyimpanan foto.

LaundryTrack ditargetkan dapat digunakan pada perangkat Android dan iOS.

## 2. Pengguna dan Role Aplikasi

LaundryTrack memiliki dua jenis pengguna, yaitu Customer dan Petugas Laundry.

### 2.1 Customer

Customer merupakan pengguna yang menggunakan aplikasi untuk melakukan pemesanan dan memantau layanan laundry. Hak dan aktivitas Customer meliputi:

- Melakukan registrasi dan login.
- Melihat daftar layanan laundry.
- Memilih layanan yang tersedia.
- Membuat pesanan laundry.
- Menentukan metode pengambilan atau pengantaran laundry.
- Memberikan informasi alamat atau lokasi penjemputan dan pengantaran.
- Menggunakan fitur lokasi saat ini untuk membantu menentukan titik lokasi.
- Memantau perkembangan status pesanan.
- Melihat catatan dari petugas terkait pesanan.
- Melihat riwayat pesanan.
- Melihat foto bukti penyerahan laundry melalui riwayat pesanan.
- Melakukan pembayaran secara langsung kepada petugas ketika laundry diserahkan.

### 2.2 Petugas Laundry

Petugas Laundry merupakan pengguna yang bertanggung jawab terhadap administrasi dan operasional laundry. Hak dan aktivitas Petugas Laundry meliputi:

- Melakukan login.
- Mengelola daftar layanan dan harga laundry.
- Melihat dan mengelola pesanan pelanggan.
- Memeriksa dan mengonfirmasi pesanan yang masuk.
- Memberikan catatan terkait pesanan pelanggan.
- Melihat informasi pelanggan dan lokasi penjemputan atau pengantaran.
- Memproses pesanan laundry.
- Memperbarui status pesanan sesuai perkembangan proses.
- Mengambil dan mengunggah foto sebagai bukti penyerahan laundry kepada pelanggan.
- Menerima pembayaran tunai secara langsung dari pelanggan.
- Mengonfirmasi pembayaran yang telah diterima melalui aplikasi.

## 3. Permasalahan yang Ingin Diselesaikan

Pengelolaan layanan laundry membutuhkan pencatatan pesanan dan informasi layanan yang terorganisasi. Pelanggan juga membutuhkan kemudahan dalam melakukan pemesanan serta memperoleh informasi mengenai perkembangan pesanannya.

Selain itu, diperlukan proses konfirmasi pesanan agar petugas dapat memeriksa permintaan pelanggan sebelum pesanan dikerjakan. Informasi lokasi juga dibutuhkan untuk mendukung layanan penjemputan dan pengantaran laundry.

Di sisi lain, diperlukan dokumentasi sebagai bukti bahwa pesanan laundry telah diserahkan kepada pelanggan. Proses pembayaran juga perlu dicatat agar petugas dapat mengetahui pesanan yang sudah dibayar.

Oleh karena itu, LaundryTrack dikembangkan untuk membantu:

1. Mempermudah pelanggan dalam melakukan pemesanan layanan laundry.
2. Membantu petugas memeriksa dan mengonfirmasi pesanan pelanggan.
3. Membantu pelanggan mengetahui perkembangan status pesanannya.
4. Membantu petugas mengelola data pesanan secara terstruktur.
5. Mempermudah petugas dalam mengelola layanan dan harga laundry.
6. Mendukung penggunaan informasi lokasi untuk kebutuhan penjemputan dan pengantaran.
7. Menyediakan foto bukti penyerahan laundry yang dapat dilihat pelanggan melalui riwayat pesanan.
8. Mendukung pencatatan dan konfirmasi pembayaran tunai.

## 4. Alur Utama Penggunaan Aplikasi

### 4.1 Alur Customer

1. Customer membuka aplikasi dan melakukan registrasi atau login.
2. Customer melihat daftar layanan laundry.
3. Customer memilih layanan yang diinginkan.
4. Customer mengisi informasi dan detail pesanan.
5. Customer menentukan metode pengambilan atau pengantaran laundry.
6. Customer memberikan informasi alamat atau menentukan titik lokasi menggunakan fitur lokasi perangkat apabila diperlukan.
7. Customer mengirimkan pesanan.
8. Customer menunggu petugas memeriksa dan mengonfirmasi pesanan.
9. Customer dapat melihat catatan yang diberikan petugas terkait pesanan.
10. Setelah pesanan dikonfirmasi, Customer dapat memantau perkembangan status pesanan.
11. Ketika laundry diserahkan, Customer melakukan pembayaran secara langsung kepada petugas.
12. Customer dapat melihat foto bukti penyerahan laundry melalui riwayat pesanan.

### 4.2 Alur Petugas Laundry

1. Petugas membuka aplikasi dan melakukan login.
2. Petugas melihat daftar pesanan yang masuk.
3. Petugas memeriksa informasi dan detail pesanan pelanggan.
4. Petugas memberikan konfirmasi terhadap pesanan, disertai catatan apabila diperlukan.
5. Setelah pesanan dikonfirmasi, petugas melanjutkan proses pengelolaan pesanan.
6. Petugas melihat informasi lokasi pelanggan apabila pesanan memerlukan penjemputan atau pengantaran.
7. Petugas menerima dan memproses laundry.
8. Petugas memperbarui status pesanan sesuai perkembangan proses.
9. Ketika laundry diserahkan melalui pengantaran atau pengambilan langsung oleh pelanggan, petugas mengambil foto sebagai bukti penyerahan.
10. Petugas mengunggah foto bukti penyerahan ke dalam data pesanan.
11. Petugas menerima pembayaran tunai secara langsung dari pelanggan.
12. Petugas mengonfirmasi pembayaran yang telah diterima melalui aplikasi.

## 5. Data yang Dibutuhkan

Data awal yang diperkirakan dibutuhkan dalam aplikasi meliputi:

1. **Data pengguna:** Informasi akun, nama, dan kontak pengguna.
2. **Data layanan:** Nama layanan, deskripsi, dan harga laundry.
3. **Data pesanan:** Informasi pelanggan, layanan yang dipilih, tanggal, dan detail pesanan.
4. **Data catatan pesanan:** Informasi atau keterangan yang diberikan petugas ketika memeriksa dan mengonfirmasi pesanan pelanggan.
5. **Data lokasi:** Alamat, koordinat latitude dan longitude yang digunakan untuk kebutuhan penjemputan atau pengantaran.
6. **Data foto bukti penyerahan:** Foto yang diambil dan diunggah oleh petugas ketika laundry diserahkan kepada pelanggan, baik melalui pengantaran maupun pengambilan langsung. Foto dikaitkan dengan ID pesanan dan disimpan menggunakan Supabase Storage agar dapat ditampilkan kepada pelanggan melalui riwayat pesanan.
7. **Data status pesanan:** Informasi perkembangan proses laundry mulai dari pesanan diterima hingga selesai.
8. **Data pembayaran:** Informasi ID pesanan, nominal pembayaran, metode pembayaran tunai, status pembayaran, waktu konfirmasi, dan identitas petugas yang mengonfirmasi.

## 6. Fitur Utama Aplikasi

Fitur awal yang direncanakan dalam pengembangan LaundryTrack meliputi:

- Registrasi dan login pengguna.
- Pengelolaan akses berdasarkan role.
- Menampilkan daftar layanan laundry.
- Pengelolaan layanan dan harga oleh petugas.
- Pembuatan dan pengelolaan pesanan.
- Pemeriksaan dan konfirmasi pesanan oleh petugas.
- Pemberian catatan dari petugas terkait pesanan.
- Pemilihan metode pengambilan atau pengantaran.
- Penggunaan GPS untuk menentukan titik lokasi pelanggan.
- Membuka lokasi pelanggan melalui aplikasi Maps.
- Pemantauan status dan riwayat pesanan.
- Pembaruan status pesanan oleh petugas.
- Pengambilan dan pengunggahan foto bukti penyerahan laundry oleh petugas.
- Penyimpanan foto bukti penyerahan menggunakan Supabase Storage.
- Penampilan foto bukti penyerahan pada riwayat pesanan pelanggan.
- Pencatatan pembayaran tunai.
- Konfirmasi pembayaran yang diterima secara langsung oleh petugas.

## 7. Batasan Aplikasi

Batasan awal pengembangan LaundryTrack adalah sebagai berikut:

1. Aplikasi memiliki dua role, yaitu Customer dan Petugas Laundry.
2. Petugas Laundry merangkap tanggung jawab administrasi dan operasional.
3. Setiap pesanan harus melalui proses pemeriksaan dan konfirmasi oleh petugas sebelum diproses.
4. Pembayaran dilakukan secara tunai dan langsung kepada petugas ketika laundry diserahkan kepada pelanggan.
5. Pembayaran dapat dilakukan di lokasi laundry ketika pelanggan mengambil pesanan atau di lokasi pelanggan ketika petugas mengantarkan laundry.
6. Aplikasi tidak menyediakan pembayaran online maupun integrasi payment gateway.
7. Fitur lokasi menggunakan layanan lokasi perangkat melalui Flutter dan dapat membuka aplikasi Maps eksternal.
8. Apabila akses GPS tidak tersedia atau tidak diizinkan, pelanggan tetap dapat memasukkan alamat secara manual.
9. Foto bukti penyerahan hanya diambil dan diunggah oleh Petugas Laundry. Customer hanya dapat melihat foto tersebut melalui riwayat pesanan.
10. Foto bukti penyerahan disimpan menggunakan Supabase Storage.
11. Aplikasi dikembangkan untuk perangkat Android dan iOS.
12. Pengembangan disesuaikan dengan ruang lingkup dan waktu pengerjaan proyek.

## 8. Keputusan dan Mekanisme Pengembangan Awal

Berdasarkan hasil diskusi kelompok, beberapa keputusan awal mengenai mekanisme operasional aplikasi LaundryTrack adalah sebagai berikut.

### 8.1 Konfirmasi Pesanan

Setiap pesanan yang dikirim oleh Customer tidak langsung masuk ke tahap pengerjaan. Petugas Laundry terlebih dahulu memeriksa dan mengonfirmasi pesanan tersebut.

Petugas dapat memberikan catatan terkait pesanan, seperti informasi harga, estimasi pengerjaan, atau hal lain yang perlu diketahui pelanggan. Setelah pesanan dikonfirmasi, pesanan dapat dilanjutkan ke tahap berikutnya.

### 8.2 Urutan Status Pesanan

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

### 8.3 Mekanisme GPS dan Maps

Penggunaan lokasi dalam LaundryTrack direncanakan menggunakan fitur geolokasi Flutter dengan bantuan package Geolocator.

Mekanisme penggunaannya meliputi:

1. Customer memasukkan alamat lokasi penjemputan atau pengantaran.
2. Customer dapat menggunakan fitur lokasi saat ini untuk memperoleh koordinat lokasi perangkat.
3. Sistem mengambil koordinat latitude dan longitude menggunakan layanan lokasi perangkat.
4. Informasi alamat dan koordinat disimpan bersama data pesanan di Supabase.
5. Petugas dapat membuka lokasi pelanggan melalui aplikasi Maps pada perangkat untuk melihat titik lokasi dan memperoleh petunjuk arah.

Apabila akses lokasi tidak tersedia atau tidak diizinkan, Customer tetap dapat memasukkan alamat secara manual.

Untuk tahap awal, aplikasi menggunakan aplikasi Maps eksternal melalui tautan lokasi agar implementasinya lebih praktis dan tidak memerlukan pembuatan peta interaktif di dalam aplikasi.

### 8.4 Penyimpanan dan Penampilan Foto Bukti Penyerahan

Foto bukti penyerahan laundry hanya diambil dan diunggah oleh Petugas Laundry.

Mekanisme penyimpanannya adalah sebagai berikut:

1. Petugas mengambil foto ketika laundry diserahkan kepada Customer, baik melalui pengantaran maupun pengambilan langsung.
2. Foto diunggah ke Supabase Storage.
3. Lokasi file foto atau path penyimpanannya dicatat dan dihubungkan dengan ID pesanan di database Supabase.
4. Customer dapat melihat foto bukti penyerahan tersebut melalui riwayat pesanan.

Customer hanya memiliki akses untuk melihat foto bukti penyerahan dan tidak dapat mengambil atau mengunggah foto tersebut.

### 8.5 Mekanisme Pencatatan dan Konfirmasi Pembayaran Tunai

Pembayaran LaundryTrack dilakukan secara langsung menggunakan uang tunai tanpa menggunakan pembayaran online atau payment gateway.

Mekanisme pembayaran meliputi:

1. Sistem mencatat total biaya pesanan Customer.
2. Customer melakukan pembayaran secara langsung kepada Petugas Laundry ketika laundry diserahkan.
3. Pembayaran dilakukan di lokasi laundry apabila Customer mengambil pesanan sendiri atau di lokasi Customer apabila laundry diantarkan oleh petugas.
4. Setelah menerima pembayaran, Petugas Laundry membuka detail pesanan dan melakukan konfirmasi pembayaran melalui aplikasi.
5. Sistem mengubah status pembayaran menjadi Sudah Dibayar dan mencatat waktu serta petugas yang melakukan konfirmasi.

Status pembayaran terdiri atas:

- **Belum Dibayar:** Pembayaran belum diterima atau belum dikonfirmasi oleh Petugas Laundry.
- **Sudah Dibayar:** Pembayaran tunai telah diterima dan dikonfirmasi oleh Petugas Laundry.

Data pembayaran yang disimpan meliputi ID pesanan, nominal pembayaran, metode pembayaran, status pembayaran, waktu konfirmasi, dan identitas petugas yang mengonfirmasi.

### 8.6 Target Platform

Aplikasi LaundryTrack dikembangkan menggunakan Flutter dengan target platform Android dan iOS. Pengembangan menggunakan satu basis kode utama dengan penyesuaian konfigurasi izin perangkat dan pengujian pada masing-masing platform.

## 9. Persetujuan Anggota Kelompok

Dokumen ide awal ini disusun berdasarkan hasil diskusi dan kesepakatan seluruh anggota kelompok. Dokumen ini menjadi landasan awal dalam pengembangan aplikasi LaundryTrack.

| No. | Nama Anggota                 | NIM        | Persetujuan |
| --- | ---------------------------- | ---------- | ----------- |
| 1   | Gede Supadma                 | 2415051014 | Setuju      |
| 2   | Putu Agus Dedy Putra Adnyana | 2415051104 | Setuju      |
| 3   | Komang Candra Aryadinata     | 2415051085 | Setuju      |
| 4   | I Putu Eka Bawa Utama        | 2415051008 | Setuju      |

**Status Dokumen: Disetujui oleh seluruh anggota kelompok.**
