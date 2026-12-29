import type { PrismaClient } from '../../../generated/prisma/client.js';

export interface Violation {
  rule: string;
  id: string;
}

/** Memeriksa invarian I1–I8 di schema.md bagian 5.1. Hasil kosong berarti semua benar. */
export async function findViolations(prisma: PrismaClient): Promise<Violation[]> {
  return prisma.$queryRaw<Violation[]>`
    SELECT 'I1' AS rule, p.id FROM Product p
      LEFT JOIN (SELECT productId, SUM(qtyChange) AS total FROM StockMovement GROUP BY productId) m ON m.productId = p.id
      WHERE p.stockQty <> COALESCE(m.total, 0)
    UNION ALL
    SELECT 'I2', b.id FROM StockBatch b
      LEFT JOIN (SELECT batchId, SUM(qtyChange) AS total FROM StockMovement GROUP BY batchId) m ON m.batchId = b.id
      WHERE b.qtyRemaining <> COALESCE(m.total, 0) OR b.qtyRemaining < 0 OR b.qtyRemaining > b.qtyInitial
    UNION ALL
    SELECT 'I3', p.id FROM Product p
      LEFT JOIN (SELECT productId, SUM(qtyRemaining) AS total FROM StockBatch GROUP BY productId) b ON b.productId = p.id
      WHERE COALESCE(b.total, 0) <> GREATEST(p.stockQty, 0)
    UNION ALL
    SELECT 'I4', t.id FROM StockTransaction t
      LEFT JOIN (
        SELECT transactionId, SUM(subtotal) AS amount, SUM(costTotal) AS cost FROM StockTransactionItem GROUP BY transactionId
      ) i ON i.transactionId = t.id
      WHERE t.totalCost <> COALESCE(i.cost, 0)
        OR (t.type NOT IN ('WASTE', 'ADJUSTMENT') AND t.totalAmount <> COALESCE(i.amount, 0))
    UNION ALL
    SELECT 'I5', i.id FROM StockTransactionItem i
      JOIN StockTransaction t ON t.id = i.transactionId AND t.status = 'VOIDED'
      JOIN StockMovement m ON m.itemId = i.id
      GROUP BY i.id HAVING SUM(m.qtyChange) <> 0
    UNION ALL
    SELECT 'I6', t.id FROM StockTransaction t
      WHERE t.type = 'SALE' AND t.paidAmount + t.debtAmount <> t.totalAmount
    UNION ALL
    SELECT 'I7', c.id FROM Customer c
      LEFT JOIN (SELECT customerId, SUM(amount) AS total FROM DebtEntry GROUP BY customerId) e ON e.customerId = c.id
      WHERE c.debtBalance <> COALESCE(e.total, 0)
    UNION ALL
    SELECT 'I8', t.id FROM StockTransaction t
      JOIN DebtEntry e ON e.transactionId = t.id
      WHERE t.status = 'VOIDED' GROUP BY t.id HAVING SUM(e.amount) <> 0
    UNION ALL
    SELECT 'I8', r.id FROM DebtRecord r
      JOIN DebtEntry e ON e.debtRecordId = r.id
      WHERE r.status = 'VOIDED' GROUP BY r.id HAVING SUM(e.amount) <> 0`;
}
