# PRD Frontend — StokWarung

Alur layar, state UI, validasi form, dan wireframe untuk aplikasi Android (Flutter). ID fitur (F01–F13) dan sprint mengikuti `docs/prd-backend.md`.

Versi 1.2 (MVP), 2026-12-30.

## 1. Prinsip UX

Situasi pemakaian: warung ramai, tangan basah atau memegang plastik, layar terkena matahari, HP kelas bawah, sinyal hilang-timbul.

1. **Mencatat harus lebih cepat daripada menulis di buku.** Menjual satu barang yang sering laku: maksimal 4 ketukan dari Beranda.
2. **Bisa dipakai satu tangan.** Tombol utama di bagian bawah, area sentuh minimal 48 dp, tombol utama 56 dp.
3. **Pakai bahasa warung.** "Barang masuk", bukan "pembelian". "Modal", bukan "HPP". "Kasbon", bukan "piutang". Jangan tampilkan istilah batch, FEFO, atau sinkronisasi.
4. **Tidak pernah kehilangan catatan.** Tanpa sinyal pun transaksi tersimpan.
5. **Boleh salah.** Setelah menyimpan ada "Batalkan". Dialog konfirmasi hanya untuk hal yang sulit dikembalikan.
6. **Angka paling menonjol.** Stok dan Rupiah harus terbaca sekilas dari jarak lengan.

## 2. Sistem visual

Arah: modern, bersih, cerah. Latar putih kehijauan, hijau segar sebagai warna utama, kartu putih membulat dengan bayangan tipis, dan foto barang yang menonjol. Kuning kunyit dan merah hanya untuk hal yang perlu perhatian. Gradasi hanya di kartu angka utama (Beranda, Kasbon, Laporan), dan tombol Catat.

### 2.1 Warna (tema terang)

| Token | Hex | Pemakaian |
|---|---|---|
| `primary` | `#087A38` | Tombol utama, navigasi aktif |
| `onPrimary` | `#FFFFFF` | Teks di atas primary |
| `primaryContainer` | `#E3F5E9` | Chip terpilih, latar ikon |
| `background` | `#F6F9F7` | Latar layar |
| `surface` | `#FFFFFF` | Kartu, lembar bawah |
| `outline` | `#E3E9E5` | Garis pemisah dan tepi tombol |
| `field` | `#EDF2EF` | Latar kolom isian, chip, dan foto barang |
| `text` | `#14201A` | Teks utama |
| `textMuted` | `#56625B` | Teks pendukung |
| `warning` / `warningBg` | `#8A5200` / `#FDEFD0` | Menipis, segera jual |
| `danger` / `dangerBg` | `#B3261E` / `#FBE4E1` | Habis, lewat tanggal, rugi |
| `info` / `infoBg` | `#1D5FBF` / `#E6F0FD` | Aksen menu, bukan status |
| `accent` / `accentBg` | `#6B3FC4` / `#F0EAFD` | Aksen menu, bukan status |

Status selalu memakai **teks dan ikon**, tidak hanya warna. Tema gelap di luar MVP.

### 2.2 Tipografi

Font **Plus Jakarta Sans**, dibundel di aplikasi. Angka memakai `FontFeature.tabularFigures()` supaya kolom Rupiah rata.

| Gaya | Ukuran / tebal | Pemakaian |
|---|---|---|
| Angka besar | 32 / 700 | Total, omzet |
| Judul layar | 22 / 700 | App bar |
| Judul kartu | 16 / 600 | Nama barang |
| Isi | 16 / 400 | Teks umum |
| Keterangan | 14 / 400 | Teks terkecil yang dipakai |

### 2.3 Bentuk, jarak, gerak

- Jarak kelipatan 4; tepi layar 16. Radius kartu 20, tombol dan kolom isian 16, lembar bawah 28. Chip berbentuk pil.
- Animasi 150–250 ms, dan mengikuti setelan "kurangi animasi" di HP.
- Getar ringan saat barang ditambah ke keranjang dan saat transaksi tersimpan.

### 2.4 Format

| Data | Tampilan |
|---|---|
| Uang | `Rp14.000` |
| Qty | `3,25 kg`, `12 ikat`, tanpa nol di belakang |
| Tanggal | `Hari ini 08.15`, `Kemarin 17.02`, `24 Des 2026` |
| Umur stok | `Masuk 2 hari lalu`, `Sisa 1 hari` |

Input desimal menerima koma dan titik. Input uang memberi titik ribuan saat mengetik.

## 3. Navigasi

```
Belum masuk:  Sambutan → Masuk | Daftar Warung → Beranda

Navigasi bawah:
[ Beranda ]  [ Barang ]  ( + Catat )  [ Riwayat ]  [ Lainnya ]
Bilah putih melayang. Tombol + bulat dan hijau, menonjol di lekukan tengah,
dengan tulisan "Catat" di bawahnya.

( + Catat ) membuka lembar bawah:
   Jual · Barang Masuk · Rusak/Susut · Bayar Kasbon
```

| Rute | Layar | Akses |
|---|---|---|
| `/welcome`, `/login`, `/register` | Auth | Publik |
| `/change-pin` | Ganti PIN | Semua |
| `/home` | Beranda | Semua |
| `/products`, `/products/:id` | Barang, Detail Barang | Semua |
| `/products/new`, `/products/:id/edit` | Form Barang | OWNER |
| `/prices` | Harga Hari Ini | OWNER |
| `/sell` | Jual | Semua |
| `/purchase` | Barang Masuk | OWNER, STAFF jika diizinkan |
| `/waste` | Rusak/Susut | Semua |
| `/history`, `/history/:id` | Riwayat, Detail Transaksi | Semua |
| `/debts` | Kasbon (daftar pelanggan) | Semua |
| `/debts/:id` | Buku Kasbon Pelanggan | Semua |
| `/debts/:id/pay` | Bayar Kasbon | Semua |
| `/restock` | Daftar Belanja | Semua |
| `/expiring` | Segera Jual | Semua |
| `/opname`, `/opname/:id` | Stok Opname | OWNER |
| `/reports` | Laporan | OWNER |
| `/outbox` | Belum Terkirim | Semua |
| `/notifications` | Notifikasi | Semua |
| `/more`, `/settings`, `/staff`, `/categories`, `/suppliers` | Lainnya | Menu mengikuti peran |

Menu yang tidak boleh diakses tidak ditampilkan. Jika rutenya dibuka langsung, arahkan ke Beranda.

## 4. State umum

| State | Tampilan |
|---|---|
| Memuat pertama kali | Kerangka (skeleton) sesuai bentuk isi, bukan spinner layar penuh |
| Menyegarkan | Data lama tetap tampil, indikator tipis di atas |
| Kosong | Satu kalimat dan satu tombol tindakan |
| Error, ada data lama | Data lama + bilah "Gagal memperbarui. Coba lagi" |
| Error, tanpa data | Pesan, tombol "Coba lagi", dan kode laporan (`requestId`) kecil |
| Offline | Bilah tipis: "Tanpa sinyal. Catatan tetap disimpan di HP." |
| Ada antrean | Chip di Beranda: "3 catatan menunggu sinyal" |
| Perlu dicek | Chip merah: "1 catatan perlu dicek" → `/outbox` |

Tombol simpan menampilkan proses di dalam tombol dan tidak bisa ditekan dua kali.

## 5. Offline dan sinkronisasi (F12)

| Bisa tanpa sinyal | Perlu sinyal |
|---|---|
| Lihat dan cari barang, pelanggan, saldo kasbon | Tambah/ubah barang dan harga |
| Beri kasbon, tambah pelanggan, terima pembayaran | Ubah pelanggan, utang lama, hapus utang |
| Jual, Barang Masuk, Rusak/Susut | Batalkan transaksi yang sudah terkirim |
| Lihat Riwayat yang pernah dimuat | Opname, Laporan, Karyawan, Pengaturan |
| Beranda versi terakhir (dengan keterangan waktu) | Masuk dan daftar |

**Alur menyimpan transaksi**

1. Tulis ke tabel `outbox` di drift, lengkap dengan `clientRef`. Stok lokal langsung berubah.
2. Coba kirim, maksimal 5 detik. Berhasil → hapus dari antrean, pakai stok dari `meta.stock`.
3. Timeout atau tanpa sinyal → tetap di antrean, tampilkan "Tersimpan di HP".
4. `INSUFFICIENT_STOCK` saat pengguna masih di layar → buka lembar pilihan (6.4). Kalau pengguna kembali mengubah isi, transaksi ditarik dari antrean dan memakai `clientRef` baru saat disimpan lagi.

**Mengirim antrean**

- Pemicu: sinyal kembali, aplikasi dibuka, setiap 60 detik selama aplikasi terbuka, dan `WorkManager` di latar belakang.
- Urut dari yang paling lama, satu per satu, dengan `allowNegative`, `allowOverLimit`, atau `allowOverpay` bernilai `true`.
- Pelanggan baru selalu dikirim sebelum catatan yang memakainya.
- Gangguan jaringan, `429`, atau `5xx` → coba lagi dengan jeda 5 dtk, 15 dtk, 1 mnt, 5 mnt, lalu tiap 15 mnt.
- Error `4xx` lain → tandai "Perlu dicek" dan **lanjutkan ke catatan berikutnya**. Catatan bermasalah tidak menahan yang lain.
- `401` → berhenti, minta masuk lagi. Antrean tidak dihapus.

**Stok dan saldo kasbon yang ditampilkan** = angka server terakhir + perubahan dari antrean yang belum terkirim.

**Aturan akun:** antrean dan data lokal terikat pada `userId`. Keluar saat antrean belum kosong memunculkan peringatan: "3 catatan belum terkirim. Kirim dulu sebelum keluar." Pilihan: Kirim sekarang / Batal / Keluar dan hapus.

**Layar Belum Terkirim** (`/outbox`): daftar menunggu dan perlu dicek. Yang perlu dicek menampilkan alasan dalam bahasa biasa serta tombol "Perbaiki" (membuka form berisi data yang sama dengan `clientRef` baru) dan "Hapus" (dengan konfirmasi).

## 6. Layar

### 6.1 Masuk dan daftar (F01)

**Sambutan, Masuk, dan Daftar:** pemandangan warung satu layar penuh sebagai latar, isi di dalam kartu putih yang mengambang di bagian bawah. Latar diam; kartunya yang bergulir saat keyboard terbuka. Masuk memakai nomor HP dan PIN; ikon mata menampilkan PIN. Logo dan ikon Play Store ada di `docs/logo/`.

**Daftar Warung**, dua langkah: (1) nama warung, nama pemilik, zona waktu; (2) nomor HP dan PIN, diulang sekali. Zona waktu ditebak dari HP, bisa diganti lewat WIB / WITA / WIT.

Setelah daftar, Beranda kosong menampilkan: "Mulai dengan menambahkan 5 barang yang paling laku" → Form Barang.

| Field | Validasi | Pesan |
|---|---|---|
| Nama warung | 2–100 karakter | "Isi nama warung" |
| Nama | 2–80 karakter | "Isi nama Anda" |
| Nomor HP | 08/62/+62, 9–12 digit setelah kode negara | "Nomor HP belum benar" |
| PIN | 6 digit, tidak mudah ditebak | "PIN terlalu mudah ditebak. Hindari 123456 atau 111111" |
| Ulangi PIN | Sama | "PIN tidak sama" |

Lupa PIN: penjaga diminta menghubungi pemilik; pemilik diarahkan ke kontak bantuan.

### 6.2 Beranda

```
┌────────────────────────────────┐
│ Halo, Sri!                     │
│ Warung Bu Sri                  │
│ Senin, 28 Desember             │
│ ┌────────────────────────────┐ │
│ │ Penjualan hari ini      👁  │ │
│ │ Rp412.000        (hijau)   │ │
│ │ 37 transaksi · kemarin     │ │
│ │ Rp389.000                  │ │
│ │ [ Laba kotor    Rp98.500 ] │ │
│ └────────────────────────────┘ │
│ ┌────────────────────────────┐ │
│ │ Jual  Barang  Harga  Daftar│ │
│ │       Masuk  HariIni Belanja││
│ └────────────────────────────┘ │
│ Perlu perhatian                │
│ ┌────────────────────────────┐ │
│ │ ✕ 1 lewat tanggal        > │ │
│ │ ⏱ 3 harus segera dijual  > │ │
│ │ ↓ 7 habis atau menipis   > │ │
│ │ ▤ Kasbon Rp1.240.000     > │ │
│ │   14 pelanggan             │ │
│ └────────────────────────────┘ │
├────────────────────────────────┤
│ Beranda Barang (+) Riwayat ... │
└────────────────────────────────┘
```

- Ikon mata menyembunyikan angka uang, karena layar sering terlihat pembeli. Pilihan ini diingat.
- Menu cepat tetap tampil walau ringkasan belum bisa dimuat. "Barang Masuk" mengikuti izin penjaga.
- Di bawah omzet ada baris "Uang masuk Rp425.000 · Kasbon baru Rp62.000" jika hari itu ada kasbon.
- OWNER: "Lihat rekap laba" di kartu penjualan membuka Laporan.
- STAFF: tanpa laba, tanpa "Lihat rekap laba", tanpa total kasbon, dan tanpa "Harga Hari Ini". Judul kartu menjadi "Penjualan saya hari ini".
- Tidak ada yang perlu perhatian: "Semua stok aman."
- "Habis atau menipis" (`out` + `low`) membuka Daftar Belanja.

### 6.3 Barang (F02)

```
┌────────────────────────────────┐
│ Barang                      ⋮  │
│ ┌──────────────────────┐ ┌───┐ │
│ │ 🔍 Cari barang       │ │ ▦ │ │
│ └──────────────────────┘ └───┘ │
│ (Semua)(Menipis)(Sayuran)(Buah)│
│ ┌────────────────────────────┐ │
│ │ [foto] Cabai Rawit         │ │
│ │        Rp60.000/kg  3,25 kg│ │
│ │        Sisa 2 hari         │ │
│ ├────────────────────────────┤ │
│ │ [foto] Kangkung            │ │
│ │        Rp3.000/ikat 0 ikat │ │
│ │                    ✕ Habis │ │
│ └────────────────────────────┘ │
│                  [ + Barang ]  │
└────────────────────────────────┘
```

- Pencarian lokal, hasil muncul sambil mengetik, mengabaikan huruf besar/kecil. ▦ membuka pemindai barcode.
- Setiap barang satu kartu: foto, nama, harga, stok, dan status.
- Urutan foto: foto dari pemilik, lalu foto bawaan barang umum yang dicocokkan lewat nama barang (ada di aplikasi, jadi tampil tanpa sinyal), lalu huruf pertama nama di atas warna. Lisensi foto bawaan ada di `mobile/assets/products/CREDITS.txt` dan di Lainnya → Lisensi dan sumber foto.
- Barcode tidak dikenal: "Barang belum terdaftar" → "Tambah barang" dengan barcode terisi (OWNER).

**Detail Barang:** foto dan stok besar di atas, tombol cepat Jual / Barang Masuk / Rusak, daftar satuan dan harga. Untuk OWNER ada harga modal, perkiraan laba per satuan, dan riwayat pergerakan. Menu: Ubah, Arsipkan.

**Form Barang.** Hanya yang penting di awal, sisanya di "Pengaturan lain".

```
┌────────────────────────────────┐
│ ←  Barang baru                 │
│ Jenis                          │
│ [ 🥬 Segar ] [ 📦 Kemasan ]    │
│ Nama barang                    │
│ [ Cabai Rawit                ] │
│ Dihitung dalam                 │
│ (kg)(ikat)(buah)(pcs)(+lain)   │
│ Harga jual per kg              │
│ [ Rp 60.000                  ] │
│ Stok sekarang    Total modal   │
│ [ 2,5      kg ]  [ Rp112.500 ] │
│ Tahan segar berapa hari?       │
│ [ − ]   4 hari   [ + ]         │
│ ▸ Pengaturan lain              │
│   kategori, foto, barcode,     │
│   satuan lain, batas menipis   │
│ [          Simpan            ] │
└────────────────────────────────┘
```

- Nilai awal: Segar → kg, 3 hari. Kemasan → pcs, tanpa masa segar.
- Satuan lain ditulis sebagai kalimat: "1 **dus** isi **40** pcs, dijual **Rp118.000**". Untuk satuan lebih kecil: "1 **ons** = **0,1** kg". Pilihan cepat untuk kg: ons, ¼ kg, ½ kg.
- Peringatan yang tidak memblokir: harga jual di bawah modal → "Harga jual lebih rendah dari modal (Rp45.000). Yakin?"

| Field | Validasi | Pesan |
|---|---|---|
| Nama | 2–100, unik | "Barang ini sudah ada" + tombol "Buka" / "Aktifkan lagi" |
| Harga jual | ≥ 0 | "Isi harga jual" |
| Stok sekarang | ≥ 0, maks 3 desimal | "Angka stok belum benar" |
| Total modal | Wajib jika stok > 0 | "Isi total modal supaya laba bisa dihitung" |
| Isi satuan lain | > 0 | "Isi harus lebih dari 0" |
| Barcode | Unik | "Barcode dipakai oleh Indomie Goreng" |

### 6.4 Jual (F04)

Layar terpenting. Terbuka langsung dengan barang yang paling sering dijual di HP itu.

```
┌────────────────────────────────┐
│ ←  Jual                     ▦  │
│ [ 🔍 Cari barang             ] │
│ Sering dijual                  │
│ ┌─────────┐┌─────────┐┌──────┐ │
│ │ Cabai   ││Kangkung ││Telur │ │
│ │ 60rb/kg ││ 3rb/ikat││2rb   │ │
│ │ 3,25 kg ││ 15 ikat ││84 btr│ │
│ └─────────┘└─────────┘└──────┘ │
│ ┌─────────┐┌─────────┐┌──────┐ │
│ │ Tomat   ││ Bayam   ││ Mi   │ │
│ └─────────┘└─────────┘└──────┘ │
├────────────────────────────────┤
│ Cabai Rawit  0,083 kg    5.000 │
│ Kangkung     3 ikat      9.000 │
│ Total                Rp14.000  │
│ [ Kasbon ]  [     Simpan     ] │
└────────────────────────────────┘
```

Setiap kotak barang menampilkan foto di atas nama.

**Menambah barang**
- Satuan bulat (ikat, pcs, butir): satu ketukan = +1. Ketuk lagi untuk menambah.
- Satuan timbang (kg): ketuk membuka lembar jumlah.
- Tekan lama pada barang apa pun membuka lembar jumlah.
- Pindai barcode: +1 pada satuan pemilik barcode, pemindai tetap terbuka.

```
┌────────────────────────────────┐
│ Cabai Rawit       stok 3,25 kg │
│ [ Beli berapa Rp ] [ Berat ]   │
│          Rp5.000               │
│          = 0,083 kg            │
│ (2.000)(5.000)(10.000)(20.000) │
│ ┌─────┬─────┬─────┐            │
│ │  1  │  2  │  3  │  Harga     │
│ │  4  │  5  │  6  │  60.000/kg │
│ │  7  │  8  │  9  │  [ubah]    │
│ │ 000 │  0  │  ⌫  │            │
│ └─────┴─────┴─────┘            │
│ [          Tambah            ] │
└────────────────────────────────┘
```

- Tab "Berat" punya pilihan cepat 1 ons, ¼, ½, 1 kg. Tab terakhir diingat per barang.
- Jika barang punya beberapa satuan, tampilkan chip satuan di atas angka.
- "Ubah" harga hanya berlaku untuk transaksi ini. Disembunyikan jika `staffCanChangePrice` mati.

**Ketukan:** Catat → Jual → Kangkung → Simpan = 4.

**Simpan berarti lunas.** Tidak ada pertanyaan cara bayar, supaya penjualan biasa tetap 4 ketukan.

**Kasbon** membuka lembar berikut:

```
┌────────────────────────────────┐
│ Kasbon              Rp14.000   │
│ [ 🔍 Cari atau tulis nama    ] │
│ Sering kasbon                  │
│ (Bu Ani)(Pak Joko)(Mbak Rini)  │
│ ────────────────────────────── │
│ Bu Ani · rumah cat hijau       │
│ Kasbon sekarang      Rp125.000 │
│ Dibayar sekarang               │
│ [ Rp 4.000                   ] │
│ Menjadi              Rp135.000 │
│ [       Simpan kasbon        ] │
└────────────────────────────────┘
```

- "Dibayar sekarang" bernilai awal 0. Jika sama dengan total, catatan disimpan sebagai lunas atas nama pelanggan itu.
- Nama yang belum ada → "Tambah *Bu Tini*" cukup sekali ketuk; nomor HP dan ciri bisa menyusul. Jika ada nama mirip, tampilkan dulu: "Maksudnya Bu Tini (rumah pojok)?"
- Melewati batas → "Kasbon Bu Ani jadi Rp210.000, batasnya Rp200.000". Pilihan: **Ubah jumlah bayar** / Tetap kasbon.
- Tombol Kasbon tidak tampil untuk penjaga jika `staffCanGiveCredit` mati.
- **Ketukan** untuk pelanggan yang sering kasbon: Catat → Jual → Kangkung → Kasbon → Bu Ani → Simpan kasbon = 6.

**Setelah Simpan:** keranjang kosong, tetap di layar Jual, muncul "Tersimpan Rp14.000 · **Batalkan**" selama 6 detik. Batalkan pada catatan yang belum terkirim cukup menghapusnya dari antrean; jika sudah terkirim, panggil void.

**Stok kurang:** lembar "Stok tercatat kurang: Cabai Rawit, tercatat 0,05 kg, dijual 0,083 kg". Pilihan: **Tetap catat** (utama) / Ubah jumlah.

**Keluar dengan keranjang berisi:** keranjang disimpan sebagai draf lokal dan muncul lagi saat layar dibuka.

| Validasi | Pesan |
|---|---|
| Keranjang kosong | Tombol Simpan nonaktif |
| Jumlah 0 | Tombol Tambah nonaktif |
| Kasbon tanpa pelanggan | "Pilih siapa yang kasbon" |
| Dibayar melebihi total | "Lebih dari total belanja" |
| Nominal terlalu kecil (qty menjadi 0) | "Nominal terlalu kecil untuk harga ini" |
| Lebih dari 100 baris | "Maksimal 100 barang per catatan" |

### 6.5 Barang Masuk (F03)

Dirancang untuk mencatat belanjaan pasar sekaligus.

1. Pilih barang (cari, pindai, atau dari Daftar Belanja).
2. Isi jumlah, satuan, dan **total harga beli**. Tampilkan hasil hitung: "= Rp48.000/kg, modal sebelumnya Rp42.000".
3. Untuk kemasan: tanggal kedaluwarsa, opsional. Untuk segar: "Jual sebelum 1 Jan", bisa diubah.
4. Supplier dan catatan opsional, untuk seluruh belanja.
5. Simpan → jika modal suatu barang naik lebih dari 5%, tawarkan: "Modal 2 barang naik. Perbarui harga jual?" → Harga Hari Ini, tersaring untuk barang itu (OWNER, perlu sinyal).

| Field | Validasi | Pesan |
|---|---|---|
| Jumlah | > 0, maks 3 desimal | "Isi jumlah" |
| Total harga beli | ≥ 0, wajib diisi | "Isi total harga beli. Tulis 0 jika gratis" |
| Kedaluwarsa | Tidak sebelum hari ini | "Tanggal sudah lewat" |

### 6.6 Rusak/Susut (F05)

Pilih barang → jumlah → alasan berupa kartu ikon: Busuk/layu, Rusak, Kedaluwarsa, Susut timbangan, Dipakai sendiri, Lainnya. "Lainnya" wajib mengisi catatan.

Dari layar Segera Jual, tombol "Buang" membuka form ini dengan barang, sisa jumlah, dan alasan terisi.

### 6.7 Riwayat (F06)

- Dikelompokkan per hari, dengan total penjualan per hari. Pembayaran kasbon ikut tampil. Penjualan kasbon diberi label "Kasbon Rp10.000 · Bu Ani". Filter: jenis (termasuk Kasbon), tanggal, dan karyawan (OWNER).
- Ikon berwarna membedakan jenis catatan: hijau penjualan dan bayar kasbon, biru barang masuk, merah rusak.
- Catatan yang belum terkirim muncul di atas dengan ikon jam.
- Yang dibatalkan tetap tampil, dicoret, berlabel "Dibatalkan".
- **Detail:** semua item, pencatat, waktu. "Batalkan catatan" muncul jika `canVoid`, meminta alasan: Salah input / Pembeli batal / Lainnya.
- Membatalkan penjualan yang sudah dibayar menampilkan: "Kembalikan uang Rp4.000 ke pembeli."
- `STOCK_MOVED`: "Barang dari belanja ini sudah ada yang terjual, jadi tidak bisa dibatalkan. Hitung ulang stoknya lewat Stok Opname."

### 6.8 Harga Hari Ini (F07)

```
┌────────────────────────────────┐
│ ←  Harga Hari Ini              │
│ (Segar)(Semua)(Modal naik)     │
│ Cabai Rawit                    │
│ Modal 48.000                   │
│ kg    [−]  [ 65.000 ]  [+]     │
│ ons   [−]  [  7.000 ]  [+]     │
│ Laba 17.000/kg · sebelumnya    │
│ 60.000                         │
│ ────────────────────────────── │
│ Tomat                          │
│ Modal 9.000                    │
│ kg    [−]  [ 14.000 ]  [+]     │
│ [     Simpan 2 perubahan     ] │
└────────────────────────────────┘
```

- Tombol −/+ sebesar 500 untuk harga di bawah 10.000, selain itu 1.000.
- Harga di bawah modal ditandai merah dengan teks "Di bawah modal", tetapi tetap bisa disimpan.
- Mengubah harga satuan dasar tidak otomatis mengubah satuan lain; tampilkan saran "ons jadi 6.500?" yang bisa diketuk.
- Keluar dengan perubahan belum disimpan → konfirmasi.

### 6.9 Segera Jual dan Daftar Belanja (F08)

**Segera Jual:** kelompok "Lewat tanggal", "Hari ini", "Besok", "Beberapa hari lagi". Tiap baris: nama, sisa jumlah, "masuk 2 hari lalu", tombol "Buang". Untuk OWNER ada "Turunkan harga".

**Daftar Belanja:**

```
┌────────────────────────────────┐
│ ←  Daftar Belanja              │
│ Habis                          │
│ ☑ Kangkung        [−] 20 [+]   │
│ Menipis                        │
│ ☑ Cabai Rawit     [−]  4 [+] kg│
│   sisa 0,4 · laku 1,85/hari    │
│ Segera habis                   │
│ ☐ Telur           [−] 60 [+]   │
│ [ + Tambah barang lain ]       │
│ [ Kirim ke WhatsApp ] [ Belanja│
│                         selesai]│
└────────────────────────────────┘
```

- Jumlah saran bisa diubah. Centang disimpan lokal sampai belanja selesai.
- "Kirim ke WhatsApp" memakai menu bagikan Android dengan teks biasa.
- "Belanja selesai" membuka Barang Masuk dengan barang tercentang terisi, tinggal mengisi harga. Hanya untuk yang boleh mencatat barang masuk.

**Pengingat lokal:** setiap hari pukul 04.30 (bisa diubah atau dimatikan), hanya jika ada yang habis atau segera kedaluwarsa menurut data terakhir di HP. Notifikasi lain dan izinnya ada di bagian 6.14.

### 6.10 Stok Opname (F09)

1. **Mulai:** antrean HP ini harus kosong. Tampilkan pengingat "Pastikan HP penjaga sudah tersambung internet". Jika ada draft, tawarkan melanjutkan.
2. **Hitung:** pilih kategori, isi jumlah fisik per barang. Stok tercatat **disembunyikan sampai diisi**, supaya hasilnya jujur. Setelah diisi, tampil "Tercatat 3,167 · kurang 0,417 kg".
3. **Periksa:** hanya barang yang berselisih, dengan nilai rugi/lebih dalam Rupiah.
4. **Selesai:** konfirmasi "Stok 6 barang akan disesuaikan. Tidak bisa dibatalkan."

Setiap angka langsung disimpan ke server, jadi bisa dilanjutkan nanti. Jika sinyal putus, angka ditahan di layar dan dikirim lagi; tombol Selesai nonaktif sampai semuanya terkirim.

### 6.11 Laporan (F10)

- Pilihan rentang: Hari ini, 7 hari, 30 hari, pilih tanggal (maks 92 hari).
- Urutan isi: omzet dan laba kotor; uang masuk (tunai + bayar kasbon) dan kasbon baru; rekap laba kotor; grafik batang per hari (Laba / Omzet, awalnya Laba); rincian laba; kerugian menurut alasan; laba setelah kerugian; 10 barang teratas (tab Omzet / Laba / Terbuang).
- **Rekap laba kotor** ditulis dalam kalimat: "Laba naik Rp120.000 · 7 hari sebelumnya Rp550.000", rata-rata laba per hari jualan (hari tanpa penjualan tidak dihitung), hari paling untung, dan "Dari tiap penjualan Rp10.000, labanya sekitar Rp2.400". Pembandingnya rentang sama panjang tepat sebelumnya, diambil dengan `/reports/summary` kedua. Untuk "Hari ini" hanya menampilkan laba kemarin tanpa kata naik/turun, karena harinya belum selesai. Jika pembanding gagal dimuat, bagian itu disembunyikan.
- **Rincian laba:** per hari untuk rentang sampai 14 hari, per 7 hari untuk yang lebih panjang; terbaru di atas. Grafik dan rincian tidak tampil untuk rentang satu hari.
- Hari rugi: batang turun ke bawah garis dan berwarna merah.
- Ketuk batang untuk melihat angkanya. Grafik punya versi teks untuk pembaca layar.
- Jika omzet dan uang masuk berbeda, beri penjelasan singkat: "Selisihnya karena ada kasbon."
- Keterangan tetap: "Belum dikurangi listrik, sewa, dan gaji."
- Kosong: "Belum ada penjualan di rentang ini."

### 6.12 Lainnya, karyawan, pengaturan (F11)

- **Lainnya:** kartu nama dan peran, lalu menu berkelompok: Kasbon, Laporan, Stok Opname, Kategori, Supplier, Karyawan, Pengaturan, Ganti PIN, Belum Terkirim, Bantuan, Lisensi dan sumber foto, Keluar.
- **Karyawan:** tambah (nama, nomor HP, PIN sementara), nonaktifkan, reset PIN. Karyawan wajib mengganti PIN saat pertama masuk.
- **Pengaturan:** nama dan alamat warung, "Penjaga boleh mencatat barang masuk", "Penjaga boleh mengubah harga saat menjual", "Penjaga boleh memberi kasbon", peringatan kedaluwarsa kemasan (hari), jam buka, dan notifikasi (bagian 6.14).

### 6.13 Kasbon (F13)

**Daftar Kasbon**

```
┌────────────────────────────────┐
│ ←  Kasbon                      │
│ Total belum dibayar            │
│ Rp1.240.000 · 14 orang     👁  │
│ [ 🔍 Cari pelanggan          ] │
│ (Terlama)(Terbesar)(Semua)     │
│ ┌────────────────────────────┐ │
│ │ Pak Joko         Rp310.000 │ │
│ │ sejak 42 hari lalu         │ │
│ │ ! Lewat batas Rp200.000    │ │
│ ├────────────────────────────┤ │
│ │ Bu Ani           Rp135.000 │ │
│ │ sejak 8 hari · bayar 24 Des│ │
│ └────────────────────────────┘ │
│              [ + Pelanggan ]   │
└────────────────────────────────┘
```

- Default "Terlama", hanya yang masih berutang. "Semua" juga menampilkan yang lunas dan yang punya titipan ("Titip Rp5.000", warna hijau).
- STAFF tidak melihat total keseluruhan.
- Kosong: "Belum ada kasbon. Kasbon baru muncul di sini saat Anda menjual." Tombol: "Pindahkan utang dari buku" (OWNER).

**Buku Kasbon Pelanggan**

```
┌────────────────────────────────┐
│ ←  Bu Ani                   ⋮  │
│ Rumah cat hijau · 0812-9876... │
│ Sisa kasbon                    │
│ Rp135.000                      │
│ [   Bayar   ] [ Ingatkan WA ]  │
│ ────────────────────────────── │
│ Hari ini 08.15                 │
│ Cabai, Kangkung       +10.000  │
│                sisa 135.000    │
│ 24 Des                         │
│ Bayar                 −50.000  │
│                sisa 125.000    │
└────────────────────────────────┘
```

- Ketuk baris penjualan untuk melihat barangnya, berguna saat pelanggan bertanya "ini utang apa?". Penjaga hanya bisa membuka nota yang ia catat sendiri.
- **Ingatkan WA** membuka WhatsApp ke nomor pelanggan dengan pesan yang bisa diubah dulu: "Halo Bu Ani, sekadar mengingatkan catatan kasbon di Warung Bu Sri Rp135.000. Terima kasih 🙏". Aplikasi tidak pernah mengirim sendiri. Tanpa nomor HP, tombol meminta nomor dulu.
- Menu ⋮ (OWNER): Ubah data, Atur batas, Tambah utang lama, Hapus utang, Arsipkan.

**Bayar Kasbon:** pilih pelanggan (dilewati jika dari halamannya) → jumlah, dengan pilihan cepat **Lunas Rp135.000**, 20.000, 50.000, 100.000 → tampilkan "Sisa Rp85.000" → Simpan, dengan "Batalkan" selama 6 detik.

**Pindahkan utang dari buku:** satu layar berisi baris nama dan jumlah, supaya pemilik bisa memasukkan seluruh buku tulis sekaligus. Perlu sinyal. Baris yang gagal tetap tampil untuk dicoba lagi.

**Hapus utang:** wajib mengisi alasan, dengan konfirmasi "Utang Rp135.000 dianggap tidak akan dibayar dan dihitung sebagai kerugian."

| Field | Validasi | Pesan |
|---|---|---|
| Nama | 2–80 karakter | "Isi nama pelanggan" |
| Nomor HP | Opsional, format benar | "Nomor HP belum benar" |
| Jumlah bayar | > 0 | "Isi jumlah bayar" |
| Bayar melebihi kasbon | Pilihan, bukan larangan | "Lebih Rp15.000 dari sisa kasbon." → **Lunasi pas** / Simpan sebagai titipan |
| Batas kasbon | ≥ 0 atau kosong | "Kosongkan jika tanpa batas" |

### 6.14 Jam buka dan notifikasi

Semua notifikasi dibuat di HP, tanpa push dari server. Pengaturannya tersimpan di HP itu saja, langsung berlaku tanpa tombol Simpan, dan tidak terhapus saat keluar.

**Jam buka:** jam buka, jam tutup, dan hari buka. Awalnya 06.00–21.00 setiap hari. Jam tutup harus di hari yang sama dan sesudah jam buka.

| Notifikasi | Kapan | Isi |
|---|---|---|
| Barang perlu perhatian (OWNER) | Selama jam buka, setelah data disinkronkan (di latar belakang kira-kira tiap 15 menit) | Barang yang **baru** menipis, habis, harus segera dijual, atau lewat tanggal. Barang yang sama tidak diulang kecuali keadaannya memburuk. Di luar jam buka ditahan sampai buka lagi. |
| Rekap penjualan saat tutup (OWNER) | Jam tutup di hari buka | "Penjualan hari ini Rp412.000" · jumlah transaksi · laba kotor · kasbon baru · "Data pukul 20.45". Tanpa data hari itu: "Buka aplikasi untuk melihat penjualan hari ini." |
| Pengingat belanja subuh | Pukul 04.30, bisa diubah | Jumlah barang yang habis atau harus segera dijual |

- Masing-masing bisa dimatikan. Izin notifikasi diminta sekali saat OWNER pertama kali sampai di Beranda, dan lagi saat menyalakan notifikasi di Pengaturan atau membuka Daftar Belanja.
- Tepat waktu memerlukan izin alarm (`SCHEDULE_EXACT_ALARM`). Android 14 ke atas tidak memberikannya sejak awal; tanpa izin, Android bisa mundur sampai satu jam. Selama belum diizinkan, Pengaturan menampilkan "Izinkan tepat waktu".
- **Daftar notifikasi:** lonceng di kanan atas Beranda, dengan jumlah yang belum dilihat (maksimal "9+"). Isinya 50 notifikasi terakhir di HP itu, dikelompokkan per hari, terbaru di atas; yang baru diberi tanda "Baru". Ketuk untuk membuka layar terkait: Daftar Belanja, Segera Jual, atau Laporan. Tetap tercatat walau izin notifikasi ditolak. Kosong: "Belum ada notifikasi."
- Angka uang mengikuti setelan HP untuk layar terkunci.
- Saat keluar atau sesi berakhir, semua notifikasi dan jadwalnya dihapus.

## 7. Kebutuhan non-fungsional

- **Perangkat:** Android sesuai `minSdk` bawaan Flutter yang dipakai. Diuji di HP RAM 3 GB dan lebar 360 dp.
- **Kecepatan:** buka aplikasi sampai Beranda dari data lokal ≤ 2,5 detik; hasil pencarian ≤ 100 ms untuk 5.000 barang; gulir daftar tanpa patah.
- **Ukuran:** unduhan ≤ 30 MB.
- **Aksesibilitas:** kontras teks minimal 4,5:1, label untuk semua tombol ikon, tata letak tetap utuh di ukuran font 130%, bisa dipakai dengan TalkBack.
- **Izin:** kamera (saat memindai atau memotret) dan notifikasi. Jika kamera ditolak, input barcode manual tetap tersedia.
- **Keamanan:** token di `flutter_secure_storage`. Data lokal dihapus saat keluar.
- **Foto:** dikompres di HP ke maks 1.080 px sebelum diunggah.

## 8. Kriteria penerimaan

- [ ] Menjual 1 ikat kangkung dari Beranda selesai dalam 4 ketukan.
- [ ] "Cabai lima ribu" tercatat 0,083 kg dan tepat Rp5.000.
- [ ] Mode pesawat: 10 penjualan tersimpan, aplikasi ditutup paksa, sinyal kembali → semuanya terkirim tepat satu kali.
- [ ] Kasbon pelanggan baru dalam mode pesawat terkirim sebagai satu pelanggan dan satu transaksi.
- [ ] Saldo di halaman pelanggan selalu sama dengan jumlah baris di bukunya.
- [ ] Pesan pengingat tidak terkirim tanpa pengguna menekan kirim di WhatsApp.
- [ ] Satu catatan antrean yang gagal tidak menahan catatan lain.
- [ ] Akun penjaga tidak melihat modal atau laba di layar mana pun.
- [ ] Setiap layar data menangani state di bagian 4.
- [ ] Semua layar utuh di 360 dp dengan font 130%.
- [ ] Tiga dari tiga pemilik warung dalam uji coba bisa mencatat penjualan pertama tanpa bantuan.

## 9. Pembagian sprint

| Sprint | Layar |
|---|---|
| 1 | Tema dan komponen dasar, Auth, Barang, Form Barang, Pemindai |
| 2 | Jual, Barang Masuk, Rusak/Susut, Riwayat, antrean offline |
| 3 | Lembar Kasbon di layar Jual, Daftar Kasbon, Buku Kasbon Pelanggan, Bayar Kasbon, pindahkan utang dari buku |
| 4 | Harga Hari Ini, Segera Jual, Daftar Belanja, Stok Opname |
| 5 | Beranda lengkap, Laporan, Karyawan, Pengaturan, penyempurnaan offline |

Di Sprint 1–4, Beranda cukup menampilkan tombol cepat ke fitur yang sudah ada.
