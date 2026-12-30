# Panduan layar StokWarung

Tampilan layar utama, dilihat dari akun pemilik. Semua nama, nomor HP, dan angka adalah data contoh.

Aturan lengkap tiap layar ada di [prd-frontend.md](prd-frontend.md), bagian 6.

## Alur sehari-hari

1. **Pagi:** buka Daftar Belanja, belanja, lalu catat di Barang Masuk dan sesuaikan Harga Hari Ini.
2. **Melayani pembeli:** Catat → Jual → pilih barang → Simpan, atau Kasbon jika belum dibayar.
3. **Sore:** periksa Segera Jual dan catat yang busuk di Rusak/Susut.
4. **Tutup warung:** lihat Beranda atau Laporan.

Saat sinyal putus, penjualan, barang masuk, rusak, dan bayar kasbon tetap bisa dicatat. Catatannya menunggu di Lainnya → Belum Terkirim dan terkirim saat tersambung lagi.

## Mulai memakai

<table>
  <tr>
    <td width="33%" valign="top"><img src="layar/01-sambutan.webp" width="240" alt="Layar Sambutan"><br><b>Sambutan</b><br>Layar pertama untuk yang belum masuk. Pilih <b>Daftar Warung</b> untuk warung baru, atau <b>Masuk</b> jika sudah punya akun.</td>
    <td width="33%" valign="top"><img src="layar/02-masuk.webp" width="240" alt="Layar Masuk"><br><b>Masuk</b><br>Memakai nomor HP dan PIN 6 angka. Ikon mata menampilkan PIN. Penjaga yang lupa PIN meminta pemilik mengatur ulang.</td>
    <td width="33%" valign="top"><img src="layar/03-daftar.webp" width="240" alt="Layar Daftar Warung"><br><b>Daftar Warung</b><br>Dua langkah: data warung dan zona waktu, lalu nomor HP dan PIN.</td>
  </tr>
</table>

<table>
  <tr>
    <td width="33%" valign="top"><img src="layar/04-beranda.webp" width="240" alt="Layar Beranda"><br><b>Beranda</b><br>Ringkasan hari ini, menu cepat, dan hal yang perlu diperhatikan. Ikon mata menyembunyikan angka uang dari pembeli. <b>Lihat rekap laba</b> membuka Laporan (pemilik).</td>
    <td width="33%" valign="top"><img src="layar/08-catat.webp" width="240" alt="Layar Catat"><br><b>Catat</b><br>Tombol <b>+</b> di tengah membuka empat pencatatan: jual, barang masuk, rusak/susut, dan bayar kasbon.</td>
  </tr>
</table>

## Barang

<table>
  <tr>
    <td width="33%" valign="top"><img src="layar/05-barang.webp" width="240" alt="Layar Daftar Barang"><br><b>Daftar Barang</b><br>Cari dengan nama atau pindai barcode. Label warna menandai barang yang menipis, habis, atau lewat tanggal.</td>
    <td width="33%" valign="top"><img src="layar/06-detail-barang.webp" width="240" alt="Layar Detail Barang"><br><b>Detail Barang</b><br>Stok, harga tiap satuan, dan riwayat stok. Modal dan perkiraan laba hanya terlihat oleh pemilik.</td>
    <td width="33%" valign="top"><img src="layar/07-form-barang.webp" width="240" alt="Layar Barang Baru"><br><b>Barang Baru</b><br>Pilih segar atau kemasan, lalu isi nama, satuan, harga, dan stok. Kategori, foto, dan barcode ada di <b>Pengaturan lain</b>. Khusus pemilik.</td>
  </tr>
</table>

<table>
  <tr>
    <td width="33%" valign="top"><img src="layar/18-harga.webp" width="240" alt="Layar Harga Hari Ini"><br><b>Harga Hari Ini</b><br>Ubah banyak harga sekaligus dengan tombol − dan +. Modal dan laba ikut ditampilkan. Khusus pemilik.</td>
  </tr>
</table>

## Mencatat

<table>
  <tr>
    <td width="33%" valign="top"><img src="layar/09-jual.webp" width="240" alt="Layar Jual"><br><b>Jual</b><br>Ketuk barang untuk memasukkannya ke keranjang. <b>Simpan</b> berarti lunas. Setelah disimpan, ada waktu 6 detik untuk membatalkan.</td>
    <td width="33%" valign="top"><img src="layar/10-jumlah.webp" width="240" alt="Layar Jumlah"><br><b>Jumlah</b><br>Untuk barang timbang: isi nominal, misalnya beli Rp10.000, dan beratnya dihitung otomatis. Bisa juga mengisi beratnya.</td>
    <td width="33%" valign="top"><img src="layar/11-kasbon-nota.webp" width="240" alt="Layar Jual dengan Kasbon"><br><b>Jual dengan Kasbon</b><br>Pilih pelanggan, lalu isi yang dibayar sekarang. Sisanya masuk ke buku kasbon.</td>
  </tr>
</table>

<table>
  <tr>
    <td width="33%" valign="top"><img src="layar/12-barang-masuk.webp" width="240" alt="Layar Barang Masuk"><br><b>Barang Masuk</b><br>Catat belanjaan beserta total harga belinya. Stok dan modal ikut diperbarui. Penjaga perlu izin pemilik.</td>
    <td width="33%" valign="top"><img src="layar/13-rusak.webp" width="240" alt="Layar Rusak/Susut"><br><b>Rusak/Susut</b><br>Kurangi stok karena busuk, rusak, kedaluwarsa, susut, atau dipakai sendiri.</td>
    <td width="33%" valign="top"><img src="layar/14-riwayat.webp" width="240" alt="Layar Riwayat"><br><b>Riwayat</b><br>Semua catatan per hari, dengan saringan jenis dan tanggal. Penjaga hanya melihat catatannya sendiri.</td>
  </tr>
</table>

## Kasbon

<table>
  <tr>
    <td width="33%" valign="top"><img src="layar/15-kasbon.webp" width="240" alt="Layar Daftar Kasbon"><br><b>Daftar Kasbon</b><br>Siapa yang berutang, sejak kapan, dan siapa yang melewati batas. Total seluruh kasbon hanya terlihat oleh pemilik.</td>
    <td width="33%" valign="top"><img src="layar/16-buku-kasbon.webp" width="240" alt="Layar Buku Kasbon"><br><b>Buku Kasbon</b><br>Rincian utang dan pembayaran satu pelanggan. <b>Ingatkan WA</b> membuka WhatsApp dengan pesan siap kirim; aplikasi tidak mengirimnya sendiri.</td>
  </tr>
</table>

## Menjaga stok

<table>
  <tr>
    <td width="33%" valign="top"><img src="layar/17-segera-jual.webp" width="240" alt="Layar Segera Jual"><br><b>Segera Jual</b><br>Barang yang lewat tanggal atau hampir lewat. Pemilik bisa menurunkan harga; barang yang rusak bisa dibuang dari sini.</td>
    <td width="33%" valign="top"><img src="layar/19-belanja.webp" width="240" alt="Layar Daftar Belanja"><br><b>Daftar Belanja</b><br>Barang yang habis dan menipis dengan saran jumlah beli. Bisa dikirim ke WhatsApp atau dilanjutkan ke Barang Masuk.</td>
    <td width="33%" valign="top"><img src="layar/21-opname.webp" width="240" alt="Layar Stok Opname"><br><b>Stok Opname</b><br>Hitung barang di rak. Stok tercatat baru ditampilkan setelah diisi, supaya hasil hitungnya jujur. Khusus pemilik.</td>
  </tr>
</table>

## Mengelola warung

<table>
  <tr>
    <td width="33%" valign="top"><img src="layar/20-laporan.webp" width="240" alt="Layar Laporan"><br><b>Laporan</b><br>Omzet dan laba kotor, lalu rekap singkat: laba naik atau turun, rata-rata per hari, dan hari paling untung. Khusus pemilik.</td>
    <td width="33%" valign="top"><img src="layar/24-rekap-laba.webp" width="240" alt="Layar Grafik dan Rincian Laba"><br><b>Grafik dan Rincian Laba</b><br>Grafik laba atau omzet per hari, lalu rinciannya. Untuk 30 hari, rinciannya per minggu.</td>
    <td width="33%" valign="top"><img src="layar/22-karyawan.webp" width="240" alt="Layar Karyawan"><br><b>Karyawan</b><br>Tambah penjaga, atur ulang PIN, atau nonaktifkan akun. Khusus pemilik.</td>
  </tr>
</table>

<table>
  <tr>
    <td width="33%" valign="top"><img src="layar/23-lainnya.webp" width="240" alt="Layar Lainnya"><br><b>Lainnya</b><br>Pintu ke kasbon, laporan, opname, catatan yang belum terkirim, dan pengaturan. Isinya mengikuti peran.</td>
  </tr>
</table>
