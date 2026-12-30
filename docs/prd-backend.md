# PRD Backend — StokWarung

Logika bisnis, izin akses, validasi, dan edge case. Tabel ada di `schema.md`, bentuk payload di `api-contract.md`.

Versi 1.1 (MVP), 2026-12-29.

## 1. Ringkasan produk

### 1.1 Masalah

Pemilik warung kelontong dan sayur biasanya mengandalkan ingatan atau buku tulis. Akibatnya:

- Sayur busuk karena stok lama tidak dijual lebih dulu.
- Barang habis baru ketahuan saat ada pembeli.
- Harga berubah tiap hari, tetapi untungnya tidak diketahui.
- Kasbon tercatat di buku yang bisa hilang, dan saldonya sering diperdebatkan.
- Barang dibeli per dus dan dijual eceran, sehingga hitungan stok selalu meleset.

### 1.2 Pengguna

| Peran | Kebutuhan |
|---|---|
| **Pemilik** (OWNER) | Tahu stok, untung, kerugian, siapa yang masih berutang, dan apa yang harus dibeli besok subuh |
| **Penjaga** (STAFF) | Mencatat barang keluar secepat mungkin sambil melayani |

### 1.3 Ruang lingkup MVP

| ID | Fitur | Sprint |
|---|---|---|
| F01 | Daftar, masuk, sesi, PIN | 1 |
| F02 | Barang, kategori, satuan, barcode, foto | 1 |
| F03 | Barang masuk (belanja) | 2 |
| F04 | Penjualan, termasuk per nominal | 2 |
| F05 | Barang rusak dan susut | 2 |
| F06 | Riwayat dan pembatalan | 2 |
| F07 | Harga hari ini | 4 |
| F08 | Peringatan stok dan kedaluwarsa, daftar belanja | 4 |
| F09 | Stok opname | 4 |
| F10 | Dashboard dan laporan | 5 |
| F11 | Karyawan dan pengaturan warung | 5 |
| F12 | Offline dan sinkronisasi | 2 (transaksi), 3 (kasbon), 5 (penyempurnaan) |
| F13 | Pelanggan dan kasbon | 3 |

**Di luar MVP:** jatuh tempo dan bunga kasbon, utang warung ke supplier, struk dan printer, pembayaran QRIS, multi-warung, push notification dari server, pajak, versi iOS dan web.

### 1.4 Ukuran keberhasilan

Target awal, disesuaikan setelah uji coba di 5–10 warung:

- 60% warung masih mencatat minimal satu transaksi per hari di minggu ke-4.
- Median waktu mencatat penjualan satu barang ≤ 8 detik.
- Selisih opname kedua lebih kecil daripada opname pertama di sebagian besar warung.

## 2. Izin akses

| Tindakan | OWNER | STAFF |
|---|---|---|
| Lihat barang, stok, harga jual | ✅ | ✅ |
| Lihat harga modal, laba, nilai stok | ✅ | ❌ (field `null`) |
| Tambah/ubah barang, harga, kategori, supplier | ✅ | ❌ |
| Catat penjualan | ✅ | ✅ |
| Mengubah harga saat menjual | ✅ | Jika `staffCanChangePrice` |
| Catat barang rusak | ✅ | ✅ |
| Catat barang masuk | ✅ | Jika `staffCanPurchase` |
| Lihat pelanggan dan saldo kasbon | ✅ | ✅ |
| Beri kasbon, tambah pelanggan | ✅ | Jika `staffCanGiveCredit` |
| Terima pembayaran kasbon | ✅ | ✅ |
| Ubah pelanggan, batas kasbon, utang lama, hapus utang | ✅ | ❌ |
| Lihat transaksi | Semua | Milik sendiri |
| Batalkan transaksi | Semua, ≤ 30 hari | `SALE`, `WASTE`, dan pembayaran kasbon milik sendiri, di hari yang sama |
| Opname, laporan, karyawan, pengaturan | ✅ | ❌ |

Aturan pelaksanaan:

- `warungId` dan `role` dibaca dari database lewat `userId` di token pada setiap request, bukan dipercaya dari token. Dengan begitu akun yang dinonaktifkan langsung kehilangan akses.
- Data milik warung lain dibalas `404 NOT_FOUND`, bukan `403`, supaya keberadaannya tidak bocor. Berlaku juga saat STAFF membuka transaksi orang lain.
- STAFF melihat harga beli hanya pada pembelian yang ia catat sendiri: `subtotal` dan `totalAmount` terlihat, `avgCost` tetap `null`.
- `staffCanChangePrice = false`: server membandingkan `unitPrice` dengan harga sekarang **dan** harga di `PriceHistory` dalam 7 hari terakhir. Ditolak hanya jika tidak cocok dengan semuanya, supaya penjualan offline dengan harga lama tetap masuk.

## 3. Auth dan sesi (F01)

- **Nomor HP** dinormalkan ke `+62…`. Terima `08…`, `62…`, `+62…`, serta spasi dan tanda hubung. Panjang setelah `+62`: 9–12 digit, dimulai angka 8.
- **PIN** 6 digit. Tolak angka sama semua, urutan naik/turun, dan enam digit terakhir nomor HP (`WEAK_PIN`). Disimpan dengan argon2id.
- **Kunci akun:** 5 kali salah berturut-turut → terkunci 15 menit. Hitungan kembali 0 setelah berhasil masuk atau setelah masa kunci habis. Nomor yang tidak terdaftar tetap menjalankan hash tiruan dan membalas `INVALID_CREDENTIALS`.
- **Batas laju:** `/auth/login` dan `/auth/register` 10 kali per menit per IP. Endpoint lain 120 kali per menit per pengguna. Respons `401` di endpoint yang butuh login dibatasi 300 kali per menit per IP, supaya sesi yang sudah berakhir tidak membebani database. Hanya `401` yang dihitung, karena banyak pelanggan operator seluler berbagi satu IP. Antrean offline mematuhi `Retry-After`.
- **Token:** access 15 menit, refresh 60 hari, dirotasi setiap dipakai.
- **Toleransi rotasi:** sinyal jelek sering menghilangkan respons, jadi token yang sudah dirotasi masih diterima:
  - dalam 60 detik setelah dirotasi, atau
  - setelah itu, selama belum ada token penggantinya yang pernah dipakai untuk refresh. Pengganti yang tidak pernah dipakai itu dicabut dan diganti token baru.
- **Pencurian token:** seluruh `familyId` dicabut jika token lama dipakai lagi setelah penggantinya terpakai, atau jika token pengganti yang sudah dicabut dipakai. Risiko yang diterima: token curian yang penggantinya belum terpakai masih bisa dipakai sekali, tetapi sesi berakhir begitu pemiliknya refresh.
- Ganti PIN, reset PIN, dan nonaktifkan akun mencabut sesi terkait. Pada ganti PIN sendiri, sesi yang sedang dipakai tetap hidup; karena itu access token memuat `familyId`.
- **Lupa PIN:** STAFF di-reset oleh OWNER. OWNER di-reset lewat skrip admin `npm run admin:reset-pin -- <phone>` setelah verifikasi manual. Skrip ini menetapkan PIN acak dan `mustChangePin`.

**Tanpa OTP (sudah diputuskan).** Akibatnya nomor HP bukan bukti kepemilikan. Karena itu:

- Sebelum reset PIN pemilik, admin mencocokkan nama warung, perkiraan bulan daftar, dan tiga nama barang atau pelanggan, lalu menelepon balik ke nomor terdaftar.
- Setiap reset dicatat di terminal dan di file `ADMIN_LOG_FILE` (bawaan `logs/admin.log`): waktu, admin, dan `userId`. Jika file itu tidak bisa ditulis, reset dibatalkan.
- Aplikasi menyarankan pemilik memeriksa nomor HP sekali lagi sebelum menyelesaikan pendaftaran.

## 4. Mesin stok

Semua perubahan stok lewat `StockService.post()` dan `StockService.void()`.

### 4.1 Urutan proses satu transaksi

1. Validasi payload dan izin akses.
2. Cari `clientRef`. Jika sudah ada, bandingkan `payloadHash`, lalu balas ulang atau `IDEMPOTENCY_CONFLICT`.
3. Buka transaksi database (isolasi `READ COMMITTED`, timeout 10 detik).
4. Kunci baris `Product` dengan `SELECT … FOR UPDATE`, **diurutkan berdasarkan id**, lalu baris `Customer` jika ada. Urutan yang tetap mencegah dua transaksi saling mengunci.
5. Periksa barang dan satuan: milik warung, aktif, cocok.
6. Hitung `qtyBase = round(qty × factor, 3)`. Hasil 0 ditolak dengan `VALIDATION_ERROR`.
7. Untuk stok keluar tanpa `allowNegative`: jumlahkan kebutuhan **per barang** dari semua baris, lalu bandingkan dengan stok.
8. Proses item satu per satu: batch, movement, saldo, modal.
9. Simpan header, item, movement, `Product`, dan entri kasbon (bagian 5). Commit.
10. Jika terjadi deadlock (Prisma `P2034`), ulangi maksimal 3 kali dengan jeda acak. Jika `clientRef` bentrok karena dua request bersamaan (`P2002`), kembali ke langkah 2.

`payloadHash` dihitung dari `type`, `occurredAt`, `note`, `supplierId`, `customerId`, `paidAmount`, dan `items` persis seperti yang dikirim HP, sebelum `occurredAt` dikoreksi server. **`allowNegative`, `allowOverLimit`, dan `allowOverpay` tidak ikut dihitung**, karena request yang timeout bisa dikirim ulang dari antrean dengan nilai berbeda.

### 4.2 Barang masuk

Berlaku untuk `OPENING`, `PURCHASE`, dan `ADJUSTMENT` positif. `Q` = jumlah masuk, `S` = stok sebelum.

1. **Tutup minus dulu:** `c = min(Q, max(0, −S))`. Jika `c > 0`, buat movement `+c` dengan `batchId = NULL`.
2. **Buat batch** untuk sisanya, `Q − c`, jika lebih dari 0. `qtyInitial = qtyRemaining = Q − c`.
3. **Harga modal rata-rata**, hanya untuk `OPENING` dan `PURCHASE`:
   - `S ≤ 0` → `avgCost = subtotal ÷ Q`
   - `S > 0` → `avgCost = (S × avgCost + subtotal) ÷ (S + Q)`
4. `ADJUSTMENT` positif memakai `avgCost` sekarang dan tidak mengubahnya.

Tanggal kedaluwarsa: pakai `expiresOn` jika diisi. Jika kosong dan `FRESH`, tanggal lokal `occurredAt` + `freshDays`. Selain itu `NULL`. `expiresOn` di masa lalu ditolak pada `PURCHASE`, diukur terhadap tanggal `occurredAt`.

**Contoh:** stok cabai 2 kg, modal rata-rata 42.000. Beli 5 kg seharga 240.000.
`(2 × 42.000 + 240.000) ÷ 7 = 46.285,7143`

### 4.3 Barang keluar

Berlaku untuk `SALE`, `WASTE`, dan `ADJUSTMENT` negatif.

1. Ambil batch bersisa, urut `expiresOn` naik (`NULL` paling akhir), lalu `receivedAt`, lalu `id`.
2. Kurangi satu per satu. Satu movement per batch.
3. Jika batch habis tetapi masih kurang, buat movement untuk sisanya dengan `batchId = NULL`.
4. `costPerBase = avgCost`, `costTotal = round(qtyBase × avgCost)`. `avgCost` tidak berubah.

`WASTE` dengan alasan `EXPIRED` tetap memakai urutan yang sama, karena batch lewat tanggal memang berada paling depan.

**Contoh:** batch A 0,5 kg (kedaluwarsa besok), batch B 2 kg (lusa). Jual 0,8 kg → movement `−0,500` di A dan `−0,300` di B.

### 4.4 Stok minus

Barang fisik sering ada walaupun belum dicatat masuk. Menolak penjualan hanya membuat penjaga berhenti mencatat. Karena itu:

- Default: ditolak dengan `INSUFFICIENT_STOCK` dan rincian per barang.
- Pengguna memilih "Tetap catat", atau transaksi berasal dari antrean offline → `allowNegative: true`, dan stok boleh minus.
- Barang dengan stok minus muncul di dashboard sebagai `OUT`, dan disarankan untuk dihitung ulang.
- Modal penjualan yang terlanjur minus tidak dihitung ulang saat barang masuk. Laba periode itu bersifat perkiraan.

### 4.5 Pembatalan

Baris lama tidak dihapus. Sistem membuat movement pembalik (`isReversal = true`) pada item yang sama, lalu menandai transaksi `VOIDED`.

**`SALE` dan `WASTE`.** Untuk setiap item dengan jumlah kembali `R`:

1. Tutup minus dulu: `c = min(R, max(0, −S))`, movement `+c` tanpa batch.
2. Sisanya dikembalikan ke batch asal menurut urutan FEFO, maksimal sebanyak yang dulu diambil dari tiap batch.
3. Jika masih ada sisa (dulu keluar saat minus), buat batch baru dengan `receivedAt` = sekarang. Untuk barang segar, kedaluwarsanya dihitung dari hari ini.
4. `avgCost` tidak berubah. Barang yang sudah diarsipkan otomatis aktif lagi, supaya stoknya tidak tersembunyi.
5. Jika penjualan itu memuat kasbon, saldo pelanggan dikurangi `debtAmount` dalam transaksi database yang sama.

**`PURCHASE`.** Hanya boleh jika, untuk semua barang di dalamnya, movement terakhir masih milik transaksi ini. Selain itu `STOCK_MOVED`.

1. Balik movement persis seperti semula, batch menjadi 0.
2. Kembalikan `avgCost` ke `avgCostBefore`. Jika barang yang sama muncul beberapa kali, pakai nilai dari baris pertama.

Untuk `STOCK_MOVED`, aplikasi menyarankan opname. Koreksi harga beli yang sudah terlanjur dipakai tidak tersedia di MVP; pengaruhnya mengecil seiring pembelian berikutnya.

Batas waktu dihitung dari `createdAt`, bukan `occurredAt`, supaya transaksi offline yang baru masuk tetap bisa dibatalkan. "Hari yang sama" memakai zona waktu warung.

## 5. Kasbon (F13)

Semua perubahan saldo lewat `DebtService`, yang mengunci baris `Customer`, menulis `DebtEntry`, lalu memperbarui `debtBalance`, `debtSince`, dan `lastPaymentAt`.

### 5.1 Pengaruh ke saldo

| Kejadian | Saldo | Omzet | Kas masuk |
|---|---|---|---|
| Jual lunas | – | + total | + total |
| Jual dengan kasbon | + `debtAmount` | + total | + `paidAmount` |
| Bayar kasbon (`PAYMENT`) | − jumlah | – | + jumlah |
| Utang lama dari buku (`OPENING`) | + jumlah | – | – |
| Hapus utang (`WRITE_OFF`) | − jumlah | – | – |

Omzet dan laba diakui saat barang keluar, bukan saat kasbon dibayar. Karena itu laporan menampilkan **omzet** dan **kas masuk** sebagai dua angka terpisah.

### 5.2 Aturan

- `debtAmount = totalAmount − paidAmount`. Entri kasbon hanya ditulis jika `debtAmount > 0`.
- **Pembayaran tidak dipasangkan ke nota.** Pelanggan warung biasanya membayar "seratus ribu dulu", bukan melunasi nota tertentu.
- **Saldo negatif (titipan)** terjadi karena kelebihan bayar, atau karena kasbon yang sudah dibayar kemudian dibatalkan. Kasbon berikutnya otomatis memakai titipan itu.
- **`debtSince`** diisi `occurredAt` kejadian yang membuat saldo berubah dari ≤ 0 menjadi > 0, dan dikosongkan saat saldo kembali ≤ 0. Pembayaran sebagian tidak mengubahnya.
- **`lastPaymentAt`** adalah `occurredAt` terbaru dari `PAYMENT` yang `POSTED`. Dihitung ulang saat pembayaran dibatalkan.
- **Batas kasbon** dianggap terlewati jika `debtAmount > 0` dan `saldo + debtAmount > debtLimit`. Ini peringatan, bukan larangan: penjaga di lapangan yang memutuskan, dan pemilik melihat siapa yang melewati batas.
- **Pelanggan baru dari HP offline** dikirim sebelum penjualannya. Karena id dibuat di HP dan nama boleh sama, pengiriman ulang tidak menghasilkan pelanggan ganda.
- Pelanggan yang diarsipkan tidak bisa kasbon (`CUSTOMER_ARCHIVED`). Pembayaran tetap diterima, dan pelanggannya otomatis aktif lagi.

**Contoh:** saldo Bu Ani 125.000. Belanja 14.000, dibayar 4.000 → kasbon 10.000, saldo 135.000. Bayar 50.000 → saldo 85.000.

### 5.3 Pembatalan

- Membalik entri dengan `isReversal = true`, lalu menandai catatan `VOIDED`. Pembatalan kedua tidak mengubah apa pun.
- Batas waktu sama dengan transaksi stok (bagian 2). `OPENING` dan `WRITE_OFF` hanya oleh OWNER.
- Membatalkan penjualan tidak mengembalikan uang `paidAmount` secara otomatis. Aplikasi mengingatkan jumlah yang harus dikembalikan.

### 5.4 Validasi

| Field | Aturan |
|---|---|
| Nama pelanggan | 2–80 karakter |
| Nomor HP | Opsional, format sama dengan akun |
| `debtLimit` | 0–100.000.000 atau `null` |
| Jumlah bayar, utang lama, hapus utang | 1–100.000.000 |
| `paidAmount` | 0 sampai total nota |

Nama, nomor HP, dan utang pelanggan adalah data pribadi. Data ini hanya terlihat oleh akun warung itu dan tidak ditulis ke log.

## 6. Barang dan harga (F02, F07)

| Field | Aturan |
|---|---|
| Nama barang | 2–100 karakter, spasi dirapikan |
| Nama satuan | 1–20 karakter, unik per barang |
| Harga jual | 0–100.000.000 |
| `factor` | 0,0001–100.000, maks 4 desimal |
| Barcode | 4–32 karakter alfanumerik; string kosong menjadi `NULL` |
| `minStock` | 0–99.999.999, maks 3 desimal |
| `freshDays` | 1–60, wajib untuk `FRESH`, dilarang untuk `PACKAGED` |
| Satuan per barang | Maks 10 |
| Barang aktif per warung | Maks 5.000 |

- Membuat barang dengan `opening` menghasilkan transaksi `OPENING` dalam transaksi database yang sama. `clientRef`-nya dibuat server.
- Setiap perubahan harga jual menulis `PriceHistory`. Harga yang sama tidak menulis apa pun.
- `PATCH /prices` menolak id satuan yang muncul dua kali.
- Barcode dan nama milik barang yang diarsipkan tetap terpakai. Aplikasi menawarkan mengaktifkan barang lama.
- Mengubah `freshDays` hanya memengaruhi barang masuk berikutnya.
- **Foto:** periksa isi file, bukan ekstensinya. Ubah ke WebP maks 800 px, buang metadata (termasuk lokasi GPS), beri nama acak. Simpan lewat antarmuka `FileStorage`; MVP memakai disk lokal, nanti bisa diganti S3.

## 7. Peringatan dan daftar belanja (F08)

**Akan kedaluwarsa:** batch bersisa dengan `daysLeft ≤ batas`.
- `FRESH`: batas 1 hari.
- `PACKAGED`: batas `Warung.expiryAlertDays`.
- `daysLeft < 0` dihitung sebagai `expired`, terpisah dari `expiring`.

**Saran belanja**, untuk barang aktif:

- `avgDailySales` = jumlah terjual 7 hari terakhir ÷ 7. Jika barang baru dibuat kurang dari 7 hari lalu, bagi dengan umurnya (minimal 1). `WASTE` tidak dihitung sebagai penjualan.
- Masuk daftar jika:
  - `OUT`: stok ≤ 0, dan (`minStock > 0` atau pernah terjual dalam 30 hari)
  - `LOW`: 0 < stok ≤ `minStock`
  - `SOON`: stok < `avgDailySales`
- `target = max(2 × minStock, avgDailySales × hari)`. `hari` = 7 untuk `PACKAGED`, `min(freshDays, 2)` untuk `FRESH` supaya sayur tidak menumpuk.
- `suggestedQty = ceil(target − stok)`, minimal 1. Stok minus dianggap 0.
- Urutan: `OUT`, `LOW`, `SOON`, lalu nama.

**Contoh:** cabai, stok 0,4 kg, minimum 1, terjual 1,85/hari, segar 4 hari → target `max(2; 3,7) = 3,7` → saran `ceil(3,3) = 4` kg.

## 8. Stok opname (F09)

Opname boleh sebagian, misalnya hanya rak sayur. Barang yang tidak dihitung tidak berubah.

1. Mulai → `DRAFT`. Hanya satu draft per warung.
2. Setiap barang dihitung → simpan `countedQty`, dan `systemQty` = stok server **saat itu**. Menghitung ulang menimpa keduanya.
3. Selesai → untuk tiap item, `delta = countedQty − systemQty`. Delta diterapkan ke stok **sekarang**, bukan menimpa stok, sehingga penjualan di antara penghitungan dan penyelesaian tidak hilang.
4. Semua delta bukan nol menjadi satu transaksi `ADJUSTMENT`. Jika semuanya nol, tidak ada transaksi.

**Contoh:** tercatat 10, dihitung 8 (delta −2). Sebelum selesai, terjual 3 sehingga stok 7. Hasil akhir 7 − 2 = 5, sesuai dengan fisik 8 − 3.

`diffValue` = jumlah `delta × avgCost` saat selesai; negatif berarti rugi. Saat masih draft, nilainya perkiraan.

**Keterbatasan:** penjualan offline yang terjadi sebelum penghitungan tetapi baru terkirim sesudahnya akan mengurangi stok dua kali. Penanganannya di aplikasi: antrean HP itu harus kosong sebelum opname, dan ada pengingat agar HP lain disambungkan dulu.

## 9. Dashboard dan laporan (F10)

- Hanya transaksi dan catatan kasbon `POSTED`. Pengelompokan hari memakai `occurredAt` di zona waktu warung.
- Di SQL, konversi dengan offset tetap (`+07:00`, `+08:00`, `+09:00`), bukan nama zona, karena tabel zona waktu MySQL sering belum terisi. Indonesia tidak memakai DST.

| Angka | Rumus |
|---|---|
| Omzet | `SUM(totalAmount)` dari `SALE` |
| Modal terjual | `SUM(totalCost)` dari `SALE` |
| Laba kotor | Omzet − modal terjual |
| Kerugian barang | `SUM(totalCost)` dari `WASTE` |
| Selisih opname (`adjustmentCost`) | `−SUM(totalCost)` dari `ADJUSTMENT`; positif berarti rugi |
| Kas masuk | `SUM(paidAmount)` dari `SALE` + `SUM(amount)` dari `PAYMENT` |
| Kasbon baru | `SUM(debtAmount)` dari `SALE` |
| Utang dihapus | `SUM(amount)` dari `WRITE_OFF` |
| Total kasbon (dashboard) | `SUM(debtBalance)` pelanggan dengan saldo > 0 |
| Laba setelah kerugian | Laba kotor − kerugian − selisih opname − utang dihapus |
| Nilai stok | `SUM(max(stockQty, 0) × avgCost)` barang aktif |

Label di aplikasi memakai "laba kotor", bukan "untung bersih", karena listrik, sewa, dan gaji tidak dicatat.

`OWN_USE` termasuk kerugian barang, tetapi ditampilkan sebagai baris tersendiri.

## 10. Edge case wajib diuji

| # | Kasus | Hasil yang diharapkan |
|---|---|---|
| E01 | Dua HP menjual barang terakhir bersamaan | Satu berhasil, satu `INSUFFICIENT_STOCK` |
| E02 | Request sama dikirim dua kali, termasuk bersamaan | Satu transaksi, respons kedua `replayed: true` |
| E03 | `clientRef` sama, isi beda | `IDEMPOTENCY_CONFLICT` |
| E04 | Timeout, lalu dikirim ulang dengan `allowNegative: true` | Dikenali sebagai transaksi yang sama |
| E05 | Barang sama dalam dua baris, masing-masing cukup tetapi totalnya tidak | `INSUFFICIENT_STOCK` |
| E06 | Jual saat stok 0 dengan `allowNegative`, lalu beli | Minus tertutup, batch hanya berisi sisanya, I1–I3 benar |
| E07 | Jual, stok menjadi minus oleh penjualan lain, lalu penjualan pertama dibatalkan | Minus ditutup dulu, I1–I3 benar |
| E08 | Batalkan pembelian yang sudah terjual sebagian | `NOT_VOIDABLE` / `STOCK_MOVED` |
| E09 | Pembatalan ditekan dua kali | Stok hanya kembali sekali |
| E10 | Jual cabai Rp5.000 dengan harga 60.000/kg | Qty 0,083, subtotal tepat 5.000 |
| E11 | Nominal terlalu kecil sehingga qty menjadi 0,000 | `VALIDATION_ERROR` |
| E12 | Beli 1 dus (40 pcs) Rp115.000, jual 1 pcs | Modal 2.875 |
| E13 | Barang gratis, `subtotal` 0 | Diterima, `avgCost` turun |
| E14 | Harga berubah saat HP offline | Penjualan diterima, `listPrice` berbeda dari `unitPrice` |
| E15 | Jam HP maju dua hari | `occurredAt` menjadi waktu server |
| E16 | Transaksi pukul 23.30 WITA | Masuk ke hari yang benar di `Asia/Makassar` |
| E17 | Barang diarsipkan saat penjualan offline menunggu | `PRODUCT_ARCHIVED`, penjualan tetap di antrean "Perlu dicek" |
| E18 | Penjualan terjadi di tengah opname | Contoh di bagian 8 |
| E19 | STAFF meminta barang dan transaksi | Semua field 🔒 bernilai `null` |
| E20 | Id milik warung lain di semua endpoint | `404` |
| E21 | STAFF dinonaktifkan saat tokennya masih berlaku | Request berikutnya `ACCOUNT_INACTIVE` |
| E22 | Refresh token dipakai ulang setelah 60 detik, penggantinya sudah terpakai | Seluruh keluarga token dicabut |
| E22b | Sama, tetapi penggantinya belum pernah terpakai (respons hilang) | Token baru diberikan, pengganti lama dicabut |
| E23 | OWNER terakhir menonaktifkan dirinya | `LAST_OWNER` |
| E24 | Penjualan dikasbon sebagian | Contoh di 5.2, I6 dan I7 benar |
| E25 | Dua HP menerima pembayaran pelunasan yang sama saat offline | Keduanya masuk, saldo negatif tampil sebagai titipan, salah satu bisa dibatalkan |
| E26 | Pembayaran dikirim dua kali dengan `clientRef` sama | Saldo berkurang sekali |
| E27 | Batalkan penjualan kasbon yang sudah dilunasi | Stok kembali, saldo menjadi negatif |
| E28 | Pelanggan baru dan kasbonnya dibuat offline, lalu dikirim ulang | Satu pelanggan, satu transaksi |
| E29 | Kasbon tanpa `customerId` | `VALIDATION_ERROR`, stok tidak berubah |
| E30 | `INSUFFICIENT_STOCK` pada penjualan kasbon | Saldo tidak berubah |
| E31 | Penjaga memberi kasbon saat `staffCanGiveCredit` mati | `CREDIT_NOT_ALLOWED` |
| E32 | Kasbon dan pembayaran pelanggan yang sama bersamaan | Saldo akhir benar, I7 benar |
| E33 | Dua barang dan satu pelanggan diproses dua HP dengan urutan berbeda | Tidak ada deadlock yang sampai ke pengguna |

## 11. Kebutuhan non-fungsional

- **Kecepatan:** p95 `POST /transactions/*` ≤ 500 ms untuk 10 item; laporan 31 hari ≤ 1 detik, dengan 5.000 barang dan 100.000 transaksi.
- **Keamanan:** HTTPS wajib, `helmet`, body JSON maks 256 KB, rahasia di environment variable, akun database aplikasi tanpa hak `DROP`. `NODE_ENV` wajib diisi; tanpa itu server tidak mau berjalan.
- **Log:** JSON dengan `requestId`, `userId`, `warungId`, durasi, dan kode error. PIN, token, nomor HP, dan nama pelanggan disamarkan.
- **Backup:** harian lewat `npm run db:backup`, disimpan 14 hari. `npm run db:restore` memulihkan ke database kosong lalu memeriksa I1–I8. Pemulihan diuji sebelum rilis dan setiap tiga bulan.
- **Versi aplikasi:** `MIN_APP_VERSION` di environment. Di bawahnya dibalas `APP_OUTDATED`.
- **Pekerjaan terjadwal harian:** hapus refresh token yang kedaluwarsa lebih dari 7 hari, dan jalankan `check:stock`. Jika invarian rusak, catat log tingkat error.

## 12. Catatan keputusan

| # | Pertanyaan | Keputusan | Status |
|---|---|---|---|
| D1 | Verifikasi nomor HP dengan OTP? | Tidak. Lupa PIN pemilik ditangani manual oleh admin. | Diputuskan 2026-12-29 |
| D2 | Kasbon pelanggan? | Masuk MVP (F13). | Diputuskan 2026-12-29 |
| D3 | Framework backend? | Express 5 + TypeScript: cukup untuk skala ini, sedikit lapisan, dan mudah dipelihara tim kecil. | Diputuskan 2026-12-29 |
| D4 | Satu akun untuk beberapa warung? | Tidak di MVP. Jika berubah: tabel `Membership` dan pemilih warung. | Asumsi |
| D5 | Penjaga boleh mencatat belanja? | Mati secara default, bisa dinyalakan. | Asumsi |
| D6 | Penjaga boleh memberi kasbon? | Nyala secara default, bisa dimatikan. | Asumsi |

## 13. Kriteria selesai per sprint

Tabel kasbon dan kolom pembayaran dibuat di **migrasi pertama**, supaya tabel penjualan tidak perlu diubah di Sprint 3.

- **Sprint 1:** pemilik bisa daftar, masuk, dan membuat barang dengan beberapa satuan dan stok awal. E19–E23 lolos untuk endpoint yang ada.
- **Sprint 2:** semua jenis transaksi dan pembatalan berjalan; semua penjualan masih lunas. E01–E17 lolos, invarian stok diperiksa di setiap tes.
- **Sprint 3:** kasbon lengkap, termasuk offline. E24–E33 lolos, I6–I8 diperiksa di setiap tes.
- **Sprint 4:** harga massal, peringatan, daftar belanja, opname. E18 lolos.
- **Sprint 5:** laporan cocok dengan perhitungan manual pada data contoh, uji beban lolos, backup sudah diuji pulih.
