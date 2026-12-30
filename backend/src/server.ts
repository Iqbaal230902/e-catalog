import { createApp } from './app.js';
import { parseEnv } from './env.js';
import { scheduleDaily } from './lib/daily.js';
import { createLogger } from './lib/logger.js';
import { createPrisma } from './lib/prisma.js';

const env = parseEnv(process.env);
const logger = createLogger(env.LOG_LEVEL);
const prisma = createPrisma(env.DATABASE_URL);

const app = createApp({
  prisma,
  logger,
  config: {
    jwtSecret: env.JWT_SECRET,
    minAppVersion: env.MIN_APP_VERSION,
    publicUrl: env.PUBLIC_URL,
    uploadDir: env.UPLOAD_DIR,
    trustProxy: env.TRUST_PROXY,
    rateLimits: { auth: 10, general: 120, unauthorized: 300 },
  },
});

const server = app.listen(env.PORT, (error) => {
  if (error) {
    logger.fatal({ err: error }, 'Server gagal dijalankan');
    process.exit(1);
  }
  logger.info({ port: env.PORT }, 'Server berjalan');
  scheduleDaily(prisma, logger);
});

for (const signal of ['SIGINT', 'SIGTERM'] as const) {
  process.once(signal, () => {
    logger.info({ signal }, 'Server berhenti');
    server.close(() => {
      void prisma.$disconnect().finally(() => process.exit(0));
    });
  });
}
