import type { Logger } from 'pino';
import type { PrismaClient } from '../../generated/prisma/client.js';
import { findViolations } from '../modules/stock/invariants.js';

const DAY_MS = 86_400_000;

/** Pekerjaan harian: buang token lama dan periksa invarian stok serta kasbon. */
export async function runDaily(prisma: PrismaClient, logger: Logger): Promise<void> {
  try {
    const { count } = await prisma.refreshToken.deleteMany({ where: { expiresAt: { lt: new Date(Date.now() - 7 * DAY_MS) } } });
    const violations = await findViolations(prisma);
    if (violations.length > 0) logger.error({ violations: violations.slice(0, 20), total: violations.length }, 'Invarian rusak');
    logger.info({ deletedTokens: count, violations: violations.length }, 'Pekerjaan harian selesai');
  } catch (error) {
    logger.error({ err: error }, 'Pekerjaan harian gagal');
  }
}

export function scheduleDaily(prisma: PrismaClient, logger: Logger): void {
  void runDaily(prisma, logger);
  setInterval(() => void runDaily(prisma, logger), DAY_MS).unref();
}
