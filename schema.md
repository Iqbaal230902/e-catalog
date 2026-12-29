# schema.md — Model Data StokWarung

Sumber kebenaran untuk tabel, relasi, dan aturan integritas data. Perbarui file ini **sebelum** membuat migrasi.

- Database: MySQL 8.4, InnoDB, `utf8mb4`
- ORM: Prisma 7.10.x
- Versi dokumen: 1.1 (MVP)

## 1. Konsep inti

**Satuan dasar dan satuan jual.** Stok selalu disimpan dalam satu satuan dasar per barang. Satuan lain adalah kelipatannya.

| Barang | Satuan dasar | Satuan lain (`factor`) |
|---|---|---|
| Cabai rawit | kg | ons (0,1), ¼ kg (0,25) |
| Kangkung | ikat | – |
| Mi instan | pcs | dus (40) |
| Telur | butir | kg (16, perkiraan), papan (30) |

**Batch.** Setiap barang masuk membuat satu batch dengan tanggal masuk dan tanggal kedaluwarsa. Stok keluar mengambil batch yang paling cepat kedaluwarsa dulu (FEFO). Pengguna tidak perlu tahu istilah ini; mereka hanya melihat "sayur masuk 2 hari lalu, jual dulu".

**Harga modal rata-rata.** `Product.avgCost` adalah rata-rata bergerak per satuan dasar, dihitung ulang setiap barang masuk.

**Buku besar stok.** `StockMovement` mencatat setiap perubahan. `Product.stockQty` hanyalah salinan cepat dari jumlahnya.

**Buku kasbon.** Setiap pelanggan punya satu saldo berjalan, seperti halaman di buku utang. `DebtEntry` mencatat setiap perubahan, dan `Customer.debtBalance` adalah salinan cepat jumlahnya. Pembayaran mengurangi saldo, tidak dipasangkan ke nota tertentu. Saldo negatif berarti pelanggan kelebihan bayar atau menitip uang.

## 2. Relasi

```mermaid
erDiagram
  Warung ||--o{ User : memiliki
  Warung ||--o{ Category : memiliki
  Warung ||--o{ Supplier : memiliki
  Warung ||--o{ Product : memiliki
  Warung ||--o{ StockTransaction : mencatat
  Warung ||--o{ StockOpname : melakukan
  Warung ||--o{ Customer : memiliki
  Customer |o--o{ StockTransaction : "membeli / kasbon"
  Customer ||--o{ DebtRecord : "bayar, utang lama, hapus utang"
  Customer ||--o{ DebtEntry : "buku kasbon"
  StockTransaction |o--o{ DebtEntry : menghasilkan
  DebtRecord |o--o{ DebtEntry : menghasilkan
  User ||--o{ RefreshToken : punya
  User ||--o{ StockTransaction : membuat
  Category ||--o{ Product : mengelompokkan
  Product ||--|{ ProductUnit : "dijual dalam"
  ProductUnit ||--o{ PriceHistory : riwayat
  Product ||--o{ StockBatch : "stok per kedatangan"
  Product ||--o{ StockMovement : "buku besar"
  Supplier ||--o{ StockTransaction : memasok
  StockTransaction ||--|{ StockTransactionItem : berisi
  StockTransactionItem ||--|{ StockMovement : menghasilkan
  StockBatch ||--o{ StockMovement : dipakai
  StockOpname ||--o{ StockOpnameItem : berisi
  StockOpname |o--o| StockTransaction : "hasil penyesuaian"
```

## 3. Skema Prisma

Salin ke `backend/prisma/schema.prisma`.

```prisma
generator client {
  provider = "prisma-client"
  output   = "../generated/prisma"
}

datasource db {
  provider = "mysql"
}

enum Role {
  OWNER
  STAFF
}

enum ProductKind {
  FRESH
  PACKAGED
}

enum TransactionType {
  OPENING
  PURCHASE
  SALE
  WASTE
  ADJUSTMENT
}

enum TransactionStatus {
  POSTED
  VOIDED
}

enum PriceMode {
  QTY
  NOMINAL
}

enum WasteReason {
  ROTTEN
  DAMAGED
  EXPIRED
  SHRINKAGE
  OWN_USE
  OTHER
}

enum DebtRecordType {
  OPENING
  PAYMENT
  WRITE_OFF
}

enum OpnameStatus {
  DRAFT
  COMPLETED
  CANCELLED
}

model Warung {
  id                  String   @id @default(uuid(7)) @db.Char(36)
  name                String   @db.VarChar(100)
  address             String?  @db.VarChar(255)
  timezone            String   @default("Asia/Jakarta") @db.VarChar(40)
  staffCanPurchase    Boolean  @default(false)
  staffCanChangePrice Boolean  @default(true)
  staffCanGiveCredit  Boolean  @default(true)
  expiryAlertDays     Int      @default(7)
  createdAt           DateTime @default(now()) @db.DateTime(3)
  updatedAt           DateTime @updatedAt @db.DateTime(3)

  users        User[]
  categories   Category[]
  suppliers    Supplier[]
  products     Product[]
  productUnits ProductUnit[]
  transactions StockTransaction[]
  opnames      StockOpname[]
  customers    Customer[]
  debtRecords  DebtRecord[]
}

model User {
  id             String    @id @default(uuid(7)) @db.Char(36)
  warungId       String    @db.Char(36)
  name           String    @db.VarChar(80)
  phone          String    @unique @db.VarChar(16)
  pinHash        String    @db.VarChar(255)
  role           Role
  isActive       Boolean   @default(true)
  mustChangePin  Boolean   @default(false)
  failedAttempts Int       @default(0)
  lockedUntil    DateTime? @db.DateTime(3)
  createdAt      DateTime  @default(now()) @db.DateTime(3)
  updatedAt      DateTime  @updatedAt @db.DateTime(3)

  warung             Warung             @relation(fields: [warungId], references: [id], onDelete: Restrict)
  refreshTokens      RefreshToken[]
  transactions       StockTransaction[] @relation("CreatedBy")
  voidedTransactions StockTransaction[] @relation("VoidedBy")
  opnames            StockOpname[]
  priceChanges       PriceHistory[]
  debtRecords        DebtRecord[]       @relation("DebtCreatedBy")
  voidedDebtRecords  DebtRecord[]       @relation("DebtVoidedBy")

  @@index([warungId, isActive])
}

model RefreshToken {
  id        String    @id @default(uuid(7)) @db.Char(36)
  userId    String    @db.Char(36)
  familyId  String    @db.Char(36)
  tokenHash String    @unique @db.Char(64)
  expiresAt DateTime  @db.DateTime(3)
  rotatedAt DateTime? @db.DateTime(3)
  revokedAt DateTime? @db.DateTime(3)
  createdAt DateTime  @default(now()) @db.DateTime(3)

  user User @relation(fields: [userId], references: [id], onDelete: Cascade)

  @@index([userId])
  @@index([familyId])
  @@index([expiresAt])
}

model Category {
  id        String   @id @default(uuid(7)) @db.Char(36)
  warungId  String   @db.Char(36)
  name      String   @db.VarChar(50)
  sortOrder Int      @default(0)
  createdAt DateTime @default(now()) @db.DateTime(3)
  updatedAt DateTime @updatedAt @db.DateTime(3)

  warung   Warung    @relation(fields: [warungId], references: [id], onDelete: Restrict)
  products Product[]

  @@unique([warungId, name])
}

model Supplier {
  id         String    @id @default(uuid(7)) @db.Char(36)
  warungId   String    @db.Char(36)
  name       String    @db.VarChar(100)
  phone      String?   @db.VarChar(16)
  note       String?   @db.VarChar(255)
  archivedAt DateTime? @db.DateTime(3)
  createdAt  DateTime  @default(now()) @db.DateTime(3)
  updatedAt  DateTime  @updatedAt @db.DateTime(3)

  warung       Warung             @relation(fields: [warungId], references: [id], onDelete: Restrict)
  transactions StockTransaction[]

  @@unique([warungId, name])
}

model Product {
  id         String      @id @default(uuid(7)) @db.Char(36)
  warungId   String      @db.Char(36)
  categoryId String?     @db.Char(36)
  name       String      @db.VarChar(100)
  kind       ProductKind
  freshDays  Int?
  minStock   Decimal     @default(0) @db.Decimal(12, 3)
  stockQty   Decimal     @default(0) @db.Decimal(12, 3)
  avgCost    Decimal     @default(0) @db.Decimal(14, 4)
  imagePath  String?     @db.VarChar(255)
  archivedAt DateTime?   @db.DateTime(3)
  createdAt  DateTime    @default(now()) @db.DateTime(3)
  updatedAt  DateTime    @updatedAt @db.DateTime(3)

  warung      Warung                 @relation(fields: [warungId], references: [id], onDelete: Restrict)
  category    Category?              @relation(fields: [categoryId], references: [id], onDelete: SetNull)
  units       ProductUnit[]
  batches     StockBatch[]
  movements   StockMovement[]
  items       StockTransactionItem[]
  opnameItems StockOpnameItem[]

  @@unique([warungId, name])
  @@index([warungId, archivedAt, categoryId])
  @@index([warungId, updatedAt, id])
}

model ProductUnit {
  id         String    @id @default(uuid(7)) @db.Char(36)
  warungId   String    @db.Char(36)
  productId  String    @db.Char(36)
  name       String    @db.VarChar(20)
  factor     Decimal   @db.Decimal(12, 4)
  isBase     Boolean   @default(false)
  sellPrice  Int
  barcode    String?   @db.VarChar(32)
  archivedAt DateTime? @db.DateTime(3)
  createdAt  DateTime  @default(now()) @db.DateTime(3)
  updatedAt  DateTime  @updatedAt @db.DateTime(3)

  warung       Warung                 @relation(fields: [warungId], references: [id], onDelete: Restrict)
  product      Product                @relation(fields: [productId], references: [id], onDelete: Restrict)
  priceHistory PriceHistory[]
  items        StockTransactionItem[]

  @@unique([productId, name])
  @@unique([warungId, barcode])
}

model PriceHistory {
  id            String   @id @default(uuid(7)) @db.Char(36)
  productUnitId String   @db.Char(36)
  oldPrice      Int?
  newPrice      Int
  changedById   String   @db.Char(36)
  createdAt     DateTime @default(now()) @db.DateTime(3)

  productUnit ProductUnit @relation(fields: [productUnitId], references: [id], onDelete: Restrict)
  changedBy   User        @relation(fields: [changedById], references: [id], onDelete: Restrict)

  @@index([productUnitId, createdAt])
}

model StockBatch {
  id           String    @id @default(uuid(7)) @db.Char(36)
  productId    String    @db.Char(36)
  qtyInitial   Decimal   @db.Decimal(12, 3)
  qtyRemaining Decimal   @db.Decimal(12, 3)
  receivedAt   DateTime  @db.DateTime(3)
  expiresOn    DateTime? @db.Date
  createdAt    DateTime  @default(now()) @db.DateTime(3)

  product   Product         @relation(fields: [productId], references: [id], onDelete: Restrict)
  movements StockMovement[]

  @@index([productId, expiresOn, receivedAt])
}

model StockTransaction {
  id          String            @id @default(uuid(7)) @db.Char(36)
  warungId    String            @db.Char(36)
  type        TransactionType
  status      TransactionStatus @default(POSTED)
  clientRef   String            @db.Char(36)
  payloadHash String            @db.Char(64)
  occurredAt  DateTime          @db.DateTime(3)
  supplierId  String?           @db.Char(36)
  customerId  String?           @db.Char(36)
  opnameId    String?           @unique @db.Char(36)
  note        String?           @db.VarChar(255)
  totalAmount Int               @default(0)
  totalCost   Int               @default(0)
  paidAmount  Int               @default(0)
  debtAmount  Int               @default(0)
  createdById String            @db.Char(36)
  createdAt   DateTime          @default(now()) @db.DateTime(3)
  voidedById  String?           @db.Char(36)
  voidedAt    DateTime?         @db.DateTime(3)
  voidReason  String?           @db.VarChar(255)

  warung    Warung                 @relation(fields: [warungId], references: [id], onDelete: Restrict)
  supplier  Supplier?              @relation(fields: [supplierId], references: [id], onDelete: Restrict)
  customer  Customer?              @relation(fields: [customerId], references: [id], onDelete: Restrict)
  opname    StockOpname?           @relation(fields: [opnameId], references: [id], onDelete: Restrict)
  createdBy User                   @relation("CreatedBy", fields: [createdById], references: [id], onDelete: Restrict)
  voidedBy  User?                  @relation("VoidedBy", fields: [voidedById], references: [id], onDelete: Restrict)
  items     StockTransactionItem[]
  debtEntries DebtEntry[]

  @@unique([warungId, clientRef])
  @@index([warungId, status, type, occurredAt])
  @@index([warungId, occurredAt, id])
  @@index([customerId, occurredAt])
}

model StockTransactionItem {
  id            String       @id @default(uuid(7)) @db.Char(36)
  transactionId String       @db.Char(36)
  productId     String       @db.Char(36)
  productUnitId String       @db.Char(36)
  productName   String       @db.VarChar(100)
  unitName      String       @db.VarChar(20)
  factor        Decimal      @db.Decimal(12, 4)
  priceMode     PriceMode    @default(QTY)
  qty           Decimal      @db.Decimal(12, 3)
  qtyBase       Decimal      @db.Decimal(12, 3)
  listPrice     Int          @default(0)
  unitPrice     Int          @default(0)
  subtotal      Int          @default(0)
  costPerBase   Decimal      @db.Decimal(14, 4)
  costTotal     Int          @default(0)
  avgCostBefore Decimal      @db.Decimal(14, 4)
  wasteReason   WasteReason?

  transaction StockTransaction @relation(fields: [transactionId], references: [id], onDelete: Restrict)
  product     Product          @relation(fields: [productId], references: [id], onDelete: Restrict)
  productUnit ProductUnit      @relation(fields: [productUnitId], references: [id], onDelete: Restrict)
  movements   StockMovement[]

  @@index([transactionId])
  @@index([productId])
}

model StockMovement {
  id           BigInt   @id @default(autoincrement())
  productId    String   @db.Char(36)
  itemId       String   @db.Char(36)
  batchId      String?  @db.Char(36)
  qtyChange    Decimal  @db.Decimal(12, 3)
  balanceAfter Decimal  @db.Decimal(12, 3)
  isReversal   Boolean  @default(false)
  createdAt    DateTime @default(now()) @db.DateTime(3)

  product Product              @relation(fields: [productId], references: [id], onDelete: Restrict)
  item    StockTransactionItem @relation(fields: [itemId], references: [id], onDelete: Restrict)
  batch   StockBatch?          @relation(fields: [batchId], references: [id], onDelete: Restrict)

  @@index([productId, id])
  @@index([itemId])
  @@index([batchId])
}

model StockOpname {
  id          String       @id @default(uuid(7)) @db.Char(36)
  warungId    String       @db.Char(36)
  activeKey   String?      @unique @db.Char(36)
  status      OpnameStatus @default(DRAFT)
  note        String?      @db.VarChar(255)
  createdById String       @db.Char(36)
  createdAt   DateTime     @default(now()) @db.DateTime(3)
  completedAt DateTime?    @db.DateTime(3)

  warung      Warung            @relation(fields: [warungId], references: [id], onDelete: Restrict)
  createdBy   User              @relation(fields: [createdById], references: [id], onDelete: Restrict)
  items       StockOpnameItem[]
  transaction StockTransaction?

  @@index([warungId, createdAt])
}

model StockOpnameItem {
  id         String   @id @default(uuid(7)) @db.Char(36)
  opnameId   String   @db.Char(36)
  productId  String   @db.Char(36)
  systemQty  Decimal  @db.Decimal(12, 3)
  countedQty Decimal  @db.Decimal(12, 3)
  countedAt  DateTime @db.DateTime(3)

  opname  StockOpname @relation(fields: [opnameId], references: [id], onDelete: Restrict)
  product Product     @relation(fields: [productId], references: [id], onDelete: Restrict)

  @@unique([opnameId, productId])
}

model Customer {
  id            String    @id @db.Char(36)
  warungId      String    @db.Char(36)
  name          String    @db.VarChar(80)
  phone         String?   @db.VarChar(16)
  note          String?   @db.VarChar(255)
  debtLimit     Int?
  debtBalance   Int       @default(0)
  debtSince     DateTime? @db.DateTime(3)
  lastPaymentAt DateTime? @db.DateTime(3)
  archivedAt    DateTime? @db.DateTime(3)
  createdAt     DateTime  @default(now()) @db.DateTime(3)
  updatedAt     DateTime  @updatedAt @db.DateTime(3)

  warung       Warung             @relation(fields: [warungId], references: [id], onDelete: Restrict)
  transactions StockTransaction[]
  debtRecords  DebtRecord[]
  debtEntries  DebtEntry[]

  @@index([warungId, name])
  @@index([warungId, updatedAt, id])
}

model DebtRecord {
  id          String            @id @default(uuid(7)) @db.Char(36)
  warungId    String            @db.Char(36)
  customerId  String            @db.Char(36)
  type        DebtRecordType
  status      TransactionStatus @default(POSTED)
  clientRef   String            @db.Char(36)
  payloadHash String            @db.Char(64)
  amount      Int
  occurredAt  DateTime          @db.DateTime(3)
  note        String?           @db.VarChar(255)
  createdById String            @db.Char(36)
  createdAt   DateTime          @default(now()) @db.DateTime(3)
  voidedById  String?           @db.Char(36)
  voidedAt    DateTime?         @db.DateTime(3)
  voidReason  String?           @db.VarChar(255)

  warung    Warung      @relation(fields: [warungId], references: [id], onDelete: Restrict)
  customer  Customer    @relation(fields: [customerId], references: [id], onDelete: Restrict)
  createdBy User        @relation("DebtCreatedBy", fields: [createdById], references: [id], onDelete: Restrict)
  voidedBy  User?       @relation("DebtVoidedBy", fields: [voidedById], references: [id], onDelete: Restrict)
  entries   DebtEntry[]

  @@unique([warungId, clientRef])
  @@index([warungId, status, type, occurredAt])
  @@index([customerId, occurredAt])
}

model DebtEntry {
  id            BigInt   @id @default(autoincrement())
  customerId    String   @db.Char(36)
  transactionId String?  @db.Char(36)
  debtRecordId  String?  @db.Char(36)
  amount        Int
  balanceAfter  Int
  isReversal    Boolean  @default(false)
  occurredAt    DateTime @db.DateTime(3)
  createdAt     DateTime @default(now()) @db.DateTime(3)

  customer    Customer          @relation(fields: [customerId], references: [id], onDelete: Restrict)
  transaction StockTransaction? @relation(fields: [transactionId], references: [id], onDelete: Restrict)
  debtRecord  DebtRecord?       @relation(fields: [debtRecordId], references: [id], onDelete: Restrict)

  @@index([customerId, id])
  @@index([transactionId])
  @@index([debtRecordId])
}
```

## 4. Catatan per tabel

| Tabel / kolom | Penjelasan |
|---|---|
| `User.warungId` | Satu akun milik satu warung. Multi-warung di luar MVP. |
| `User.phone` | Format E.164, misalnya `+6281234567890`. Unik di seluruh sistem. |
| `RefreshToken.tokenHash` | SHA-256 dari token. Token asli tidak disimpan. |
| `RefreshToken.familyId` | Sama untuk semua token hasil rotasi satu login. |
| `Product.freshDays` | Masa segar dalam hari, hanya untuk `FRESH`. Dipakai menghitung `expiresOn`. |
| `Product.minStock` | Batas "menipis", dalam satuan dasar. `0` berarti peringatan menipis dimatikan. |
| `ProductUnit.factor` | Jumlah satuan dasar dalam 1 satuan ini. |
| `ProductUnit.warungId` | Duplikat dari `Product.warungId`, diperlukan untuk barcode unik per warung. |
| `StockTransaction.totalAmount` | `SALE`: omzet. `PURCHASE`: total belanja. `OPENING`: nilai stok awal. `WASTE` dan `ADJUSTMENT`: 0. |
| `StockTransaction.totalCost` | Jumlah `costTotal` item. |
| `StockTransaction.payloadHash` | SHA-256 dari payload yang sudah dinormalkan, untuk mendeteksi `clientRef` yang dipakai ulang dengan isi berbeda. |
| `StockTransactionItem.productName`, `unitName`, `factor` | Salinan saat transaksi, supaya riwayat tidak berubah ketika barang diedit. |
| `StockTransactionItem.listPrice` | Harga jual di server saat transaksi diterima. Beda dengan `unitPrice` berarti harga ditawar atau HP memakai harga lama. |
| `StockTransactionItem.costPerBase` | Masuk: harga beli per satuan dasar. Keluar: `avgCost` saat itu. |
| `StockTransactionItem.costTotal` | Selalu positif kecuali `ADJUSTMENT`, yang mengikuti tanda `qtyBase` (negatif = barang hilang). |
| `StockMovement.batchId` | `NULL` untuk stok yang keluar melebihi catatan, dan untuk penutupnya. |
| `StockOpname.activeKey` | Berisi `warungId` selama `DRAFT`, lalu `NULL`. MySQL mengizinkan banyak `NULL` pada kolom unik, jadi hanya bisa ada satu draft per warung. |
| `StockTransaction.paidAmount`, `debtAmount` | Hanya untuk `SALE`: bagian yang dibayar saat itu dan bagian yang dikasbon. Jenis lain bernilai 0. |
| `Customer.id` | Dibuat di HP, supaya pelanggan baru bisa langsung kasbon tanpa sinyal. |
| `Customer.name` | Tidak unik, karena bisa ada dua "Bu Sri". Pembedanya nomor HP atau `note` ("rumah cat hijau"). |
| `Customer.debtLimit` | Batas kasbon sebagai peringatan. `NULL` berarti tanpa batas. |
| `Customer.debtSince` | Waktu saldo terakhir kali berubah dari ≤ 0 menjadi > 0. `NULL` jika saldo ≤ 0. |
| `DebtRecord.amount` | Selalu positif. Tandanya ditentukan `type` saat menulis `DebtEntry`. |
| `DebtEntry.amount` | Positif menambah utang, negatif mengurangi. |

## 5. Aturan integritas

### 5.1 Invarian stok

Harus selalu benar setelah setiap transaksi database:

- **I1.** `Product.stockQty = SUM(StockMovement.qtyChange)` untuk barang itu.
- **I2.** `StockBatch.qtyRemaining = SUM(StockMovement.qtyChange)` untuk batch itu, dan nilainya antara 0 dan `qtyInitial`.
- **I3.** Kalau `stockQty ≥ 0`: `SUM(qtyRemaining) = stockQty`. Kalau `stockQty < 0`: semua `qtyRemaining = 0`.
- **I4.** `StockTransaction.totalAmount = SUM(item.subtotal)` dan `totalCost = SUM(item.costTotal)`, kecuali `totalAmount` pada `WASTE` dan `ADJUSTMENT`.
- **I5.** Setiap item transaksi `VOIDED` punya jumlah movement 0.

- **I6.** Untuk `SALE`: `paidAmount + debtAmount = totalAmount`.
- **I7.** `Customer.debtBalance = SUM(DebtEntry.amount)` untuk pelanggan itu.
- **I8.** Jumlah `DebtEntry` untuk transaksi atau catatan kasbon `VOIDED` adalah 0.

Tes integrasi memeriksa I1–I8 setelah setiap skenario. Skrip `npm run check:stock` memeriksa hal yang sama di database berjalan.

### 5.2 Aturan yang dijaga database

- Nama barang, kategori, dan supplier unik per warung. Collation bawaan migrasi Prisma (`utf8mb4_unicode_ci`) membuatnya tidak membedakan huruf besar/kecil.
- Barcode unik per warung, lintas barang dan satuan.
- `clientRef` unik per warung, masing-masing di `StockTransaction` dan `DebtRecord`.
- Satu draft opname per warung.
- Data yang punya riwayat tidak bisa dihapus (`onDelete: Restrict`). Pakai `archivedAt`.

### 5.3 CHECK constraint

Prisma belum bisa menulisnya di schema. Tambahkan ke SQL migrasi pertama (`npx prisma migrate dev --create-only`, lalu sunting):

```sql
ALTER TABLE `ProductUnit`
  ADD CONSTRAINT `chk_unit_factor` CHECK (`factor` > 0),
  ADD CONSTRAINT `chk_unit_base` CHECK (`isBase` = FALSE OR `factor` = 1),
  ADD CONSTRAINT `chk_unit_price` CHECK (`sellPrice` >= 0);

ALTER TABLE `Product`
  ADD CONSTRAINT `chk_product_min` CHECK (`minStock` >= 0),
  ADD CONSTRAINT `chk_product_cost` CHECK (`avgCost` >= 0);

ALTER TABLE `StockBatch`
  ADD CONSTRAINT `chk_batch_qty` CHECK (`qtyRemaining` >= 0 AND `qtyRemaining` <= `qtyInitial`);

ALTER TABLE `StockOpnameItem`
  ADD CONSTRAINT `chk_opname_counted` CHECK (`countedQty` >= 0);

ALTER TABLE `StockTransaction`
  ADD CONSTRAINT `chk_tx_payment` CHECK (`paidAmount` >= 0 AND `debtAmount` >= 0);

ALTER TABLE `Customer`
  ADD CONSTRAINT `chk_customer_limit` CHECK (`debtLimit` IS NULL OR `debtLimit` >= 0);

ALTER TABLE `DebtRecord`
  ADD CONSTRAINT `chk_debt_amount` CHECK (`amount` > 0);
```

`Product.stockQty` sengaja tidak diberi CHECK, karena stok boleh minus (lihat `docs/prd-backend.md` bagian 4.4).

### 5.4 Aturan yang dijaga aplikasi

- Setiap barang punya tepat satu `ProductUnit` dengan `isBase = true`, dan satuan itu tidak bisa diarsipkan.
- `factor` dan satuan dasar tidak bisa diubah setelah dipakai di transaksi. Buat satuan baru.
- `freshDays` wajib untuk `FRESH` (1–60) dan harus `NULL` untuk `PACKAGED`.
- Semua id yang dirujuk (kategori, supplier, barang, satuan) harus milik warung yang sama.
- `supplierId` hanya untuk `PURCHASE`, `wasteReason` wajib dan hanya untuk `WASTE`, `opnameId` hanya untuk `ADJUSTMENT`.
- `customerId` hanya untuk `SALE`, dan wajib jika `debtAmount > 0`.
- Setiap `DebtEntry` merujuk tepat satu sumber: `transactionId` atau `debtRecordId`.
- Pelanggan hanya bisa diarsipkan jika saldonya 0.
- Setiap warung punya minimal satu `OWNER` aktif.
- Mengubah `ProductUnit` juga memperbarui `Product.updatedAt`, supaya sinkronisasi ke HP menangkapnya.

### 5.5 Presisi dan pembulatan

| Data | Tipe | Pembulatan |
|---|---|---|
| Uang | `INT` Rupiah, maks 2.000.000.000 per transaksi | ke Rupiah terdekat, setengah ke atas |
| Qty | `DECIMAL(12,3)` | 3 desimal, setengah ke atas |
| Modal per satuan dasar | `DECIMAL(14,4)` | 4 desimal, setengah ke atas |

Yang disimpan sebagai modal adalah `costTotal` per item. Laporan menjumlahkan `costTotal`, bukan mengalikan ulang.

## 6. Data awal

Saat warung baru dibuat, tambahkan kategori: Sayuran, Buah, Bumbu Dapur, Sembako, Minuman, Makanan Ringan, Mi & Instan, Kebutuhan Rumah, Lainnya.

`seed.ts` untuk pengembangan membuat satu warung contoh, satu OWNER, satu STAFF, sekitar 30 barang campuran segar dan kemasan, dan 5 pelanggan dengan saldo kasbon berbeda. Seed menolak jalan jika `NODE_ENV=production`.

## 7. Riwayat perubahan

| Versi | Tanggal | Perubahan |
|---|---|---|
| 1.1 | 2026-12-29 | Kasbon: tabel `Customer`, `DebtRecord`, `DebtEntry`; kolom pembayaran di `StockTransaction`; `Warung.staffCanGiveCredit` |
| 1.0 | 2026-12-28 | Versi pertama untuk MVP |
