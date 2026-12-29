/**
 * Data contoh untuk pengembangan: satu warung, OWNER, STAFF, 30 barang, 5 pelanggan.
 *
 * Seed menulis stok awal dan kasbon langsung ke tabel karena StockService dan DebtService
 * belum ada. Setelah keduanya dibuat, ganti createProduct dan createCustomer agar memakainya.
 */
import { createHash, randomUUID } from 'node:crypto';
import argon2 from 'argon2';
import { Prisma } from '../generated/prisma/client.js';
import { parseEnv } from '../src/env.js';
import { roundCost } from '../src/lib/money.js';
import { createPrisma } from '../src/lib/prisma.js';
import { roundQty } from '../src/lib/qty.js';
import { dateColumn, localDate } from '../src/lib/time.js';
import { DEFAULT_CATEGORIES } from '../src/modules/categories/default-categories.js';

type Tx = Prisma.TransactionClient;
type CategoryName = (typeof DEFAULT_CATEGORIES)[number];

interface UnitSeed {
  name: string;
  factor: string;
  sellPrice: number;
  barcode?: string;
}

interface ProductSeed {
  name: string;
  category: CategoryName;
  /** Diisi untuk barang segar, kosong untuk kemasan. */
  freshDays?: number;
  minStock: string;
  base: { name: string; sellPrice: number; barcode?: string };
  units?: UnitSeed[];
  /** Kosong berarti stok habis. `expiresInDays` dihitung dari hari ini, hanya untuk kemasan. */
  opening?: { qty: string; totalCost: number; daysAgo: number; expiresInDays?: number };
}

interface CustomerSeed {
  name: string;
  phone?: string;
  note?: string;
  debtLimit?: number;
  records: { type: 'OPENING' | 'PAYMENT'; amount: number; daysAgo: number }[];
}

const TIMEZONE = 'Asia/Jakarta';
const DAY_MS = 86_400_000;

// PIN akun contoh, hanya untuk database lokal.
const OWNER = { name: 'Sri', phone: '+6281234567890', pin: '482913' };
const STAFF = { name: 'Dewi', phone: '+6281298765432', pin: '739154' };

const PRODUCTS: ProductSeed[] = [
  // Segar
  { name: 'Cabai Rawit', category: 'Bumbu Dapur', freshDays: 4, minStock: '1', base: { name: 'kg', sellPrice: 60000 }, units: [{ name: 'ons', factor: '0.1', sellPrice: 6500 }, { name: '¼ kg', factor: '0.25', sellPrice: 15500 }], opening: { qty: '3.25', totalCost: 146250, daysAgo: 1 } },
  { name: 'Cabai Merah Keriting', category: 'Bumbu Dapur', freshDays: 5, minStock: '1', base: { name: 'kg', sellPrice: 45000 }, units: [{ name: 'ons', factor: '0.1', sellPrice: 5000 }], opening: { qty: '2', totalCost: 68000, daysAgo: 2 } },
  { name: 'Bawang Merah', category: 'Bumbu Dapur', freshDays: 30, minStock: '2', base: { name: 'kg', sellPrice: 40000 }, units: [{ name: 'ons', factor: '0.1', sellPrice: 4500 }], opening: { qty: '5', totalCost: 160000, daysAgo: 3 } },
  { name: 'Bawang Putih', category: 'Bumbu Dapur', freshDays: 45, minStock: '2', base: { name: 'kg', sellPrice: 42000 }, units: [{ name: 'ons', factor: '0.1', sellPrice: 4500 }], opening: { qty: '1.5', totalCost: 51000, daysAgo: 5 } },
  { name: 'Tomat', category: 'Sayuran', freshDays: 5, minStock: '2', base: { name: 'kg', sellPrice: 14000 }, opening: { qty: '4', totalCost: 36000, daysAgo: 1 } },
  { name: 'Kangkung', category: 'Sayuran', freshDays: 2, minStock: '5', base: { name: 'ikat', sellPrice: 3000 }, opening: { qty: '15', totalCost: 30000, daysAgo: 1 } },
  { name: 'Bayam', category: 'Sayuran', freshDays: 2, minStock: '5', base: { name: 'ikat', sellPrice: 3000 }, opening: { qty: '4', totalCost: 8000, daysAgo: 3 } },
  { name: 'Sawi Hijau', category: 'Sayuran', freshDays: 3, minStock: '5', base: { name: 'ikat', sellPrice: 4000 } },
  { name: 'Wortel', category: 'Sayuran', freshDays: 10, minStock: '1', base: { name: 'kg', sellPrice: 16000 }, opening: { qty: '3', totalCost: 33000, daysAgo: 2 } },
  { name: 'Kentang', category: 'Sayuran', freshDays: 20, minStock: '2', base: { name: 'kg', sellPrice: 18000 }, opening: { qty: '6', totalCost: 84000, daysAgo: 4 } },
  { name: 'Pisang Ambon', category: 'Buah', freshDays: 5, minStock: '2', base: { name: 'sisir', sellPrice: 22000 }, opening: { qty: '6', totalCost: 96000, daysAgo: 2 } },
  { name: 'Jeruk Medan', category: 'Buah', freshDays: 10, minStock: '2', base: { name: 'kg', sellPrice: 25000 }, opening: { qty: '5', totalCost: 95000, daysAgo: 3 } },
  { name: 'Tahu Putih', category: 'Lainnya', freshDays: 2, minStock: '10', base: { name: 'buah', sellPrice: 1000 }, opening: { qty: '40', totalCost: 28000, daysAgo: 0 } },
  { name: 'Tempe', category: 'Lainnya', freshDays: 3, minStock: '5', base: { name: 'papan', sellPrice: 6000 }, opening: { qty: '12', totalCost: 54000, daysAgo: 0 } },
  { name: 'Telur Ayam', category: 'Sembako', freshDays: 21, minStock: '30', base: { name: 'butir', sellPrice: 2000 }, units: [{ name: 'kg', factor: '16', sellPrice: 30000 }, { name: 'papan', factor: '30', sellPrice: 57000 }], opening: { qty: '84', totalCost: 142800, daysAgo: 4 } },
  // Kemasan
  { name: 'Beras Medium', category: 'Sembako', minStock: '10', base: { name: 'kg', sellPrice: 14500 }, units: [{ name: 'karung', factor: '25', sellPrice: 350000 }], opening: { qty: '50', totalCost: 650000, daysAgo: 6 } },
  { name: 'Gula Pasir', category: 'Sembako', minStock: '5', base: { name: 'kg', sellPrice: 18500 }, opening: { qty: '12', totalCost: 204000, daysAgo: 6 } },
  { name: 'Minyak Goreng 1 L', category: 'Sembako', minStock: '6', base: { name: 'pcs', sellPrice: 20000, barcode: '2000000000015' }, units: [{ name: 'dus', factor: '12', sellPrice: 232000 }], opening: { qty: '18', totalCost: 324000, daysAgo: 6, expiresInDays: 300 } },
  { name: 'Tepung Terigu 1 kg', category: 'Sembako', minStock: '4', base: { name: 'pcs', sellPrice: 13000, barcode: '2000000000022' }, opening: { qty: '3', totalCost: 33000, daysAgo: 6, expiresInDays: 120 } },
  { name: 'Garam Halus 250 g', category: 'Bumbu Dapur', minStock: '5', base: { name: 'pcs', sellPrice: 3500, barcode: '2000000000039' }, opening: { qty: '20', totalCost: 50000, daysAgo: 6 } },
  { name: 'Kecap Manis Sachet', category: 'Bumbu Dapur', minStock: '12', base: { name: 'pcs', sellPrice: 2000, barcode: '2000000000046' }, units: [{ name: 'renteng', factor: '12', sellPrice: 22000 }], opening: { qty: '36', totalCost: 57600, daysAgo: 6, expiresInDays: 200 } },
  { name: 'Mi Instan Goreng', category: 'Mi & Instan', minStock: '20', base: { name: 'pcs', sellPrice: 3500, barcode: '2000000000053' }, units: [{ name: 'dus', factor: '40', sellPrice: 125000, barcode: '2000000000060' }], opening: { qty: '80', totalCost: 230000, daysAgo: 5, expiresInDays: 150 } },
  { name: 'Mi Instan Kuah', category: 'Mi & Instan', minStock: '20', base: { name: 'pcs', sellPrice: 3500, barcode: '2000000000077' }, units: [{ name: 'dus', factor: '40', sellPrice: 122000 }] },
  { name: 'Kopi Sachet', category: 'Minuman', minStock: '20', base: { name: 'pcs', sellPrice: 2000, barcode: '2000000000084' }, units: [{ name: 'renteng', factor: '10', sellPrice: 18000 }], opening: { qty: '60', totalCost: 93000, daysAgo: 5, expiresInDays: 240 } },
  { name: 'Teh Celup', category: 'Minuman', minStock: '3', base: { name: 'pcs', sellPrice: 8000, barcode: '2000000000091' }, opening: { qty: '10', totalCost: 65000, daysAgo: 5, expiresInDays: 365 } },
  { name: 'Air Mineral 600 ml', category: 'Minuman', minStock: '12', base: { name: 'pcs', sellPrice: 4000, barcode: '2000000000107' }, units: [{ name: 'dus', factor: '24', sellPrice: 65000 }], opening: { qty: '48', totalCost: 110000, daysAgo: 5, expiresInDays: 400 } },
  { name: 'Susu UHT 250 ml', category: 'Minuman', minStock: '6', base: { name: 'pcs', sellPrice: 7000, barcode: '2000000000114' }, opening: { qty: '9', totalCost: 51300, daysAgo: 20, expiresInDays: 5 } },
  { name: 'Keripik Singkong', category: 'Makanan Ringan', minStock: '5', base: { name: 'pcs', sellPrice: 5000, barcode: '2000000000121' }, opening: { qty: '14', totalCost: 53200, daysAgo: 20, expiresInDays: -1 } },
  { name: 'Biskuit Kelapa', category: 'Makanan Ringan', minStock: '4', base: { name: 'pcs', sellPrice: 9000, barcode: '2000000000138' }, opening: { qty: '11', totalCost: 80300, daysAgo: 8, expiresInDays: 90 } },
  { name: 'Sabun Cuci Piring', category: 'Kebutuhan Rumah', minStock: '4', base: { name: 'pcs', sellPrice: 5500, barcode: '2000000000145' }, opening: { qty: '16', totalCost: 72000, daysAgo: 8 } },
];

const CUSTOMERS: CustomerSeed[] = [
  { name: 'Bu Ani', phone: '+6281311112222', note: 'Rumah cat hijau', debtLimit: 200000, records: [{ type: 'OPENING', amount: 175000, daysAgo: 8 }, { type: 'PAYMENT', amount: 50000, daysAgo: 4 }] },
  // Melewati batas
  { name: 'Pak Joko', phone: '+6281333334444', debtLimit: 200000, records: [{ type: 'OPENING', amount: 310000, daysAgo: 42 }] },
  { name: 'Mbak Rini', note: 'Kos belakang', records: [{ type: 'OPENING', amount: 45000, daysAgo: 2 }] },
  // Lunas
  { name: 'Bu Tini', note: 'Rumah pojok', records: [{ type: 'OPENING', amount: 60000, daysAgo: 15 }, { type: 'PAYMENT', amount: 60000, daysAgo: 1 }] },
  // Titipan
  { name: 'Pak Budi', phone: '+6281355556666', records: [{ type: 'OPENING', amount: 45000, daysAgo: 12 }, { type: 'PAYMENT', amount: 50000, daysAgo: 3 }] },
];

const now = new Date();
const daysAgo = (days: number) => new Date(now.getTime() - days * DAY_MS);
const hash = (payload: unknown) => createHash('sha256').update(JSON.stringify(payload)).digest('hex');

async function createProduct(tx: Tx, seed: ProductSeed, ctx: { warungId: string; ownerId: string; categoryId: string }) {
  const { warungId, ownerId, categoryId } = ctx;
  const { opening } = seed;
  const qty = roundQty(opening?.qty ?? '0');
  const costPerBase = opening ? roundCost(new Prisma.Decimal(opening.totalCost).div(qty)) : new Prisma.Decimal(0);

  const product = await tx.product.create({
    data: {
      warungId,
      categoryId,
      name: seed.name,
      kind: seed.freshDays === undefined ? 'PACKAGED' : 'FRESH',
      freshDays: seed.freshDays ?? null,
      minStock: seed.minStock,
      stockQty: qty,
      avgCost: costPerBase,
    },
  });

  const units = [{ ...seed.base, factor: '1', isBase: true }, ...(seed.units ?? []).map((u) => ({ ...u, isBase: false }))];
  let baseUnitId = '';
  for (const { name, factor, isBase, sellPrice, barcode } of units) {
    const unit = await tx.productUnit.create({
      data: { warungId, productId: product.id, name, factor, isBase, sellPrice, barcode: barcode ?? null },
    });
    await tx.priceHistory.create({ data: { productUnitId: unit.id, newPrice: sellPrice, changedById: ownerId } });
    if (isBase) baseUnitId = unit.id;
  }

  if (!opening) return;

  const occurredAt = daysAgo(opening.daysAgo);
  let expiresOn: Date | null = null;
  if (seed.freshDays !== undefined) expiresOn = dateColumn(localDate(occurredAt, TIMEZONE), seed.freshDays);
  else if (opening.expiresInDays !== undefined) expiresOn = dateColumn(localDate(now, TIMEZONE), opening.expiresInDays);

  const batch = await tx.stockBatch.create({
    data: { productId: product.id, qtyInitial: qty, qtyRemaining: qty, receivedAt: occurredAt, expiresOn },
  });
  const transaction = await tx.stockTransaction.create({
    data: {
      warungId,
      type: 'OPENING',
      clientRef: randomUUID(),
      payloadHash: hash({ type: 'OPENING', occurredAt, productId: product.id, opening }),
      occurredAt,
      totalAmount: opening.totalCost,
      totalCost: opening.totalCost,
      createdById: ownerId,
    },
  });
  const item = await tx.stockTransactionItem.create({
    data: {
      transactionId: transaction.id,
      productId: product.id,
      productUnitId: baseUnitId,
      productName: product.name,
      unitName: seed.base.name,
      factor: '1',
      qty,
      qtyBase: qty,
      listPrice: seed.base.sellPrice,
      subtotal: opening.totalCost,
      costPerBase,
      costTotal: opening.totalCost,
      avgCostBefore: '0',
    },
  });
  await tx.stockMovement.create({
    data: { productId: product.id, itemId: item.id, batchId: batch.id, qtyChange: qty, balanceAfter: qty },
  });
}

async function createCustomer(tx: Tx, seed: CustomerSeed, ctx: { warungId: string; ownerId: string }) {
  const { warungId, ownerId } = ctx;
  const customerId = randomUUID();
  await tx.customer.create({
    data: {
      id: customerId,
      warungId,
      name: seed.name,
      phone: seed.phone ?? null,
      note: seed.note ?? null,
      debtLimit: seed.debtLimit ?? null,
    },
  });

  let balance = 0;
  let debtSince: Date | null = null;
  let lastPaymentAt: Date | null = null;
  for (const { type, amount, daysAgo: age } of seed.records) {
    const occurredAt = daysAgo(age);
    const record = await tx.debtRecord.create({
      data: {
        warungId,
        customerId,
        type,
        clientRef: randomUUID(),
        payloadHash: hash({ type, occurredAt, customerId, amount }),
        amount,
        occurredAt,
        createdById: ownerId,
      },
    });
    const change = type === 'OPENING' ? amount : -amount;
    const before = balance;
    balance += change;
    if (balance <= 0) debtSince = null;
    else if (before <= 0) debtSince = occurredAt;
    if (type === 'PAYMENT') lastPaymentAt = occurredAt;
    await tx.debtEntry.create({
      data: { customerId, debtRecordId: record.id, amount: change, balanceAfter: balance, occurredAt },
    });
  }
  await tx.customer.update({ where: { id: customerId }, data: { debtBalance: balance, debtSince, lastPaymentAt } });
}

async function main() {
  const env = parseEnv(process.env);
  if (env.NODE_ENV === 'production') throw new Error('Seed tidak boleh dijalankan di production.');

  const prisma = createPrisma(env.DATABASE_URL);
  try {
    if (await prisma.user.findUnique({ where: { phone: OWNER.phone } })) {
      console.log('Data contoh sudah ada, tidak ada yang diubah. Untuk mengulang dari awal: npx prisma migrate reset');
      return;
    }

    const [ownerPin, staffPin] = await Promise.all([argon2.hash(OWNER.pin), argon2.hash(STAFF.pin)]);

    await prisma.$transaction(
      async (tx) => {
        const warung = await tx.warung.create({ data: { name: 'Warung Bu Sri', timezone: TIMEZONE } });
        const warungId = warung.id;
        const owner = await tx.user.create({
          data: { warungId, name: OWNER.name, phone: OWNER.phone, pinHash: ownerPin, role: 'OWNER' },
        });
        await tx.user.create({
          data: { warungId, name: STAFF.name, phone: STAFF.phone, pinHash: staffPin, role: 'STAFF' },
        });

        const categoryIds = new Map<string, string>();
        for (const [sortOrder, name] of DEFAULT_CATEGORIES.entries()) {
          const category = await tx.category.create({ data: { warungId, name, sortOrder } });
          categoryIds.set(name, category.id);
        }

        for (const product of PRODUCTS) {
          const categoryId = categoryIds.get(product.category);
          if (!categoryId) throw new Error(`Kategori tidak ada: ${product.category}`);
          await createProduct(tx, product, { warungId, ownerId: owner.id, categoryId });
        }
        for (const customer of CUSTOMERS) await createCustomer(tx, customer, { warungId, ownerId: owner.id });
      },
      { timeout: 30_000 },
    );
    console.log(`Seed selesai: ${PRODUCTS.length} barang, ${CUSTOMERS.length} pelanggan.`);
  } finally {
    await prisma.$disconnect();
  }
}

await main();
