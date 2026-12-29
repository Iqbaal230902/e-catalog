import { parseDatabaseEnv } from '../env.js';
import { createLogger } from '../lib/logger.js';
import { createPrisma } from '../lib/prisma.js';
import { findViolations } from '../modules/stock/invariants.js';

const env = parseDatabaseEnv(process.env);
const logger = createLogger(env.LOG_LEVEL);
const prisma = createPrisma(env.DATABASE_URL);
try {
  const violations = await findViolations(prisma);
  if (violations.length > 0) {
    logger.error({ count: violations.length, violations: violations.slice(0, 100) }, 'Invarian stok atau kasbon rusak');
    process.exitCode = 1;
  } else {
    logger.info('Semua invarian stok dan kasbon benar');
  }
} finally {
  await prisma.$disconnect();
}
