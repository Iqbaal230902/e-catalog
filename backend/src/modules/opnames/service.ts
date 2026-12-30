import type { OpnameStatus, Prisma, PrismaClient } from '../../../generated/prisma/client.js';
import { AppError, notFound } from '../../lib/errors.js';
import { newId } from '../../lib/id.js';
import { hashPayload } from '../../lib/idempotency.js';
import { roundRupiah } from '../../lib/money.js';
import { inTransaction, isUniqueViolation, type Tx } from '../../lib/prisma.js';
import { decodeCursor, encodeCursor } from '../../lib/validation.js';
import type { Session } from '../auth/service.js';
import { occurredCursorSchema } from '../transactions/schema.js';
import { presentStock, StockService, type StockLine } from '../stock/service.js';

const detail = {
  createdBy: { select: { id: true, name: true } },
  transaction: { select: { id: true, totalCost: true } },
  items: {
    orderBy: { product: { name: 'asc' } },
    include: { product: { select: { name: true, avgCost: true, units: { where: { isBase: true }, select: { name: true } } } } },
  },
} satisfies Prisma.StockOpnameInclude;
type Opname = Prisma.StockOpnameGetPayload<{ include: typeof detail }>;

export class OpnameService {
  constructor(private readonly prisma: PrismaClient) {}

  async list({ warungId }: Session, { cursor, limit }: { cursor?: string; limit: number }) {
    const after = cursor ? decodeCursor(occurredCursorSchema, cursor) : null;
    const rows = await this.prisma.stockOpname.findMany({
      where: {
        warungId,
        ...(after ? { OR: [{ createdAt: { lt: after.occurredAt } }, { createdAt: after.occurredAt, id: { lt: after.id } }] } : {}),
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
      include: detail,
    });
    const page = rows.slice(0, limit);
    const last = page.at(-1);
    return {
      data: page.map(summarize),
      meta: {
        nextCursor: rows.length > limit && last ? encodeCursor({ occurredAt: last.createdAt.toISOString(), id: last.id }) : null,
      },
    };
  }

  async get({ warungId }: Session, id: string) {
    const opname = await this.prisma.stockOpname.findFirst({ where: { id, warungId }, include: detail });
    if (!opname) throw notFound();
    return { ...summarize(opname), note: opname.note, transactionId: opname.transaction?.id ?? null, items: opname.items.map(presentItem) };
  }

  /** `activeKey` unik menjamin hanya satu draft per warung. */
  async start(session: Session, note: string | null) {
    const { warungId, userId } = session;
    try {
      const { id } = await this.prisma.stockOpname.create({ data: { warungId, activeKey: warungId, note, createdById: userId } });
      return await this.get(session, id);
    } catch (error) {
      if (!isUniqueViolation(error)) throw error;
      const active = await this.prisma.stockOpname.findUnique({ where: { activeKey: warungId }, select: { id: true } });
      throw new AppError('OPNAME_ACTIVE', 409, { opnameId: active?.id ?? null });
    }
  }

  /** `systemQty` adalah stok saat dihitung, supaya penjualan sesudahnya tidak hilang. */
  async count({ warungId }: Session, id: string, productId: string, input: { countedQty: Prisma.Decimal; countedAt: Date }) {
    const now = new Date();
    const item = await inTransaction(this.prisma, async (tx) => {
      await lockDraft(tx, warungId, id);
      const product = (await StockService.lock(tx, warungId, [productId])).get(productId);
      if (!product) throw notFound();
      if (product.archivedAt) throw new AppError('PRODUCT_ARCHIVED', 422, { productId, productName: product.name });
      const values = {
        systemQty: product.stockQty,
        countedQty: input.countedQty,
        countedAt: input.countedAt > now ? now : input.countedAt,
      };
      return tx.stockOpnameItem.upsert({
        where: { opnameId_productId: { opnameId: id, productId } },
        create: { opnameId: id, productId, ...values },
        update: values,
        include: detail.items.include,
      });
    });
    return presentItem(item);
  }

  async removeItem({ warungId }: Session, id: string, productId: string): Promise<void> {
    await inTransaction(this.prisma, async (tx) => {
      await lockDraft(tx, warungId, id);
      await tx.stockOpnameItem.deleteMany({ where: { opnameId: id, productId } });
    });
  }

  /** Selisih diterapkan ke stok sekarang, bukan menimpa stok. Lihat prd-backend.md bagian 8. */
  async complete(session: Session, id: string) {
    const { warungId, userId, user } = session;
    const stock = await inTransaction(this.prisma, async (tx) => {
      await lockDraft(tx, warungId, id);
      const items = await tx.stockOpnameItem.findMany({ where: { opnameId: id }, orderBy: { id: 'asc' } });
      if (items.length === 0) throw new AppError('OPNAME_EMPTY', 422);
      const products = await StockService.lock(tx, warungId, items.map((item) => item.productId));
      const lines = items.flatMap(({ productId, countedQty, systemQty }): StockLine[] => {
        const product = products.get(productId);
        const unit = product?.units.find(({ isBase }) => isBase);
        const delta = countedQty.sub(systemQty);
        return product && unit && !delta.isZero() ? [{ product, unit, qty: delta, qtyBase: delta }] : [];
      });
      const now = new Date();
      if (lines.length > 0) {
        await StockService.post(
          tx,
          {
            warungId,
            type: 'ADJUSTMENT',
            clientRef: newId(),
            payloadHash: hashPayload({ type: 'ADJUSTMENT', opnameId: id }),
            occurredAt: now,
            createdById: userId,
            timezone: user.warung.timezone,
            opnameId: id,
          },
          lines,
        );
      }
      await close(tx, id, 'COMPLETED', now);
      return presentStock(products);
    });
    return { data: await this.get(session, id), meta: { stock } };
  }

  async cancel(session: Session, id: string) {
    await inTransaction(this.prisma, async (tx) => {
      await lockDraft(tx, session.warungId, id);
      await close(tx, id, 'CANCELLED', null);
    });
    return this.get(session, id);
  }
}

const close = (tx: Tx, id: string, status: OpnameStatus, completedAt: Date | null) =>
  tx.stockOpname.update({ where: { id }, data: { status, activeKey: null, completedAt } });

async function lockDraft(tx: Tx, warungId: string, id: string): Promise<void> {
  await tx.$queryRaw`SELECT id FROM StockOpname WHERE id = ${id} AND warungId = ${warungId} FOR UPDATE`;
  const opname = await tx.stockOpname.findFirst({ where: { id, warungId }, select: { status: true } });
  if (!opname) throw notFound();
  if (opname.status !== 'DRAFT') throw new AppError('OPNAME_NOT_DRAFT', 409);
}

const presentItem = ({ product, productId, systemQty, countedQty, countedAt }: Opname['items'][number]) => ({
  productId,
  productName: product.name,
  baseUnit: product.units[0]?.name ?? '',
  systemQty: systemQty.toFixed(3),
  countedQty: countedQty.toFixed(3),
  diff: countedQty.sub(systemQty).toFixed(3),
  countedAt: countedAt.toISOString(),
});

function summarize(opname: Opname) {
  const diffs = opname.items.map((item) => ({ qty: item.countedQty.sub(item.systemQty), avgCost: item.product.avgCost }));
  const estimate = diffs.reduce((sum, { qty, avgCost }) => sum + roundRupiah(qty.mul(avgCost)), 0);
  return {
    id: opname.id,
    status: opname.status,
    createdAt: opname.createdAt.toISOString(),
    completedAt: opname.completedAt?.toISOString() ?? null,
    createdBy: opname.createdBy,
    itemCount: opname.items.length,
    diffCount: diffs.filter(({ qty }) => !qty.isZero()).length,
    // Setelah selesai, memakai nilai yang benar-benar dicatat.
    diffValue: opname.status === 'COMPLETED' ? (opname.transaction?.totalCost ?? 0) : estimate,
  };
}
