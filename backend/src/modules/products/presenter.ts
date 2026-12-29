import type { Prisma, PrismaClient, Role } from '../../../generated/prisma/client.js';
import type { Tx } from '../../lib/prisma.js';

export const withUnits = {
  units: { orderBy: [{ isBase: 'desc' }, { id: 'asc' }] },
} satisfies Prisma.ProductInclude;

export type ProductWithUnits = Prisma.ProductGetPayload<{ include: typeof withUnits }>;

export interface Viewer {
  role: Role;
  publicUrl: string;
}

export function stockStatus(stockQty: Prisma.Decimal, minStock: Prisma.Decimal): 'OUT' | 'LOW' | 'OK' {
  if (stockQty.lte(0)) return 'OUT';
  return stockQty.lte(minStock) ? 'LOW' : 'OK';
}

/** Bentuk Product di api-contract.md bagian 5. Harga modal hanya untuk OWNER. */
export async function presentProducts(db: PrismaClient | Tx, products: ProductWithUnits[], { role, publicUrl }: Viewer) {
  const batches = await db.stockBatch.groupBy({
    by: ['productId'],
    where: { productId: { in: products.map((p) => p.id) }, qtyRemaining: { gt: 0 }, expiresOn: { not: null } },
    _min: { expiresOn: true },
  });
  const expiry = new Map(batches.map((b) => [b.productId, b._min.expiresOn]));

  return products.map((p) => ({
    id: p.id,
    name: p.name,
    kind: p.kind,
    categoryId: p.categoryId,
    freshDays: p.freshDays,
    minStock: p.minStock.toFixed(3),
    stockQty: p.stockQty.toFixed(3),
    stockStatus: stockStatus(p.stockQty, p.minStock),
    nearestExpiry: expiry.get(p.id)?.toISOString().slice(0, 10) ?? null,
    avgCost: role === 'OWNER' ? p.avgCost.toFixed(4) : null,
    imageUrl: p.imagePath ? `${publicUrl}/files/${p.imagePath}` : null,
    archived: p.archivedAt !== null,
    updatedAt: p.updatedAt.toISOString(),
    units: p.units.map((u) => ({
      id: u.id,
      name: u.name,
      factor: u.factor.toFixed(4),
      isBase: u.isBase,
      sellPrice: u.sellPrice,
      barcode: u.barcode,
      archived: u.archivedAt !== null,
    })),
  }));
}
