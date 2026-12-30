import { Prisma, type Product, type ProductUnit, type StockBatch, type TransactionType } from '../../../generated/prisma/client.js';
import { AppError, invalidFields, notFound } from '../../lib/errors.js';
import { newId } from '../../lib/id.js';
import { hashPayload } from '../../lib/idempotency.js';
import { roundCost, roundRupiah } from '../../lib/money.js';
import type { Tx } from '../../lib/prisma.js';
import { dateColumn, localDate } from '../../lib/time.js';
import { stockStatus } from '../products/presenter.js';

type Decimal = Prisma.Decimal;
const ZERO = new Prisma.Decimal(0);
const MAX_AVG_COST = new Prisma.Decimal('9999999999.9999');
const MAX_STOCK = new Prisma.Decimal('999999999.999');
export const MAX_AMOUNT = 2_000_000_000;

export type LockedProduct = Product & { units: ProductUnit[] };
export type LockedProducts = Map<string, LockedProduct>;

export interface StockLine {
  product: LockedProduct;
  unit: ProductUnit;
  /** Dalam satuan yang dipilih. Negatif hanya pada `ADJUSTMENT`. */
  qty: Decimal;
  /** Dalam satuan dasar, 3 desimal. */
  qtyBase: Decimal;
  priceMode?: 'QTY' | 'NOMINAL';
  unitPrice?: number;
  subtotal?: number;
  /** Kosong pada barang segar yang masuk berarti dihitung dari `freshDays`. */
  expiresOn?: string | null;
  wasteReason?: Prisma.StockTransactionItemCreateManyInput['wasteReason'];
}

export interface StockHeader {
  id?: string;
  warungId: string;
  type: TransactionType;
  clientRef: string;
  payloadHash: string;
  occurredAt: Date;
  createdById: string;
  timezone: string;
  note?: string | null;
  supplierId?: string | null;
  customerId?: string | null;
  opnameId?: string | null;
  paidAmount?: number;
  debtAmount?: number;
}

const INCOMING = new Set<TransactionType>(['OPENING', 'PURCHASE']);

/** Satu-satunya tempat yang mengubah stok (CLAUDE.md aturan 1). Aturannya di prd-backend.md bagian 4. */
export const StockService = {
  /** Mengunci barang menurut urutan id, supaya dua transaksi tidak saling menunggu. */
  async lock(tx: Tx, warungId: string, productIds: Iterable<string>): Promise<LockedProducts> {
    const ids = [...new Set(productIds)].sort();
    await tx.$queryRaw`
      SELECT id FROM Product FORCE INDEX (PRIMARY)
      WHERE id IN (${Prisma.join(ids)}) AND warungId = ${warungId} ORDER BY id FOR UPDATE`;
    const products = await tx.product.findMany({ where: { id: { in: ids }, warungId }, include: { units: true } });
    if (products.length !== ids.length) throw notFound();
    return new Map(products.map((product) => [product.id, product]));
  },

  /** Menolak stok keluar yang melebihi stok, dijumlahkan per barang dari semua baris. */
  assertEnough(lines: StockLine[]): void {
    const requested = new Map<LockedProduct, Decimal>();
    for (const { product, qtyBase } of lines) requested.set(product, (requested.get(product) ?? ZERO).add(qtyBase));
    const items = [...requested]
      .filter(([product, qty]) => qty.gt(product.stockQty))
      .map(([product, qty]) => ({
        productId: product.id,
        productName: product.name,
        available: product.stockQty.toFixed(3),
        requested: qty.toFixed(3),
        baseUnit: product.units.find((unit) => unit.isBase)?.name ?? '',
      }));
    if (items.length > 0) throw new AppError('INSUFFICIENT_STOCK', 409, { items });
  },

  /**
   * Mencatat satu transaksi stok. Barang harus sudah dikunci dengan `lock` (atau baru dibuat).
   * `stockQty` dan `avgCost` di `line.product` ikut diperbarui.
   */
  async post(tx: Tx, header: StockHeader, lines: StockLine[]): Promise<string> {
    const { type, occurredAt, timezone, warungId } = header;
    const transactionId = header.id ?? newId();
    const ledger = new Ledger(await openBatches(tx, lines, type));
    const items: Prisma.StockTransactionItemCreateManyInput[] = [];
    let totalAmount = 0;
    let totalCost = 0;

    for (const [i, line] of lines.entries()) {
      const { product, unit, qtyBase } = line;
      const subtotal = line.subtotal ?? 0;
      const itemId = newId();
      const avgCostBefore = product.avgCost;
      const isIncoming = INCOMING.has(type);
      const costPerBase = isIncoming ? roundCost(new Prisma.Decimal(subtotal).div(qtyBase)) : avgCostBefore;
      const costTotal = isIncoming ? subtotal : roundRupiah(qtyBase.mul(avgCostBefore));
      totalAmount += subtotal;
      totalCost += costTotal;

      if (isIncoming) {
        const before = Prisma.Decimal.max(product.stockQty, 0);
        product.avgCost = before.isZero()
          ? costPerBase
          : roundCost(before.mul(avgCostBefore).add(subtotal).div(before.add(qtyBase)));
        if (product.avgCost.gt(MAX_AVG_COST)) {
          const field = type === 'OPENING' ? 'opening.totalCost' : `items.${i}.subtotal`;
          throw invalidFields({ [field]: 'Total modal terlalu besar untuk stok ini' });
        }
      }
      if (isIncoming || (type === 'ADJUSTMENT' && qtyBase.gt(0))) {
        ledger.receive(product, itemId, qtyBase, occurredAt, expiryDate(line, occurredAt, timezone));
      } else {
        ledger.take(product, itemId, qtyBase.abs());
      }
      if (product.stockQty.abs().gt(MAX_STOCK)) throw invalidFields({ [`items.${i}.qty`]: 'Jumlah terlalu besar' });

      items.push({
        id: itemId,
        transactionId,
        productId: product.id,
        productUnitId: unit.id,
        productName: product.name,
        unitName: unit.name,
        factor: unit.factor,
        priceMode: line.priceMode ?? 'QTY',
        qty: line.qty,
        qtyBase,
        listPrice: unit.sellPrice,
        unitPrice: line.unitPrice ?? 0,
        subtotal,
        costPerBase,
        costTotal,
        avgCostBefore,
        wasteReason: line.wasteReason ?? null,
      });
    }
    if (totalAmount > MAX_AMOUNT || Math.abs(totalCost) > MAX_AMOUNT) throw invalidFields({ items: 'Total nota terlalu besar' });

    await tx.stockTransaction.create({
      data: {
        id: transactionId,
        warungId,
        type,
        clientRef: header.clientRef,
        payloadHash: header.payloadHash,
        occurredAt,
        note: header.note ?? null,
        supplierId: header.supplierId ?? null,
        customerId: header.customerId ?? null,
        opnameId: header.opnameId ?? null,
        totalAmount,
        totalCost,
        paidAmount: header.paidAmount ?? 0,
        debtAmount: header.debtAmount ?? 0,
        createdById: header.createdById,
      },
    });
    await tx.stockTransactionItem.createMany({ data: items });
    await ledger.save(tx);
    return transactionId;
  },

  /** Stok awal barang yang baru dibuat dalam transaksi database yang sama. */
  async postOpening(tx: Tx, input: OpeningInput): Promise<void> {
    const { product, baseUnit, qty, totalCost, expiresOn, occurredAt, timezone, createdById } = input;
    const payload = { type: 'OPENING', productId: product.id, qty: qty.toFixed(3), totalCost };
    await this.post(
      tx,
      { warungId: product.warungId, type: 'OPENING', clientRef: newId(), payloadHash: hashPayload(payload), occurredAt, createdById, timezone },
      [{ product: { ...product, units: [baseUnit] }, unit: baseUnit, qty, qtyBase: qty, subtotal: totalCost, expiresOn }],
    );
  },

  /** Membalik semua pergerakan stok satu transaksi. Status dan izin diperiksa pemanggil. */
  async reverse(
    tx: Tx,
    transaction: { id: string; type: TransactionType; items: ReversedItem[] },
    products: LockedProducts,
    timezone: string,
  ): Promise<void> {
    const movements = await tx.stockMovement.findMany({
      where: { item: { transactionId: transaction.id }, isReversal: false },
      include: { batch: true },
      orderBy: { id: 'asc' },
    });
    if (transaction.type === 'PURCHASE') await assertUntouched(tx, transaction.id, products);

    const ledger = new Ledger([]);
    const now = new Date();
    for (const item of transaction.items) {
      const product = products.get(item.productId);
      if (!product) throw notFound();
      const own = movements.filter((movement) => movement.itemId === item.id);
      if (transaction.type === 'PURCHASE') {
        for (const { batch, qtyChange } of own) ledger.undo(product, item.id, batch, qtyChange);
      } else {
        const taken = own.flatMap(({ batch, qtyChange }) => (batch ? [{ batch, qty: qtyChange.abs() }] : []));
        const expiresOn = expiryDate({ product }, now, timezone);
        ledger.giveBack(product, item.id, item.qtyBase, taken, now, expiresOn);
      }
    }
    if (transaction.type === 'PURCHASE') {
      // Barang yang sama bisa muncul beberapa kali: modal kembali ke nilai sebelum baris pertama.
      for (const item of transaction.items.toReversed()) {
        const product = products.get(item.productId);
        if (product) product.avgCost = item.avgCostBefore;
      }
    }
    await ledger.save(tx);
  },
};

export interface OpeningInput {
  product: Product;
  baseUnit: ProductUnit;
  /** Dalam satuan dasar. */
  qty: Decimal;
  totalCost: number;
  /** `YYYY-MM-DD`. Kosong pada barang segar berarti dihitung dari `freshDays`. */
  expiresOn: string | null;
  occurredAt: Date;
  timezone: string;
  createdById: string;
}

interface ReversedItem {
  id: string;
  productId: string;
  qtyBase: Decimal;
  avgCostBefore: Decimal;
}

type Batch = Pick<StockBatch, 'id' | 'productId' | 'qtyInitial' | 'qtyRemaining' | 'receivedAt' | 'expiresOn'>;

/** Menghitung perubahan di memori, lalu menyimpannya sekaligus. */
class Ledger {
  private readonly products = new Set<LockedProduct>();
  private readonly created: Batch[] = [];
  private readonly changed = new Map<string, Batch>();
  private readonly movements: Prisma.StockMovementCreateManyInput[] = [];

  /** `available`: batch bersisa, sudah urut dari yang paling dulu keluar. */
  constructor(private readonly available: Batch[]) {}

  receive(product: LockedProduct, itemId: string, qty: Decimal, receivedAt: Date, expiresOn: Date | null, isReversal = false): void {
    const rest = qty.sub(this.coverMinus(product, itemId, qty, isReversal));
    if (rest.lte(0)) return;
    const batch = { id: newId(), productId: product.id, qtyInitial: rest, qtyRemaining: rest, receivedAt, expiresOn };
    this.created.push(batch);
    this.available.push(batch);
    this.move(product, itemId, batch.id, rest, isReversal);
  }

  take(product: LockedProduct, itemId: string, qty: Decimal): void {
    let rest = qty;
    for (const batch of this.available) {
      if (rest.lte(0)) return;
      if (batch.productId !== product.id || batch.qtyRemaining.lte(0)) continue;
      const part = Prisma.Decimal.min(rest, batch.qtyRemaining);
      this.changeBatch(batch, part.neg());
      this.move(product, itemId, batch.id, part.neg(), false);
      rest = rest.sub(part);
    }
    if (rest.gt(0)) this.move(product, itemId, null, rest.neg(), false);
  }

  /** Mengembalikan barang keluar: tutup minus, lalu batch asal, sisanya batch baru. */
  giveBack(
    product: LockedProduct,
    itemId: string,
    qty: Decimal,
    taken: { batch: Batch; qty: Decimal }[],
    now: Date,
    expiresOn: Date | null,
  ): void {
    let rest = qty.sub(this.coverMinus(product, itemId, qty, true));
    for (const { batch: original, qty: max } of taken) {
      if (rest.lte(0)) return;
      const batch = this.changed.get(original.id) ?? original;
      const part = Prisma.Decimal.min(rest, max);
      this.changeBatch(batch, part);
      this.move(product, itemId, batch.id, part, true);
      rest = rest.sub(part);
    }
    if (rest.gt(0)) this.receive(product, itemId, rest, now, expiresOn, true);
  }

  undo(product: LockedProduct, itemId: string, original: Batch | null, qtyChange: Decimal): void {
    if (original) this.changeBatch(this.changed.get(original.id) ?? original, qtyChange.neg());
    this.move(product, itemId, original?.id ?? null, qtyChange.neg(), true);
  }

  async save(tx: Tx): Promise<void> {
    if (this.created.length > 0) await tx.stockBatch.createMany({ data: this.created });
    for (const batch of this.changed.values()) {
      await tx.stockBatch.update({ where: { id: batch.id }, data: { qtyRemaining: batch.qtyRemaining } });
    }
    await tx.stockMovement.createMany({ data: this.movements });
    for (const product of this.products) {
      // Barang yang stoknya kembali tidak boleh tersembunyi di arsip.
      if (!product.stockQty.isZero()) product.archivedAt = null;
      await tx.product.update({
        where: { id: product.id },
        data: { stockQty: product.stockQty, avgCost: product.avgCost, archivedAt: product.archivedAt },
      });
    }
  }

  private coverMinus(product: LockedProduct, itemId: string, qty: Decimal, isReversal: boolean): Decimal {
    const covered = Prisma.Decimal.min(qty, Prisma.Decimal.max(0, product.stockQty.neg()));
    if (covered.gt(0)) this.move(product, itemId, null, covered, isReversal);
    return covered;
  }

  private changeBatch(batch: Batch, change: Decimal): void {
    batch.qtyRemaining = batch.qtyRemaining.add(change);
    if (!this.created.includes(batch)) this.changed.set(batch.id, batch);
  }

  private move(product: LockedProduct, itemId: string, batchId: string | null, qtyChange: Decimal, isReversal: boolean): void {
    product.stockQty = product.stockQty.add(qtyChange);
    this.products.add(product);
    this.movements.push({ productId: product.id, itemId, batchId, qtyChange, balanceAfter: product.stockQty, isReversal });
  }
}

/** Urutan keluar: kedaluwarsa terdekat, tanpa tanggal paling akhir, lalu yang masuk lebih dulu. */
async function openBatches(tx: Tx, lines: StockLine[], type: TransactionType): Promise<StockBatch[]> {
  if (INCOMING.has(type)) return [];
  const batches = await tx.stockBatch.findMany({
    where: { productId: { in: [...new Set(lines.map((line) => line.product.id))] }, qtyRemaining: { gt: 0 } },
    orderBy: [{ receivedAt: 'asc' }, { id: 'asc' }],
  });
  const expiry = (batch: StockBatch) => batch.expiresOn?.getTime() ?? Number.MAX_SAFE_INTEGER;
  return batches.sort((a, b) => expiry(a) - expiry(b));
}

/** Pembelian hanya bisa dibatalkan selama belum ada pergerakan lain sesudahnya. */
async function assertUntouched(tx: Tx, transactionId: string, products: LockedProducts): Promise<void> {
  for (const productId of products.keys()) {
    const last = await tx.stockMovement.findFirst({
      where: { productId },
      orderBy: { id: 'desc' },
      select: { item: { select: { transactionId: true } } },
    });
    if (last?.item.transactionId !== transactionId) throw new AppError('NOT_VOIDABLE', 409, { reason: 'STOCK_MOVED' });
  }
}

function expiryDate({ product, expiresOn }: Pick<StockLine, 'product' | 'expiresOn'>, receivedAt: Date, timezone: string): Date | null {
  if (expiresOn) return dateColumn(expiresOn);
  if (product.freshDays === null) return null;
  return dateColumn(localDate(receivedAt, timezone), product.freshDays);
}

/** Bentuk `meta.stock` di kontrak. */
export const presentStock = (products: LockedProducts) =>
  [...products.values()].map((product) => ({
    productId: product.id,
    stockQty: product.stockQty.toFixed(3),
    stockStatus: stockStatus(product.stockQty, product.minStock),
  }));
