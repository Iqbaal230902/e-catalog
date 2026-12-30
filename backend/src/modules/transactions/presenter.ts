import type { Prisma } from '../../../generated/prisma/client.js';
import type { Session } from '../auth/service.js';
import { canVoid } from './void-rules.js';

const person = { select: { id: true, name: true } };

export const withSummary = {
  createdBy: person,
  supplier: person,
  customer: person,
  items: { select: { productName: true }, orderBy: { id: 'asc' } },
} satisfies Prisma.StockTransactionInclude;

export const withDetail = {
  createdBy: person,
  voidedBy: person,
  supplier: person,
  customer: person,
  items: { orderBy: { id: 'asc' } },
} satisfies Prisma.StockTransactionInclude;

type SummaryRow = Prisma.StockTransactionGetPayload<{ include: typeof withSummary }>;
type DetailRow = Prisma.StockTransactionGetPayload<{ include: typeof withDetail }>;

/** Bagian yang sama di daftar dan detail. Modal hanya untuk OWNER. */
const common = (row: SummaryRow | DetailRow, session: Session) => ({
  id: row.id,
  type: row.type,
  status: row.status,
  occurredAt: row.occurredAt.toISOString(),
  createdBy: row.createdBy,
  supplier: row.supplier,
  customer: row.customer,
  totalAmount: row.totalAmount,
  paidAmount: row.paidAmount,
  debtAmount: row.debtAmount,
  totalCost: session.role === 'OWNER' ? row.totalCost : null,
});

export function presentSummary(row: SummaryRow, session: Session) {
  const names = [...new Set(row.items.map((item) => item.productName))];
  const more = names.length > 2 ? ` +${names.length - 2} lainnya` : '';
  return { ...common(row, session), itemCount: row.items.length, summary: names.slice(0, 2).join(', ') + more };
}

/** Bentuk transaksi lengkap di api-contract.md bagian 6. */
export function presentDetail(row: DetailRow, session: Session) {
  return {
    ...common(row, session),
    clientRef: row.clientRef,
    createdAt: row.createdAt.toISOString(),
    note: row.note,
    canVoid: canVoid({ kind: 'STOCK', ...row }, session),
    void: row.voidedAt && { at: row.voidedAt.toISOString(), by: row.voidedBy, reason: row.voidReason },
    items: row.items.map((item) => ({
      id: item.id,
      productId: item.productId,
      productUnitId: item.productUnitId,
      productName: item.productName,
      unitName: item.unitName,
      priceMode: item.priceMode,
      qty: item.qty.toFixed(3),
      qtyBase: item.qtyBase.toFixed(3),
      listPrice: item.listPrice,
      unitPrice: item.unitPrice,
      subtotal: item.subtotal,
      costTotal: session.role === 'OWNER' ? item.costTotal : null,
      wasteReason: item.wasteReason,
    })),
  };
}
