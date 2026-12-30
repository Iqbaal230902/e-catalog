import { Router } from 'express';
import { z } from 'zod';
import type { PrismaClient } from '../../../generated/prisma/client.js';
import { notFound } from '../../lib/errors.js';
import { inTransaction } from '../../lib/prisma.js';
import { parse, uuid } from '../../lib/validation.js';
import { getSession, requireRole } from '../../middleware/auth.js';
import type { Session } from '../auth/service.js';
import { StockService } from '../stock/service.js';
import { sellPrice } from './schema.js';

const updatePricesSchema = z.strictObject({
  items: z
    .array(z.strictObject({ productUnitId: uuid, sellPrice }))
    .min(1, 'Ubah minimal satu harga')
    .max(200, 'Maksimal 200 harga')
    .refine((items) => new Set(items.map((item) => item.productUnitId)).size === items.length, 'Satuan yang sama muncul dua kali'),
});

/** Harga Hari Ini: semua berhasil atau semua gagal. */
export class PriceService {
  constructor(private readonly prisma: PrismaClient) {}

  async update({ warungId, userId }: Session, { items }: z.output<typeof updatePricesSchema>) {
    const ids = items.map((item) => item.productUnitId);
    const updated = await inTransaction(this.prisma, async (tx) => {
      const found = await tx.productUnit.findMany({ where: { id: { in: ids }, warungId }, select: { productId: true } });
      if (found.length !== ids.length) throw notFound();
      const products = await StockService.lock(tx, warungId, found.map((unit) => unit.productId));
      const units = new Map([...products.values()].flatMap((product) => product.units.map((unit) => [unit.id, unit])));
      const changes = items.flatMap((item) => {
        const unit = units.get(item.productUnitId);
        return unit && unit.sellPrice !== item.sellPrice ? [{ unit, newPrice: item.sellPrice }] : [];
      });
      for (const { unit, newPrice } of changes) {
        await tx.productUnit.update({ where: { id: unit.id }, data: { sellPrice: newPrice } });
      }
      await tx.priceHistory.createMany({
        data: changes.map(({ unit, newPrice }) => ({ productUnitId: unit.id, oldPrice: unit.sellPrice, newPrice, changedById: userId })),
      });
      // Supaya sinkronisasi ke HP menangkapnya.
      await tx.product.updateMany({
        where: { id: { in: [...new Set(changes.map(({ unit }) => unit.productId))] } },
        data: { updatedAt: new Date() },
      });
      return changes.length;
    });
    return { updated };
  }
}

export function priceRoutes(prices: PriceService): Router {
  const router = Router();
  router.patch('/', requireRole('OWNER'), async (req, res) => {
    res.json({ data: await prices.update(getSession(res), parse(updatePricesSchema, req.body)) });
  });
  return router;
}
