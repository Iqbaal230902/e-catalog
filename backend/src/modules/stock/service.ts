import { createHash, randomUUID } from 'node:crypto';
import { Prisma, type Product, type ProductUnit } from '../../../generated/prisma/client.js';
import { invalidFields } from '../../lib/errors.js';
import { roundCost } from '../../lib/money.js';
import type { Tx } from '../../lib/prisma.js';
import { roundQty } from '../../lib/qty.js';
import { dateColumn, localDate } from '../../lib/time.js';

export interface OpeningInput {
  product: Product;
  baseUnit: ProductUnit;
  /** Dalam satuan dasar. */
  qty: Prisma.Decimal;
  totalCost: number;
  /** `YYYY-MM-DD`. Kosong pada barang segar berarti dihitung dari `freshDays`. */
  expiresOn: string | null;
  occurredAt: Date;
  timezone: string;
  createdById: string;
}

const MAX_AVG_COST = new Prisma.Decimal('9999999999.9999');

/**
 * Satu-satunya tempat yang mengubah stok (CLAUDE.md aturan 1). Sprint 1 hanya punya stok awal;
 * barang masuk, keluar, dan pembatalan menyusul di Sprint 2.
 */
export const StockService = {
  /** Stok awal barang yang baru dibuat dalam transaksi database yang sama, jadi stok sebelumnya pasti 0. */
  async postOpening(tx: Tx, input: OpeningInput): Promise<void> {
    const { product, baseUnit, totalCost, occurredAt, createdById } = input;
    const qty = roundQty(input.qty);
    const avgCost = roundCost(new Prisma.Decimal(totalCost).div(qty));
    if (avgCost.gt(MAX_AVG_COST)) {
      throw invalidFields({ 'opening.totalCost': 'Total modal terlalu besar untuk stok ini' });
    }

    const batch = await tx.stockBatch.create({
      data: {
        productId: product.id,
        qtyInitial: qty,
        qtyRemaining: qty,
        receivedAt: occurredAt,
        expiresOn: expiryDate(input),
      },
    });
    const transaction = await tx.stockTransaction.create({
      data: {
        warungId: product.warungId,
        type: 'OPENING',
        clientRef: randomUUID(),
        payloadHash: createHash('sha256')
          .update(JSON.stringify({ type: 'OPENING', productId: product.id, qty: qty.toFixed(3), totalCost }))
          .digest('hex'),
        occurredAt,
        totalAmount: totalCost,
        totalCost,
        createdById,
      },
    });
    const item = await tx.stockTransactionItem.create({
      data: {
        transactionId: transaction.id,
        productId: product.id,
        productUnitId: baseUnit.id,
        productName: product.name,
        unitName: baseUnit.name,
        factor: baseUnit.factor,
        qty,
        qtyBase: qty,
        listPrice: baseUnit.sellPrice,
        subtotal: totalCost,
        costPerBase: avgCost,
        costTotal: totalCost,
        avgCostBefore: product.avgCost,
      },
    });
    await tx.stockMovement.create({
      data: { productId: product.id, itemId: item.id, batchId: batch.id, qtyChange: qty, balanceAfter: qty },
    });
    await tx.product.update({ where: { id: product.id }, data: { stockQty: qty, avgCost } });
  },
};

function expiryDate({ product, expiresOn, occurredAt, timezone }: OpeningInput): Date | null {
  if (expiresOn) return dateColumn(expiresOn);
  if (product.freshDays === null) return null;
  return dateColumn(localDate(occurredAt, timezone), product.freshDays);
}
