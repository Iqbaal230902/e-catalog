import { Prisma, type Customer, type PrismaClient, type TransactionType } from '../../../generated/prisma/client.js';
import { AppError, invalidFields, notFound } from '../../lib/errors.js';
import { checkOccurredAt, hashPayload, matchReplay, retryOnDuplicate } from '../../lib/idempotency.js';
import { roundRupiah } from '../../lib/money.js';
import { inTransaction, type Tx } from '../../lib/prisma.js';
import { roundQty } from '../../lib/qty.js';
import { localDate, startOfDay } from '../../lib/time.js';
import { decodeCursor, encodeCursor } from '../../lib/validation.js';
import type { Session } from '../auth/service.js';
import { DebtLedger, presentBalance } from '../debts/ledger.js';
import { MAX_AMOUNT, presentStock, StockService, type LockedProducts, type StockLine } from '../stock/service.js';
import { withDetail, withSummary, presentDetail, presentSummary } from './presenter.js';
import { occurredCursorSchema, type ListTransactionsInput, type PurchaseInput, type SaleInput, type WasteInput } from './schema.js';
import { voidError } from './void-rules.js';

type Decimal = Prisma.Decimal;
const Decimal = Prisma.Decimal;
const PRICE_GRACE_MS = 7 * 86_400_000;

interface Payload {
  occurredAt: string;
  note?: string | null;
  supplierId?: string | null;
  customerId?: string | null;
  paidAmount?: number | null;
  items: unknown[];
}

interface PostInput {
  clientRef: string;
  occurredAt: Date;
  items: { productId: string }[];
}

export class TransactionService {
  constructor(private readonly prisma: PrismaClient) {}

  /** `raw`: isi asli dari HP, dipakai untuk mengenali kiriman ulang. */
  sale(session: Session, input: SaleInput, raw: Payload) {
    return this.post(session, 'SALE', input, raw, async (tx, products, occurredAt, payloadHash) => {
      const lines = input.items.map((item, i): StockLine => {
        const { product, unit } = resolveUnit(products, item);
        if (item.priceMode === 'NOMINAL') {
          const qty = roundQty(new Decimal(item.nominal).div(item.unitPrice));
          return {
            ...toLine(product, unit, qty, i, 'nominal'),
            priceMode: 'NOMINAL',
            unitPrice: item.unitPrice,
            subtotal: item.nominal,
          };
        }
        const subtotal = item.qty.mul(item.unitPrice);
        if (subtotal.gt(MAX_AMOUNT)) throw invalidFields({ [`items.${i}.qty`]: 'Total terlalu besar' });
        return { ...toLine(product, unit, item.qty, i), unitPrice: item.unitPrice, subtotal: roundRupiah(subtotal) };
      });
      await assertPrices(tx, session, lines);
      if (!input.allowNegative) StockService.assertEnough(lines);

      const total = lines.reduce((sum, line) => sum + (line.subtotal ?? 0), 0);
      if (total > MAX_AMOUNT) throw invalidFields({ items: 'Total nota terlalu besar' });
      const paidAmount = input.paidAmount ?? total;
      if (paidAmount > total) throw invalidFields({ paidAmount: 'Uang diterima melebihi total' });
      const debtAmount = total - paidAmount;
      if (debtAmount > 0 && !input.customerId) throw invalidFields({ customerId: 'Pilih pelanggan untuk kasbon' });

      let customer = input.customerId ? await DebtLedger.lock(tx, session.warungId, input.customerId) : null;
      if (customer && debtAmount > 0) {
        if (session.role === 'STAFF' && !session.user.warung.staffCanGiveCredit) throw new AppError('CREDIT_NOT_ALLOWED', 403);
        if (customer.archivedAt) throw new AppError('CUSTOMER_ARCHIVED', 422, { customerId: customer.id });
        const { debtBalance, debtLimit } = customer;
        if (!input.allowOverLimit && debtLimit !== null && debtBalance + debtAmount > debtLimit) {
          throw new AppError('DEBT_LIMIT_EXCEEDED', 409, { customerId: customer.id, debtBalance, debtLimit, requested: debtAmount });
        }
      }

      const id = await StockService.post(
        tx,
        { ...header(session, 'SALE', input, occurredAt, payloadHash), customerId: input.customerId, paidAmount, debtAmount },
        lines,
      );
      if (customer && debtAmount > 0) {
        customer = await DebtLedger.post(tx, customer, { amount: debtAmount, source: { transactionId: id }, occurredAt });
      }
      return { id, customer };
    });
  }

  purchase(session: Session, input: PurchaseInput, raw: Payload) {
    if (session.role === 'STAFF' && !session.user.warung.staffCanPurchase) throw new AppError('FORBIDDEN', 403);
    return this.post(session, 'PURCHASE', input, raw, async (tx, products, occurredAt, payloadHash) => {
      const { supplierId } = input;
      if (supplierId && !(await tx.supplier.findFirst({ where: { id: supplierId, warungId: session.warungId } }))) throw notFound();
      const receivedOn = localDate(occurredAt, session.user.warung.timezone);
      const lines = input.items.map((item, i): StockLine => {
        const { product, unit } = resolveUnit(products, item);
        if (item.expiresOn && item.expiresOn < receivedOn) {
          throw invalidFields({ [`items.${i}.expiresOn`]: 'Tanggal kedaluwarsa sudah lewat' });
        }
        return { ...toLine(product, unit, item.qty, i), subtotal: item.subtotal, expiresOn: item.expiresOn };
      });
      const id = await StockService.post(tx, { ...header(session, 'PURCHASE', input, occurredAt, payloadHash), supplierId }, lines);
      return { id, customer: null };
    });
  }

  waste(session: Session, input: WasteInput, raw: Payload) {
    return this.post(session, 'WASTE', input, raw, async (tx, products, occurredAt, payloadHash) => {
      const lines = input.items.map((item, i): StockLine => {
        const { product, unit } = resolveUnit(products, item);
        return { ...toLine(product, unit, item.qty, i), wasteReason: item.reason };
      });
      if (!input.allowNegative) StockService.assertEnough(lines);
      const id = await StockService.post(tx, header(session, 'WASTE', input, occurredAt, payloadHash), lines);
      return { id, customer: null };
    });
  }

  async list(session: Session, query: ListTransactionsInput) {
    const { timezone } = session.user.warung;
    if (query.createdById && session.role !== 'OWNER') throw new AppError('FORBIDDEN', 403);
    const after = query.cursor ? decodeCursor(occurredCursorSchema, query.cursor) : null;
    const rows = await this.prisma.stockTransaction.findMany({
      where: {
        ...visibleTo(session),
        ...(query.createdById ? { createdById: query.createdById } : {}),
        ...(query.type ? { type: query.type } : {}),
        ...(query.status ? { status: query.status } : {}),
        ...(query.customerId ? { customerId: query.customerId } : {}),
        ...(query.hasDebt === undefined ? {} : { debtAmount: query.hasDebt ? { gt: 0 } : 0 }),
        ...(query.productId ? { items: { some: { productId: query.productId } } } : {}),
        occurredAt: {
          ...(query.from ? { gte: startOfDay(query.from, timezone) } : {}),
          ...(query.to ? { lt: startOfDay(query.to, timezone, 1) } : {}),
        },
        ...(after ? { OR: [{ occurredAt: { lt: after.occurredAt } }, { occurredAt: after.occurredAt, id: { lt: after.id } }] } : {}),
      },
      orderBy: [{ occurredAt: 'desc' }, { id: 'desc' }],
      take: query.limit + 1,
      include: withSummary,
    });
    const page = rows.slice(0, query.limit);
    const last = page.at(-1);
    return {
      data: page.map((row) => presentSummary(row, session)),
      meta: {
        nextCursor: rows.length > query.limit && last ? encodeCursor({ occurredAt: last.occurredAt.toISOString(), id: last.id }) : null,
      },
    };
  }

  async get(session: Session, id: string) {
    const row = await this.prisma.stockTransaction.findFirst({ where: { id, ...visibleTo(session) }, include: withDetail });
    if (!row) throw notFound();
    return presentDetail(row, session);
  }

  async void(session: Session, id: string, reason: string) {
    const meta = await inTransaction(this.prisma, async (tx) => {
      const found = await tx.stockTransaction.findFirst({
        where: { id, ...visibleTo(session) },
        select: { items: { select: { productId: true } } },
      });
      if (!found) throw notFound();
      const products = await StockService.lock(tx, session.warungId, found.items.map((item) => item.productId));
      // Dibaca lagi setelah terkunci: dua pembatalan bersamaan hanya boleh berpengaruh sekali.
      const transaction = await tx.stockTransaction.findUniqueOrThrow({
        where: { id },
        include: { items: { orderBy: { id: 'asc' } } },
      });
      let customer = transaction.customerId ? await DebtLedger.lock(tx, session.warungId, transaction.customerId) : null;
      if (transaction.status === 'POSTED') {
        const error = voidError({ kind: 'STOCK', ...transaction }, session);
        if (error) throw error;
        await StockService.reverse(tx, transaction, products, session.user.warung.timezone);
        if (customer && transaction.debtAmount > 0) {
          customer = await DebtLedger.post(tx, customer, {
            amount: -transaction.debtAmount,
            source: { transactionId: id },
            occurredAt: transaction.occurredAt,
            isReversal: true,
          });
        }
        await tx.stockTransaction.update({
          where: { id },
          data: { status: 'VOIDED', voidedById: session.userId, voidedAt: new Date(), voidReason: reason },
        });
      }
      return { stock: presentStock(products), customer: presentBalance(customer) };
    });
    return { data: await this.get(session, id), meta };
  }

  /** Langkah bersama semua transaksi: kenali kiriman ulang, kunci barang, periksa, lalu catat. */
  private async post(
    session: Session,
    type: TransactionType,
    input: PostInput,
    raw: Payload,
    record: (
      tx: Tx,
      products: LockedProducts,
      occurredAt: Date,
      payloadHash: string,
    ) => Promise<{ id: string; customer: Customer | null }>,
  ) {
    const { warungId } = session;
    const payloadHash = hashPayload({
      type,
      occurredAt: raw.occurredAt,
      note: raw.note,
      supplierId: raw.supplierId,
      customerId: raw.customerId,
      paidAmount: raw.paidAmount,
      items: raw.items,
    });
    const findReplay = async (db: Tx) =>
      matchReplay(
        await db.stockTransaction.findUnique({ where: { warungId_clientRef: { warungId, clientRef: input.clientRef } } }),
        payloadHash,
        session,
      );

    const result = await retryOnDuplicate(async () => {
      const replayedId = await findReplay(this.prisma);
      if (replayedId) return { id: replayedId, replayed: true, meta: await this.currentMeta(replayedId) };
      return inTransaction(this.prisma, async (tx) => {
        const occurredAt = checkOccurredAt(input.occurredAt);
        const products = await StockService.lock(tx, warungId, input.items.map((item) => item.productId));
        // Kiriman kembar bisa selesai selagi menunggu kunci; stoknya jangan diperiksa dua kali.
        const doneId = await findReplay(tx);
        if (doneId) return { id: doneId, replayed: true, meta: await this.currentMeta(doneId, tx) };
        const { id, customer } = await record(tx, products, occurredAt, payloadHash);
        return { id, replayed: false, meta: { stock: presentStock(products), customer: presentBalance(customer) } };
      });
    });
    return { data: await this.get(session, result.id), meta: { replayed: result.replayed, ...result.meta } };
  }

  private async currentMeta(id: string, db: Tx = this.prisma) {
    const row = await db.stockTransaction.findUniqueOrThrow({
      where: { id },
      include: { customer: true, items: { include: { product: { include: { units: true } } } } },
    });
    return {
      stock: presentStock(new Map(row.items.map(({ product }) => [product.id, product]))),
      customer: presentBalance(row.customer),
    };
  }
}

/** Transaksi yang boleh dilihat. Milik orang lain dibalas 404 kepada penjaga. */
const visibleTo = (session: Session) => ({
  warungId: session.warungId,
  ...(session.role === 'OWNER' ? {} : { createdById: session.userId }),
});

const header = (
  session: Session,
  type: TransactionType,
  input: { clientRef: string; note: string | null },
  occurredAt: Date,
  payloadHash: string,
) => ({
  warungId: session.warungId,
  type,
  clientRef: input.clientRef,
  payloadHash,
  occurredAt,
  note: input.note,
  createdById: session.userId,
  timezone: session.user.warung.timezone,
});

function resolveUnit(products: LockedProducts, { productId, productUnitId }: { productId: string; productUnitId: string }) {
  const product = products.get(productId);
  if (!product) throw notFound();
  const details = { productId, productName: product.name };
  if (product.archivedAt) throw new AppError('PRODUCT_ARCHIVED', 422, details);
  const unit = product.units.find(({ id }) => id === productUnitId);
  if (!unit || unit.archivedAt) throw new AppError('UNIT_MISMATCH', 422, details);
  return { product, unit };
}

function toLine(product: StockLine['product'], unit: StockLine['unit'], qty: Decimal, i: number, field = 'qty'): StockLine {
  const qtyBase = roundQty(qty.mul(unit.factor));
  if (qty.isZero() || qtyBase.isZero()) throw invalidFields({ [`items.${i}.${field}`]: 'Jumlah terlalu kecil' });
  if (qtyBase.gt(99_999_999) || qty.gt(99_999_999)) throw invalidFields({ [`items.${i}.${field}`]: 'Jumlah terlalu besar' });
  return { product, unit, qty, qtyBase };
}

/** Penjaga tanpa izin ubah harga: harga lama yang masih berlaku 7 hari terakhir tetap diterima (kiriman offline). */
async function assertPrices(tx: Tx, session: Session, lines: StockLine[]): Promise<void> {
  if (session.role === 'OWNER' || session.user.warung.staffCanChangePrice) return;
  const changed = lines.filter((line) => line.unitPrice !== line.unit.sellPrice);
  if (changed.length === 0) return;
  const history = await tx.priceHistory.findMany({
    where: { productUnitId: { in: changed.map((line) => line.unit.id) }, createdAt: { gte: new Date(Date.now() - PRICE_GRACE_MS) } },
  });
  const rejected = changed.filter(
    ({ unit, unitPrice }) =>
      !history.some((row) => row.productUnitId === unit.id && (row.newPrice === unitPrice || row.oldPrice === unitPrice)),
  );
  if (rejected.length === 0) return;
  throw new AppError('PRICE_CHANGE_NOT_ALLOWED', 403, {
    items: rejected.map(({ product, unit }) => ({ productId: product.id, productName: product.name, listPrice: unit.sellPrice })),
  });
}
