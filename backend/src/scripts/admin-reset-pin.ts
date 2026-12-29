import { userInfo } from 'node:os';
import { parseDatabaseEnv } from '../env.js';
import { createLogger } from '../lib/logger.js';
import { createPrisma } from '../lib/prisma.js';
import { normalizePhone } from '../modules/auth/phone-pin.js';
import { resetOwnerPin } from '../modules/auth/service.js';

const phone = normalizePhone(process.argv[2] ?? '');
if (!phone) {
  console.error('Pemakaian: npm run admin:reset-pin -- <nomor HP pemilik>');
  process.exit(1);
}

const env = parseDatabaseEnv(process.env);
const prisma = createPrisma(env.DATABASE_URL);
try {
  const { userId, pin } = await resetOwnerPin(prisma, phone);
  // Jejak audit, tanpa PIN dan nomor HP. Waktu ditambahkan pino. Level tetap, supaya selalu tercatat.
  createLogger('info').info({ event: 'admin_reset_pin', admin: process.env.ADMIN_NAME ?? userInfo().username, userId }, 'PIN pemilik di-reset');
  console.log(`PIN sementara: ${pin}\nSampaikan lewat telepon ke nomor terdaftar. PIN ini tidak bisa ditampilkan lagi.`);
} catch (error) {
  console.error(error instanceof Error ? error.message : error);
  process.exitCode = 1;
} finally {
  await prisma.$disconnect();
}
