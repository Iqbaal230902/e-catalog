import { execFileSync } from 'node:child_process';
import type { TestProject } from 'vitest/node';
import { createPrisma } from '../../src/lib/prisma.js';
import { findViolations } from '../../src/modules/stock/invariants.js';

/**
 * Menyiapkan database tes sungguhan: terapkan migrasi, lalu kosongkan semua tabel.
 * Setelah semua tes selesai, invarian I1–I8 harus benar untuk seluruh data yang dihasilkan.
 */
export default async function setup(project: TestProject) {
  const url = project.config.env.TEST_DATABASE_URL as string;
  const database = new URL(url).pathname.slice(1);
  if (!database.endsWith('_test')) throw new Error(`Nama database tes harus diakhiri _test, bukan "${database}"`);

  execFileSync('npx', ['prisma', 'migrate', 'deploy'], {
    env: { ...process.env, DATABASE_URL: url },
    stdio: ['ignore', 'ignore', 'inherit'],
  });

  const prisma = createPrisma(url);
  try {
    const tables = await prisma.$queryRaw<{ name: string }[]>`
      SELECT TABLE_NAME AS name FROM information_schema.TABLES
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME <> '_prisma_migrations'`;
    await prisma.$transaction(async (tx) => {
      await tx.$executeRaw`SET FOREIGN_KEY_CHECKS = 0`;
      for (const { name } of tables) await tx.$executeRawUnsafe(`DELETE FROM \`${name}\``);
      await tx.$executeRaw`SET FOREIGN_KEY_CHECKS = 1`;
    });
  } finally {
    await prisma.$disconnect();
  }
  return async () => {
    const after = createPrisma(url);
    try {
      const violations = await findViolations(after);
      if (violations.length > 0) throw new Error(`Invarian rusak setelah tes: ${JSON.stringify(violations.slice(0, 10))}`);
    } finally {
      await after.$disconnect();
    }
  };
}
