/**
 * Uji beban sesuai docs/prd-backend.md bagian 11: npm run test:load
 * Mengisi TEST_DATABASE_URL dengan 5.000 barang dan 100.000 penjualan, mengukur, lalu mengosongkannya.
 */
import { randomUUID } from 'node:crypto';
import setup from '../support/global-setup.js';
import type { TestProject } from 'vitest/node';

const PRODUCTS = 5_000;
const SALES = 100_000;
const DAYS = 100;
const LIMITS = { sale: 500, report: 1_000 };

const url = process.env.TEST_DATABASE_URL;
if (!url) throw new Error('TEST_DATABASE_URL belum diisi');
await setup({ config: { env: { TEST_DATABASE_URL: url } } } as unknown as TestProject);

const { buildApp, call, config, prisma } = await import('../support/app.js');
const { registerOwner } = await import('../support/accounts.js');
const { findViolations } = await import('../../src/modules/stock/invariants.js');

const app = buildApp({ rateLimits: { ...config.rateLimits, general: 100_000 } });
const server = app.listen(0);

// Id buatan tetap berbentuk UUID: a barang, b batch, c satuan, d stok awal, e penjualan, f dan 1x baris.
async function fill(warungId: string, userId: string) {
  await prisma.$transaction(
    async (tx) => {
      await tx.$executeRaw`SET SESSION cte_max_recursion_depth = 200000`;
      await tx.$executeRaw`
        CREATE TEMPORARY TABLE n (i INT PRIMARY KEY)
        WITH RECURSIVE seq (i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM seq WHERE i < ${SALES - 1}) SELECT i FROM seq`;
      await tx.$executeRaw`
        INSERT INTO Product (id, warungId, name, kind, minStock, stockQty, avgCost, updatedAt)
        SELECT CONCAT('0000000a-0000-4000-8000-', LPAD(i, 12, '0')), ${warungId}, CONCAT('Barang ', i), 'PACKAGED', 5, 100000, 1000, NOW(3)
        FROM n WHERE i < ${PRODUCTS}`;
      await tx.$executeRaw`
        INSERT INTO ProductUnit (id, warungId, productId, name, factor, isBase, sellPrice, updatedAt)
        SELECT CONCAT('0000000c-0000-4000-8000-', LPAD(i, 12, '0')), ${warungId}, CONCAT('0000000a-0000-4000-8000-', LPAD(i, 12, '0')), 'pcs', 1, TRUE, 1500, NOW(3)
        FROM n WHERE i < ${PRODUCTS}`;
      await tx.$executeRaw`
        INSERT INTO StockBatch (id, productId, qtyInitial, qtyRemaining, receivedAt)
        SELECT CONCAT('0000000b-0000-4000-8000-', LPAD(i, 12, '0')), CONCAT('0000000a-0000-4000-8000-', LPAD(i, 12, '0')), 100000, 100000, NOW(3) - INTERVAL ${DAYS} DAY
        FROM n WHERE i < ${PRODUCTS}`;
      // Stok awal, satu transaksi per barang.
      await tx.$executeRaw`
        INSERT INTO StockTransaction (id, warungId, type, clientRef, payloadHash, occurredAt, totalAmount, totalCost, createdById)
        SELECT CONCAT('0000000d-0000-4000-8000-', LPAD(i, 12, '0')), ${warungId}, 'OPENING', UUID(), '', NOW(3) - INTERVAL ${DAYS} DAY, 100000000, 100000000, ${userId}
        FROM n WHERE i < ${PRODUCTS}`;
      // Penjualan tersebar merata, dua barang per transaksi.
      await tx.$executeRaw`
        INSERT INTO StockTransaction (id, warungId, type, clientRef, payloadHash, occurredAt, totalAmount, totalCost, paidAmount, createdById)
        SELECT CONCAT('0000000e-0000-4000-8000-', LPAD(i, 12, '0')), ${warungId}, 'SALE', UUID(), '',
          NOW(3) - INTERVAL FLOOR(i * ${DAYS * 1440} / ${SALES}) MINUTE, 3000, 2000, 3000, ${userId}
        FROM n`;
      await tx.$executeRaw`
        INSERT INTO StockTransactionItem
          (id, transactionId, productId, productUnitId, productName, unitName, factor, qty, qtyBase, listPrice, unitPrice, subtotal, costPerBase, costTotal, avgCostBefore)
        SELECT CONCAT('0000000f-0000-4000-8000-', LPAD(i, 12, '0')), CONCAT('0000000d-0000-4000-8000-', LPAD(i, 12, '0')), CONCAT('0000000a-0000-4000-8000-', LPAD(i, 12, '0')), CONCAT('0000000c-0000-4000-8000-', LPAD(i, 12, '0')),
          CONCAT('Barang ', i), 'pcs', 1, 100000, 100000, 0, 1000, 100000000, 1000, 100000000, 0
        FROM n WHERE i < ${PRODUCTS}`;
      for (const part of [0, 1]) {
        await tx.$executeRaw`
          INSERT INTO StockTransactionItem
            (id, transactionId, productId, productUnitId, productName, unitName, factor, qty, qtyBase, listPrice, unitPrice, subtotal, costPerBase, costTotal, avgCostBefore)
          SELECT CONCAT(${`0000001${String(part)}-0000-4000-8000-`}, LPAD(i, 12, '0')), CONCAT('0000000e-0000-4000-8000-', LPAD(i, 12, '0')),
            CONCAT('0000000a-0000-4000-8000-', LPAD((i * 7 + ${part}) % ${PRODUCTS}, 12, '0')), CONCAT('0000000c-0000-4000-8000-', LPAD((i * 7 + ${part}) % ${PRODUCTS}, 12, '0')),
            CONCAT('Barang ', (i * 7 + ${part}) % ${PRODUCTS}), 'pcs', 1, 1, 1, 1500, 1500, 1500, 1000, 1000, 1000
          FROM n`;
      }
      await tx.$executeRaw`
        INSERT INTO StockMovement (productId, itemId, batchId, qtyChange, balanceAfter)
        SELECT i.productId, i.id, CONCAT('0000000b', SUBSTRING(i.productId, 9)), IF(t.type = 'SALE', -i.qtyBase, i.qtyBase), 0
        FROM StockTransactionItem i JOIN StockTransaction t ON t.id = i.transactionId`;
      await tx.$executeRaw`
        UPDATE Product p JOIN (SELECT productId, SUM(qtyChange) AS total FROM StockMovement GROUP BY productId) m ON m.productId = p.id
        SET p.stockQty = m.total`;
      await tx.$executeRaw`UPDATE StockBatch b JOIN Product p ON p.id = b.productId SET b.qtyRemaining = p.stockQty`;
    },
    { timeout: 120_000 },
  );
  await prisma.$queryRaw`ANALYZE TABLE Product, StockTransaction, StockTransactionItem, StockMovement`;
}

const p95 = (times: number[]) => times.sort((a, b) => a - b)[Math.ceil(times.length * 0.95) - 1] ?? 0;

async function measure(name: string, limit: number, count: number, parallel: number, run: (i: number) => Promise<unknown>) {
  const times: number[] = [];
  let next = 0;
  await Promise.all(
    Array.from({ length: parallel }, async () => {
      while (next < count) {
        const i = next++;
        const start = performance.now();
        await run(i);
        times.push(performance.now() - start);
      }
    }),
  );
  const result = p95(times);
  console.log(`${result <= limit ? 'LOLOS' : 'GAGAL'}  ${name}: p95 ${result.toFixed(0)} ms (batas ${limit} ms, ${count} kali, ${parallel} bersamaan)`);
  if (result > limit) process.exitCode = 1;
}

try {
  const owner = await registerOwner(app);
  const started = performance.now();
  await fill(owner.warungId, owner.userId);
  console.log(`Data siap dalam ${((performance.now() - started) / 1000).toFixed(0)} detik`);

  const sale = (i: number) =>
    call(app, 'post', '/transactions/sales', owner.token)
      .send({
        clientRef: randomUUID(),
        occurredAt: new Date().toISOString(),
        items: Array.from({ length: 10 }, (_, k) => {
          const id = String((i * 13 + k * 31) % PRODUCTS).padStart(12, '0');
          return { productId: `0000000a-0000-4000-8000-${id}`, productUnitId: `0000000c-0000-4000-8000-${id}`, priceMode: 'QTY', qty: '1', unitPrice: 1500 };
        }),
      })
      .expect(201);
  await measure('Penjualan 10 barang', LIMITS.sale, 100, 1, sale);
  await measure('Penjualan 10 barang', LIMITS.sale, 200, 5, sale);

  const to = new Date(Date.now() - 86_400_000).toISOString().slice(0, 10);
  const from = new Date(Date.now() - 31 * 86_400_000).toISOString().slice(0, 10);
  for (const [name, path] of [
    ['Laporan ringkas 31 hari', `/reports/summary?from=${from}&to=${to}`],
    ['Laporan barang 31 hari', `/reports/products?from=${from}&to=${to}&sort=profit`],
    ['Beranda', '/dashboard'],
    ['Daftar belanja', '/restock-suggestions'],
    ['Riwayat', '/transactions?limit=50'],
    ['Daftar barang', '/products?limit=200'],
  ] as const) {
    await measure(name, LIMITS.report, 15, 1, () => call(app, 'get', path, owner.token).expect(200));
  }
  const violations = await findViolations(prisma);
  console.log(violations.length === 0 ? 'LOLOS  Invarian I1–I8' : `GAGAL  ${violations.length} invarian rusak`);
  if (violations.length > 0) process.exitCode = 1;
} finally {
  server.close();
  await prisma.$transaction(async (tx) => {
    await tx.$executeRaw`SET FOREIGN_KEY_CHECKS = 0`;
    for (const table of ['StockMovement', 'StockTransactionItem', 'StockTransaction', 'StockBatch', 'ProductUnit', 'Product']) {
      await tx.$executeRawUnsafe(`TRUNCATE TABLE \`${table}\``);
    }
    await tx.$executeRaw`SET FOREIGN_KEY_CHECKS = 1`;
  });
  await prisma.$disconnect();
}
