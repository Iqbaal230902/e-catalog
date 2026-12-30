import { randomUUID } from 'node:crypto';
import { expect } from 'vitest';
import { findViolations } from '../../src/modules/stock/invariants.js';
import type { Account } from './accounts.js';
import { buildApp, call, prisma } from './app.js';
import type { ProductBody } from './products.js';

type App = ReturnType<typeof buildApp>;

export interface TransactionBody {
  id: string;
  type: string;
  status: string;
  occurredAt: string;
  totalAmount: number;
  paidAmount: number;
  debtAmount: number;
  totalCost: number | null;
  canVoid: boolean;
  void: { reason: string } | null;
  items: { qty: string; qtyBase: string; listPrice: number; unitPrice: number; subtotal: number; costTotal: number | null }[];
}
export interface MetaBody {
  replayed: boolean;
  stock: { productId: string; stockQty: string; stockStatus: string }[];
  customer: { id: string; debtBalance: number; debtSince: string | null } | null;
}

export const bodyOf = (res: { body: unknown }) => res.body as { data: TransactionBody; meta: MetaBody };

export const baseUnitOf = (product: ProductBody) => {
  const unit = product.units.find((u) => u.isBase);
  if (!unit) throw new Error('Tanpa satuan dasar');
  return unit;
};

export const line = (product: ProductBody, extra: object = {}, unit = baseUnitOf(product)) => ({
  productId: product.id,
  productUnitId: unit.id,
  ...extra,
});

export const saleLine = (product: ProductBody, qty: string, unitPrice = baseUnitOf(product).sellPrice) =>
  line(product, { priceMode: 'QTY', qty, unitPrice });

export const payload = (items: object[], extra: object = {}) => ({
  clientRef: randomUUID(),
  occurredAt: new Date().toISOString(),
  items,
  ...extra,
});

type Kind = 'sales' | 'purchases' | 'wastes';
export const post = (app: App, account: Account, kind: Kind, body: object) =>
  call(app, 'post', `/transactions/${kind}`, account.token).send(body);

export const voidTransaction = (app: App, account: Account, id: string) =>
  call(app, 'post', `/transactions/${id}/void`, account.token).send({ reason: 'Salah input' });

export const stockOf = async (id: string) => {
  const product = await prisma.product.findUniqueOrThrow({ where: { id }, include: { batches: { orderBy: { receivedAt: 'asc' } } } });
  return {
    qty: product.stockQty.toFixed(3),
    avgCost: product.avgCost.toFixed(4),
    batches: product.batches.map((b) => b.qtyRemaining.toFixed(3)),
  };
};

/** Invarian I1–I8 di schema.md. */
export const expectSound = async () => expect(await findViolations(prisma)).toEqual([]);
