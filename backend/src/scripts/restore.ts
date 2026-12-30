/**
 * Memulihkan backup: RESTORE_DATABASE_URL=... npm run db:restore -- <file.sql.gz>
 * Tujuannya harus disebut dan harus kosong atau berakhiran _test, supaya data warung tidak tertimpa.
 */
import { createReadStream } from 'node:fs';
import { pipeline } from 'node:stream/promises';
import { createGunzip } from 'node:zlib';
import { mysqlCli } from '../lib/mysql-cli.js';
import { createPrisma } from '../lib/prisma.js';
import { findViolations } from '../modules/stock/invariants.js';

const file = process.argv[2];
const url = process.env.RESTORE_DATABASE_URL;
if (!file || !url) throw new Error('Pakai: RESTORE_DATABASE_URL=mysql://... npm run db:restore -- <file.sql.gz>');

const prisma = createPrisma(url);
try {
  const [found] = await prisma.$queryRaw<{ tables: bigint }[]>`
    SELECT COUNT(*) AS tables FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE()`;
  const name = new URL(url).pathname.slice(1);
  if (Number(found?.tables) > 0 && !name.endsWith('_test')) {
    throw new Error(`Database "${name}" sudah berisi tabel. Pulihkan ke database kosong.`);
  }

  const { child, finished } = mysqlCli('mysql', url);
  await Promise.all([pipeline(createReadStream(file), createGunzip(), child.stdin), finished]);

  const [warung, products, transactions, customers, violations] = await Promise.all([
    prisma.warung.count(),
    prisma.product.count(),
    prisma.stockTransaction.count(),
    prisma.customer.count(),
    findViolations(prisma),
  ]);
  console.log(`Pulih ke "${name}":`, { warung, products, transactions, customers, violations: violations.length });
  if (violations.length > 0) process.exitCode = 1;
} finally {
  await prisma.$disconnect();
}
