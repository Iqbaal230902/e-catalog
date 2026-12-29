# api-contract.md — Kontrak API StokWarung

Kesepakatan antara backend dan mobile. Disetujui **sebelum** kedua sisi mulai mengerjakan fitur terkait.

- Base URL: `https://<domain>/api/v1`
- Format: JSON UTF-8. Unggah foto memakai `multipart/form-data`.
- Versi dokumen: 1.3 (MVP)

## 1. Aturan umum

### 1.1 Header

| Header | Wajib | Isi |
|---|---|---|
| `Authorization: Bearer <accessToken>` | Ya, kecuali endpoint bertanda Publik | JWT, berlaku 15 menit |
| `X-App-Version` | Ya | Versi aplikasi, misalnya `1.2.0` |

`X-App-Version` berbentuk `MAJOR.MINOR.PATCH`. Kosong atau salah format → `VALIDATION_ERROR`; di bawah versi minimum → `APP_OUTDATED`. `/health` dan `/files` tidak memerlukannya.

Server selalu membalas `X-Request-Id`. Tampilkan di layar error supaya mudah dilacak.

### 1.2 Tipe data

| Data | Bentuk di JSON | Contoh |
|---|---|---|
| Uang | integer Rupiah | `14000` |
| Qty | **string** desimal, maks 3 angka di belakang titik | `"0.083"` |
| `factor`, `avgCost` | **string** desimal, maks 4 angka | `"45000.0000"` |
| Waktu | ISO 8601 UTC | `"2026-12-28T01:15:00.000Z"` |
| Tanggal | `YYYY-MM-DD`, menurut zona waktu warung | `"2026-12-30"` |
| Id | UUID | |

Karakter kontrol dan karakter tak terlihat di dalam nama dibuang sebelum divalidasi.

Request yang mengirim qty sebagai angka ditolak dengan `VALIDATION_ERROR`. Field yang tidak dikenal juga ditolak.

### 1.3 Bentuk respons

Sukses:

```json
{ "data": {}, "meta": {} }
```

Gagal:

```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Data belum lengkap",
    "details": { "fields": { "items.0.qty": "Jumlah harus lebih dari 0" } },
    "requestId": "0197..."
  }
}
```

Mobile mengambil keputusan dari `code`, bukan dari `message`.

### 1.4 Paginasi

Parameter `limit` (default 50, maks 200) dan `cursor`. Respons berisi `meta.nextCursor`, `null` jika sudah habis. Cursor tidak untuk diurai oleh klien.

### 1.5 Pengiriman ulang yang aman

Semua `POST /transactions/*`, `/customers/{id}/payments`, dan `/customers/{id}/adjustments` wajib membawa `clientRef` (UUID buatan HP).

- Ref baru → `201`.
- Ref sama, isi sama → `200` dengan catatan yang sudah ada, `meta.replayed: true`. Stok dan saldo tidak berubah lagi.
- Ref sama, isi beda → `409 IDEMPOTENCY_CONFLICT`.

### 1.6 Data yang disembunyikan dari STAFF

Field bertanda 🔒 selalu dikirim, tetapi bernilai `null` untuk STAFF.

## 2. Ringkasan endpoint

O = OWNER, S = STAFF.

| Method | Path | Akses |
|---|---|---|
| GET | `/health` | Publik |
| POST | `/auth/register` | Publik |
| POST | `/auth/login` | Publik |
| POST | `/auth/refresh` | Publik |
| POST | `/auth/logout` | O S |
| GET | `/me` | O S |
| POST | `/me/pin` | O S |
| GET | `/warung` | O S |
| PATCH | `/warung` | O |
| GET, POST | `/staff` | O |
| PATCH | `/staff/{id}` | O |
| POST | `/staff/{id}/reset-pin` | O |
| GET | `/categories` | O S |
| POST | `/categories` | O |
| PATCH, DELETE | `/categories/{id}` | O |
| GET | `/suppliers` | O, S jika `staffCanPurchase` |
| POST | `/suppliers` | O |
| PATCH | `/suppliers/{id}` | O |
| GET | `/products` | O S |
| GET | `/products/{id}` | O S |
| POST | `/products` | O |
| PATCH | `/products/{id}` | O |
| POST | `/products/{id}/archive`, `/products/{id}/restore` | O |
| PUT, DELETE | `/products/{id}/image` | O |
| POST | `/products/{id}/units` | O |
| PATCH | `/products/{id}/units/{unitId}` | O |
| GET | `/products/{id}/movements` | O |
| PATCH | `/prices` | O |
| POST | `/transactions/sales` | O S |
| POST | `/transactions/purchases` | O, S jika `staffCanPurchase` |
| POST | `/transactions/wastes` | O S |
| GET | `/transactions`, `/transactions/{id}` | O semua, S milik sendiri |
| POST | `/transactions/{id}/void` | O, S terbatas |
| GET | `/customers`, `/customers/{id}`, `/customers/{id}/entries` | O S |
| POST | `/customers` | O, S jika `staffCanGiveCredit` |
| PATCH | `/customers/{id}` | O |
| POST | `/customers/{id}/payments` | O S |
| POST | `/customers/{id}/adjustments` | O |
| GET | `/debt-records` | O semua, S milik sendiri |
| POST | `/debt-records/{id}/void` | O, S terbatas |
| GET, POST | `/opnames` | O |
| GET | `/opnames/{id}` | O |
| PUT, DELETE | `/opnames/{id}/items/{productId}` | O |
| POST | `/opnames/{id}/complete`, `/opnames/{id}/cancel` | O |
| GET | `/dashboard` | O S |
| GET | `/expiring` | O S |
| GET | `/restock-suggestions` | O S |
| GET | `/reports/summary`, `/reports/products` | O |

### GET /health

Untuk pemantau server. Tanpa header wajib, dan tidak memeriksa database. `200`: `{ "data": { "status": "ok" } }`.

## 3. Auth dan akun

### POST /auth/register

Membuat warung, akun OWNER, dan kategori awal sekaligus.

```json
{
  "warungName": "Warung Bu Sri",
  "name": "Sri",
  "phone": "081234567890",
  "pin": "482913",
  "timezone": "Asia/Jakarta"
}
```

`201`:

```json
{
  "data": {
    "accessToken": "eyJ...",
    "refreshToken": "q8Zk...",
    "user": {
      "id": "0197a1...", "name": "Sri", "phone": "+6281234567890",
      "role": "OWNER", "mustChangePin": false
    },
    "warung": {
      "id": "0197a0...", "name": "Warung Bu Sri", "address": null,
      "timezone": "Asia/Jakarta", "staffCanPurchase": false,
      "staffCanChangePrice": true, "staffCanGiveCredit": true,
      "expiryAlertDays": 7
    }
  }
}
```

Error: `PHONE_TAKEN`, `WEAK_PIN`, `VALIDATION_ERROR`.

`timezone`: `Asia/Jakarta`, `Asia/Makassar`, atau `Asia/Jayapura`.

### POST /auth/login

Body `{ "phone", "pin" }`. Respons `200` sama seperti register.
Error: `INVALID_CREDENTIALS`, `ACCOUNT_LOCKED` (`details.retryAfterSeconds`), `ACCOUNT_INACTIVE`.

### POST /auth/refresh

Body `{ "refreshToken" }`. Respons `200`: `{ "data": { "accessToken", "refreshToken" } }`.
Token lama diganti. Jika respons tidak sampai, kirim ulang token lama: tetap diterima selama penggantinya belum pernah dipakai. Error: `SESSION_EXPIRED`, dan pengguna harus masuk lagi.

### POST /auth/logout

Body `{ "refreshToken" }`. Respons `204`.

### GET /me

`{ "data": { "user": {}, "warung": {} } }`, bentuknya sama seperti register.

### POST /me/pin

Body `{ "currentPin", "newPin" }`. Respons `204`. Sesi di HP lain berakhir.
Error: `INVALID_CREDENTIALS`, `WEAK_PIN`, `ACCOUNT_LOCKED`. `currentPin` yang salah ikut dihitung ke batas 5 kali salah, sama seperti saat masuk.

### GET /warung, PATCH /warung

PATCH menerima sebagian dari: `name`, `address`, `staffCanPurchase`, `staffCanChangePrice`, `staffCanGiveCredit`, `expiryAlertDays`. Zona waktu tidak bisa diubah setelah daftar.

### Staff

- `GET /staff` → daftar `{ id, name, phone, role, isActive }`, termasuk OWNER.
- `POST /staff` body `{ "name", "phone", "pin" }` → `201`. PIN ini sementara, `mustChangePin: true`.
- `PATCH /staff/{id}` body `{ "name"?, "isActive"? }`. Menonaktifkan akun mengakhiri semua sesinya.
- `POST /staff/{id}/reset-pin` body `{ "pin" }` → `204`.

Error: `PHONE_TAKEN`, `WEAK_PIN`, `LAST_OWNER`, `NOT_FOUND`.

Selama `mustChangePin: true`, semua endpoint selain `/me`, `/me/pin`, dan `/auth/*` membalas `403 PIN_CHANGE_REQUIRED`.

## 4. Kategori dan supplier

- `GET /categories` → seluruh daftar `{ id, name, sortOrder }`, tanpa paginasi.
- `POST /categories` body `{ "name", "sortOrder"? }`; `PATCH /categories/{id}` sebagian field.
- `DELETE /categories/{id}` → `204`. Barang di dalamnya menjadi tanpa kategori.
- `GET /suppliers` → `{ id, name, phone, note, archived }`.
- `POST /suppliers` body `{ "name", "phone"?, "note"? }`; `PATCH /suppliers/{id}` sebagian field, ditambah `archived`.

Error nama ganda: `DUPLICATE_NAME`.

## 5. Barang

### Objek Product

```json
{
  "id": "0197b1...",
  "name": "Cabai Rawit",
  "kind": "FRESH",
  "categoryId": "0197a5...",
  "freshDays": 4,
  "minStock": "1.000",
  "stockQty": "3.250",
  "stockStatus": "OK",
  "nearestExpiry": "2026-12-30",
  "avgCost": "45000.0000",
  "imageUrl": "https://<domain>/files/8f2c...webp",
  "archived": false,
  "updatedAt": "2026-12-28T01:15:00.000Z",
  "units": [
    { "id": "0197b2...", "name": "kg", "factor": "1.0000", "isBase": true, "sellPrice": 60000, "barcode": null, "archived": false },
    { "id": "0197b3...", "name": "ons", "factor": "0.1000", "isBase": false, "sellPrice": 6500, "barcode": null, "archived": false }
  ]
}
```

- `avgCost` 🔒
- `stockStatus`: `OUT` jika stok ≤ 0; `LOW` jika 0 < stok ≤ `minStock`; selain itu `OK`.
- `nearestExpiry`: tanggal kedaluwarsa terdekat dari batch yang masih bersisa, atau `null`.

### GET /products

Dipakai untuk mengisi dan menyegarkan data di HP. Pencarian dan filter dilakukan di HP.

Query: `updatedAfter?`, `cursor?`, `limit?`, `includeArchived?` (default `false`). Urut `updatedAt`, `id` naik.

`meta`: `{ "nextCursor", "serverTime" }`.

Cara sinkronisasi:
1. Pertama kali: ambil semua halaman tanpa `updatedAfter`.
2. Simpan `serverTime` dari **halaman pertama**.
3. Berikutnya: kirim `updatedAfter` = nilai tersimpan dikurangi 60 detik, dengan `includeArchived=true`. Timpa data lokal berdasarkan `id`.

### POST /products

```json
{
  "name": "Cabai Rawit",
  "kind": "FRESH",
  "categoryId": "0197a5...",
  "freshDays": 4,
  "minStock": "1",
  "baseUnit": { "name": "kg", "sellPrice": 60000, "barcode": null },
  "units": [{ "name": "ons", "factor": "0.1", "sellPrice": 6500, "barcode": null }],
  "opening": { "qty": "2.5", "totalCost": 112500, "expiresOn": null }
}
```

Batas 5.000 barang aktif per warung dan 10 satuan aktif per barang. Melewatinya → `VALIDATION_ERROR`, juga saat memulihkan barang atau satuan.

`units` dan `opening` opsional. `opening.qty` dalam satuan dasar. `opening.expiresOn` antara tahun 2000 dan 2100. Respons `201` berisi Product.

Error: `DUPLICATE_PRODUCT` dan `DUPLICATE_BARCODE`, keduanya dengan `details: { "productId", "productName", "archived" }`, supaya aplikasi bisa menawarkan "Buka barang" atau "Aktifkan lagi".

### PATCH /products/{id}

Sebagian dari `name`, `categoryId`, `freshDays`, `minStock`. `kind` dan stok tidak bisa diubah di sini.

### Arsip dan pulihkan

`POST /products/{id}/archive` → `200` Product. Ditolak dengan `PRODUCT_HAS_STOCK` kalau stok bukan 0, dan `PRODUCT_IN_OPNAME` kalau ada di opname yang sedang berjalan.
`POST /products/{id}/restore` → `200` Product.

### Foto

`PUT /products/{id}/image`: field `file`, JPEG/PNG/WebP, maks 2 MB. Respons `200` Product.
`DELETE /products/{id}/image` → `200` Product. Error: `FILE_TOO_LARGE`, `UNSUPPORTED_FILE`.

`imageUrl` menunjuk ke `GET /files/{nama}` (di luar `/api/v1`), yang publik dan tanpa header. Nama file acak dan berganti setiap foto diganti, jadi hasilnya boleh disimpan di cache selamanya.

### Satuan

`POST /products/{id}/units` body `{ "name", "factor", "sellPrice", "barcode"? }` → `201` Product.
`PATCH /products/{id}/units/{unitId}` menerima sebagian dari `name`, `factor`, `sellPrice`, `barcode`, `archived` → `200` Product.

Error: `UNIT_IN_USE` (mengubah `factor` yang sudah dipakai), `BASE_UNIT_LOCKED` (mengarsipkan atau mengubah `factor` satuan dasar), `DUPLICATE_NAME`, `DUPLICATE_BARCODE`.

### PATCH /prices

Mengubah banyak harga sekaligus, untuk layar Harga Hari Ini. Semua berhasil atau semua gagal.

```json
{ "items": [
  { "productUnitId": "0197b2...", "sellPrice": 65000 },
  { "productUnitId": "0197b3...", "sellPrice": 7000 }
] }
```

Maks 200 item. Respons `200`: `{ "data": { "updated": 2 } }`.

### GET /products/{id}/movements

Paginasi, terbaru dulu. Satu baris per item transaksi, bukan per batch.

```json
{ "data": [{
  "transactionId": "0197c1...", "type": "SALE", "isReversal": false,
  "occurredAt": "2026-12-28T01:15:00.000Z",
  "qtyChange": "-0.083", "balanceAfter": "3.167",
  "createdByName": "Sri"
}], "meta": { "nextCursor": null } }
```

## 6. Transaksi stok

Field bersama:

| Field | Aturan |
|---|---|
| `clientRef` | UUID, wajib |
| `occurredAt` | Waktu kejadian di HP. Waktu di masa depan diganti waktu server. Lebih tua dari 30 hari ditolak. |
| `note` | Opsional, maks 255 karakter |
| `items` | 1–100 item. Barang yang sama boleh muncul lebih dari sekali. |

### POST /transactions/sales

```json
{
  "clientRef": "5d0c7d0e-6a0b-4b4e-9a0e-2f6f5f0a1b11",
  "occurredAt": "2026-12-28T01:15:00.000Z",
  "allowNegative": false,
  "allowOverLimit": false,
  "customerId": "0197d1...",
  "paidAmount": 4000,
  "note": null,
  "items": [
    { "productId": "0197b1...", "productUnitId": "0197b2...", "priceMode": "NOMINAL", "nominal": 5000, "unitPrice": 60000 },
    { "productId": "0197b7...", "productUnitId": "0197b8...", "priceMode": "QTY", "qty": "3", "unitPrice": 3000 }
  ]
}
```

- `QTY`: kirim `qty`. `subtotal = round(qty × unitPrice)`.
- `NOMINAL` ("beli cabai lima ribu"): kirim `nominal`. `qty = round(nominal ÷ unitPrice, 3)`, `subtotal = nominal`. `unitPrice` harus lebih dari 0.
- `unitPrice` adalah harga yang dipakai di HP. Jika berbeda dari harga server, transaksi tetap diterima dan `listPrice` mencatat harga server.
- `paidAmount`: uang yang diterima untuk nota ini. Tidak dikirim atau `null` berarti lunas. Sisanya, `total − paidAmount`, menjadi kasbon.
- `paidAmount` melebihi total ditolak dengan `VALIDATION_ERROR`. Uang kembalian dihitung di HP dan tidak dikirim.
- `customerId` wajib jika ada bagian yang dikasbon, dan opsional jika lunas.
- `allowOverLimit: true` dikirim setelah pengguna memilih "Tetap kasbon", dan selalu dikirim dari antrean offline.
- `allowNegative: true` dikirim setelah pengguna memilih "Tetap catat", dan selalu dikirim untuk transaksi dari antrean offline.

`201`, dilihat OWNER:

```json
{
  "data": {
    "id": "0197c1...",
    "clientRef": "5d0c7d0e-6a0b-4b4e-9a0e-2f6f5f0a1b11",
    "type": "SALE",
    "status": "POSTED",
    "occurredAt": "2026-12-28T01:15:00.000Z",
    "createdAt": "2026-12-28T01:15:01.120Z",
    "createdBy": { "id": "0197a1...", "name": "Sri" },
    "supplier": null,
    "note": null,
    "customer": { "id": "0197d1...", "name": "Bu Ani" },
    "totalAmount": 14000,
    "paidAmount": 4000,
    "debtAmount": 10000,
    "totalCost": 9735,
    "canVoid": true,
    "void": null,
    "items": [
      {
        "id": "0197c2...", "productId": "0197b1...", "productUnitId": "0197b2...",
        "productName": "Cabai Rawit", "unitName": "kg", "priceMode": "NOMINAL",
        "qty": "0.083", "qtyBase": "0.083", "listPrice": 60000, "unitPrice": 60000,
        "subtotal": 5000, "costTotal": 3735, "wasteReason": null
      },
      {
        "id": "0197c3...", "productId": "0197b7...", "productUnitId": "0197b8...",
        "productName": "Kangkung", "unitName": "ikat", "priceMode": "QTY",
        "qty": "3.000", "qtyBase": "3.000", "listPrice": 3000, "unitPrice": 3000,
        "subtotal": 9000, "costTotal": 6000, "wasteReason": null
      }
    ]
  },
  "meta": {
    "replayed": false,
    "stock": [
      { "productId": "0197b1...", "stockQty": "3.167", "stockStatus": "OK" },
      { "productId": "0197b7...", "stockQty": "12.000", "stockStatus": "OK" }
    ],
    "customer": { "id": "0197d1...", "debtBalance": 135000, "debtSince": "2026-12-20T02:10:00.000Z" }
  }
}
```

`totalCost` dan `costTotal` 🔒. `meta.stock` ada di semua respons `POST /transactions/*`, supaya HP langsung memperbarui stok. `meta.customer` bernilai `null` jika transaksi tanpa pelanggan.

Error: `INSUFFICIENT_STOCK`:

```json
{ "error": { "code": "INSUFFICIENT_STOCK", "message": "Stok tidak cukup",
  "details": { "items": [ { "productId": "0197b1...", "productName": "Cabai Rawit", "available": "0.050", "requested": "0.083", "baseUnit": "kg" } ] },
  "requestId": "0197..." } }
```

`DEBT_LIMIT_EXCEEDED` membawa `details: { "customerId", "debtBalance", "debtLimit", "requested" }`.

Lainnya: `CREDIT_NOT_ALLOWED`, `CUSTOMER_ARCHIVED`, `PRODUCT_ARCHIVED`, `UNIT_MISMATCH`, `PRICE_CHANGE_NOT_ALLOWED`, `OCCURRED_AT_TOO_OLD`, `IDEMPOTENCY_CONFLICT`, `NOT_FOUND`.

### POST /transactions/purchases

```json
{
  "clientRef": "…", "occurredAt": "…",
  "supplierId": null, "note": "Pasar Induk",
  "items": [
    { "productId": "0197b1...", "productUnitId": "0197b2...", "qty": "5", "subtotal": 240000, "expiresOn": null }
  ]
}
```

- `subtotal` adalah total harga beli baris itu, bukan harga satuan. Boleh 0 untuk barang gratis.
- `expiresOn` kosong pada barang `FRESH` → dihitung dari tanggal masuk + `freshDays`. Pada `PACKAGED` → tidak dilacak.
- Respons `201` sama seperti penjualan. `totalAmount` tetap terlihat oleh STAFF yang membuatnya.

### POST /transactions/wastes

```json
{
  "clientRef": "…", "occurredAt": "…", "allowNegative": false, "note": null,
  "items": [
    { "productId": "0197b7...", "productUnitId": "0197b8...", "qty": "2", "reason": "ROTTEN" }
  ]
}
```

`reason`: `ROTTEN` busuk/layu, `DAMAGED` rusak, `EXPIRED` kedaluwarsa, `SHRINKAGE` susut timbangan, `OWN_USE` dipakai sendiri, `OTHER` lainnya (wajib mengisi `note`).

### GET /transactions

Query: `type?`, `status?`, `from?`, `to?` (tanggal), `productId?`, `customerId?`, `hasDebt?`, `createdById?` (OWNER), `cursor?`, `limit?`. Urut `occurredAt`, `id` turun.

Tiap baris: `id, type, status, occurredAt, createdBy, supplier, customer, totalAmount, paidAmount, debtAmount, totalCost 🔒, itemCount, summary`. Contoh `summary`: `"Cabai Rawit, Kangkung +2 lainnya"`.

`GET /transactions/{id}` mengembalikan objek lengkap seperti respons penjualan.

### POST /transactions/{id}/void

Body `{ "reason": "Salah input" }` (3–255 karakter). Respons `200` transaksi dengan `status: "VOIDED"`, `void: { "at", "by", "reason" }`, ditambah `meta.stock` dan `meta.customer`. Bagian yang dikasbon otomatis dikurangkan dari saldo pelanggan.

Membatalkan yang sudah batal → `200` tanpa perubahan. Error: `NOT_VOIDABLE` dengan `details.reason`:

| `reason` | Arti |
|---|---|
| `TYPE` | `OPENING` dan `ADJUSTMENT` tidak bisa dibatalkan |
| `TOO_OLD` | Lewat batas waktu |
| `STOCK_MOVED` | Barang dari pembelian ini sudah bergerak lagi |

## 7. Pelanggan dan kasbon

### Objek Customer

```json
{
  "id": "0197d1...",
  "name": "Bu Ani",
  "phone": "+6281298765432",
  "note": "Rumah cat hijau",
  "debtLimit": 200000,
  "debtBalance": 85000,
  "debtSince": "2026-12-20T02:10:00.000Z",
  "lastPaymentAt": "2026-12-28T03:00:00.000Z",
  "archived": false,
  "updatedAt": "2026-12-28T03:00:00.800Z"
}
```

`debtBalance` negatif berarti pelanggan kelebihan bayar atau menitip uang.

### GET /customers

Untuk sinkronisasi ke HP. Parameter, `meta`, dan caranya sama dengan `GET /products`.

### POST /customers

Body `{ "id", "name", "phone"?, "note"?, "debtLimit"? }`. `id` adalah UUID buatan HP. `debtLimit` dari STAFF ditolak dengan `FORBIDDEN`.

- Id baru → `201` Customer.
- Id sudah ada di warung ini → `200` dengan data yang ada, tanpa perubahan.
- Nama boleh sama dengan pelanggan lain. HP yang memperingatkan.

### PATCH /customers/{id}

Sebagian dari `name`, `phone`, `note`, `debtLimit` (`null` = tanpa batas), `archived`. Mengarsipkan pelanggan yang saldonya bukan 0 ditolak dengan `CUSTOMER_HAS_BALANCE`.

### GET /customers/{id}/entries

Isi buku kasbon, terbaru dulu, dengan paginasi.

```json
{ "data": [
  { "kind": "PAYMENT", "sourceId": "0197e1...", "isReversal": false, "amount": -50000, "balanceAfter": 85000,
    "occurredAt": "2026-12-28T03:00:00.000Z", "note": null, "createdByName": "Dewi", "canVoid": true },
  { "kind": "SALE", "sourceId": "0197c1...", "isReversal": false, "amount": 10000, "balanceAfter": 135000,
    "occurredAt": "2026-12-28T01:15:00.000Z", "note": null, "createdByName": "Sri", "canVoid": true }
], "meta": { "nextCursor": null } }
```

`kind`: `SALE`, `PAYMENT`, `OPENING`, `WRITE_OFF`. Untuk `SALE`, `sourceId` adalah id transaksi; selain itu id catatan kasbon.

### POST /customers/{id}/payments

```json
{ "clientRef": "…", "occurredAt": "…", "amount": 50000, "allowOverpay": false, "note": null }
```

`amount` 1–100.000.000. Melebihi saldo → `AMOUNT_EXCEEDS_DEBT` dengan `details.debtBalance`, kecuali `allowOverpay: true` (setelah pengguna setuju, dan selalu dari antrean offline).

`201`:

```json
{
  "data": {
    "id": "0197e1...", "clientRef": "…", "type": "PAYMENT", "status": "POSTED",
    "customer": { "id": "0197d1...", "name": "Bu Ani" },
    "amount": 50000, "occurredAt": "…", "note": null,
    "createdBy": { "id": "0197a9...", "name": "Dewi" },
    "canVoid": true, "void": null
  },
  "meta": {
    "replayed": false,
    "customer": { "id": "0197d1...", "debtBalance": 85000, "debtSince": "2026-12-20T02:10:00.000Z" }
  }
}
```

### POST /customers/{id}/adjustments

Body `{ "clientRef", "occurredAt", "type", "amount", "note"? }`. Respons sama seperti pembayaran.

- `OPENING`: memindahkan utang lama dari buku tulis. Menambah saldo, tidak dihitung sebagai omzet.
- `WRITE_OFF`: menghapus utang yang tidak tertagih. `note` wajib. Melebihi saldo selalu ditolak dengan `AMOUNT_EXCEEDS_DEBT`.

### GET /debt-records

Query: `type?`, `customerId?`, `from?`, `to?`, `cursor?`, `limit?`. Berisi pembayaran, utang lama, dan hapus utang. Penjualan kasbon ada di `/transactions?hasDebt=true`.

### POST /debt-records/{id}/void

Body dan aturan sama dengan pembatalan transaksi. Error `NOT_VOIDABLE` hanya dengan alasan `TOO_OLD`.

## 8. Stok opname

- `GET /opnames` → riwayat, paginasi: `{ id, status, createdAt, completedAt, createdBy, itemCount, diffCount, diffValue }`.
- `POST /opnames` body `{ "note"? }` → `201`. Jika masih ada draft: `409 OPNAME_ACTIVE` dengan `details.opnameId`.
- `GET /opnames/{id}` → draft atau hasil, lengkap dengan `items`.
- `PUT /opnames/{id}/items/{productId}` body `{ "countedQty": "2.75", "countedAt": "…" }` → `200`:

```json
{ "data": { "productId": "0197b1...", "productName": "Cabai Rawit", "baseUnit": "kg",
  "systemQty": "3.167", "countedQty": "2.750", "diff": "-0.417", "countedAt": "2026-12-28T13:02:00.000Z" } }
```

- `DELETE /opnames/{id}/items/{productId}` → `204`.
- `POST /opnames/{id}/complete` → `200` opname `COMPLETED` dengan `transactionId` (atau `null` jika tidak ada selisih), ditambah `meta.stock`. Error: `OPNAME_EMPTY`, `OPNAME_NOT_DRAFT`.
- `POST /opnames/{id}/cancel` → `200`.

## 9. Dashboard dan laporan

### GET /dashboard

```json
{
  "data": {
    "date": "2026-12-28",
    "sales": { "amount": 412000, "count": 37, "yesterdayAmount": 389000, "creditAmount": 62000 },
    "cashIn": 425000,
    "debt": { "total": 1240000, "customerCount": 14 },
    "grossProfit": 98500,
    "wasteCost": 12000,
    "stockValue": 6350000,
    "counts": { "out": 2, "low": 5, "expiring": 3, "expired": 1 }
  },
  "meta": { "serverTime": "2026-12-28T09:00:00.000Z" }
}
```

`grossProfit`, `wasteCost`, `stockValue`, `debt` 🔒. `cashIn` = penjualan yang dibayar langsung (350.000) + pembayaran kasbon (75.000). Untuk STAFF, `sales` dan `cashIn` hanya menghitung catatannya sendiri.

### GET /expiring

Batch bersisa yang kedaluwarsa dalam batas peringatan, urut paling dekat. `{ productId, productName, batchId, qtyRemaining, baseUnit, receivedAt, expiresOn, daysLeft }`. `daysLeft` negatif berarti sudah lewat.

### GET /restock-suggestions

```json
{ "data": [{
  "productId": "0197b1...", "productName": "Cabai Rawit", "kind": "FRESH",
  "baseUnit": "kg", "stockQty": "0.400", "minStock": "1.000",
  "avgDailySales": "1.850", "suggestedQty": "4.000", "reason": "LOW"
}] }
```

`reason`: `OUT`, `LOW`, `SOON` (diperkirakan habis dalam sehari).

### GET /reports/summary?from&to

Rentang maks 92 hari, tanggal inklusif.

```json
{
  "data": {
    "from": "2026-12-22", "to": "2026-12-28",
    "salesAmount": 2740000, "salesCount": 251,
    "cogs": 2070000, "grossProfit": 670000,
    "wasteCost": 86000, "adjustmentCost": 15000,
    "writeOffAmount": 20000,
    "netAfterLoss": 549000,
    "creditSales": 310000, "cashSales": 2430000,
    "debtCollected": 265000, "cashIn": 2695000,
    "purchaseAmount": 1950000,
    "wasteByReason": [{ "reason": "ROTTEN", "cost": 71000 }, { "reason": "SHRINKAGE", "cost": 15000 }],
    "daily": [{ "date": "2026-12-28", "salesAmount": 412000, "grossProfit": 98500, "wasteCost": 12000 }]
  }
}
```

`daily` berisi setiap tanggal dalam rentang, termasuk hari dengan nilai 0. (Contoh di atas dipotong.)

### GET /reports/products?from&to&sort

`sort`: `amount` (default), `profit`, `qty`, `waste`. Paginasi. Tiap baris: `{ productId, productName, baseUnit, qtySold, salesAmount, grossProfit, wasteQty, wasteCost }`.

## 10. Daftar kode error

| HTTP | Kode | Yang dilakukan aplikasi |
|---|---|---|
| 400 | `VALIDATION_ERROR` | Tampilkan pesan di field terkait |
| 400 | `WEAK_PIN` | Minta PIN lain |
| 401 | `INVALID_CREDENTIALS` | "Nomor HP atau PIN salah" |
| 401 | `TOKEN_EXPIRED` | Refresh otomatis, ulangi sekali |
| 401 | `SESSION_EXPIRED` | Arahkan ke layar masuk, antrean tetap disimpan |
| 403 | `ACCOUNT_INACTIVE` | Jelaskan akun dinonaktifkan pemilik |
| 403 | `PIN_CHANGE_REQUIRED` | Buka layar ganti PIN |
| 403 | `FORBIDDEN` | "Hanya pemilik yang bisa melakukan ini" |
| 403 | `CREDIT_NOT_ALLOWED` | "Pemilik tidak mengizinkan penjaga memberi kasbon" |
| 403 | `PRICE_CHANGE_NOT_ALLOWED` | Kembalikan ke harga daftar |
| 404 | `NOT_FOUND` | Segarkan data |
| 409 | `PHONE_TAKEN` | Tawarkan masuk |
| 409 | `DUPLICATE_NAME` | Pesan di field nama |
| 409 | `DUPLICATE_PRODUCT` | Tawarkan buka / aktifkan lagi |
| 409 | `DUPLICATE_BARCODE` | Tampilkan barang pemilik barcode |
| 409 | `INSUFFICIENT_STOCK` | Lembar "Stok tercatat kurang", opsi "Tetap catat" |
| 409 | `DEBT_LIMIT_EXCEEDED` | Lembar "Melewati batas kasbon", opsi "Tetap kasbon" |
| 409 | `AMOUNT_EXCEEDS_DEBT` | Tawarkan "Lunasi pas" atau "Simpan sebagai titipan" |
| 409 | `CUSTOMER_HAS_BALANCE` | Jelaskan saldo harus 0 dulu |
| 409 | `IDEMPOTENCY_CONFLICT` | Tandai "Perlu dicek" di antrean |
| 409 | `NOT_VOIDABLE` | Jelaskan alasannya |
| 409 | `PRODUCT_HAS_STOCK`, `PRODUCT_IN_OPNAME` | Jelaskan langkah yang perlu dilakukan |
| 409 | `UNIT_IN_USE`, `BASE_UNIT_LOCKED` | Sarankan membuat satuan baru |
| 409 | `OPNAME_ACTIVE` | Buka draft yang ada |
| 409 | `OPNAME_NOT_DRAFT` | Segarkan |
| 409 | `LAST_OWNER` | Jelaskan harus ada satu pemilik aktif |
| 413 | `FILE_TOO_LARGE` | Kompres atau pilih foto lain |
| 415 | `UNSUPPORTED_FILE` | Minta JPEG/PNG/WebP |
| 422 | `PRODUCT_ARCHIVED` | Tawarkan aktifkan lagi (OWNER) |
| 422 | `CUSTOMER_ARCHIVED` | Tawarkan aktifkan lagi (OWNER) |
| 422 | `UNIT_MISMATCH` | Segarkan data barang |
| 422 | `OCCURRED_AT_TOO_OLD` | Tandai "Perlu dicek" |
| 422 | `OPNAME_EMPTY` | Minta hitung minimal satu barang |
| 423 | `ACCOUNT_LOCKED` | Hitung mundur dari `retryAfterSeconds` |
| 426 | `APP_OUTDATED` | Layar wajib perbarui aplikasi |
| 429 | `RATE_LIMITED` | Tunggu sesuai header `Retry-After` |
| 500 | `INTERNAL_ERROR` | "Ada gangguan", tombol coba lagi |
| 503 | `SERVICE_UNAVAILABLE` | Perlakukan seperti offline |

## 11. Riwayat perubahan

| Versi | Tanggal | Perubahan |
|---|---|---|
| 1.2 | 2026-12-29 | Diperjelas: akibat `X-App-Version` salah, `ACCOUNT_LOCKED` di `/me/pin`, batas jumlah barang dan satuan, akses publik `/files` |
| 1.1 | 2026-12-29 | Kasbon: `/customers`, `/debt-records`, pembayaran sebagian di penjualan, angka kas di laporan |
| 1.0 | 2026-12-28 | Versi pertama untuk MVP |

Perubahan yang merusak kompatibilitas (menghapus field, mengganti tipe) memerlukan `/api/v2`. Menambah field baru tidak, jadi mobile harus mengabaikan field yang tidak dikenalnya.
