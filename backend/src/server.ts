import { createApp } from './app.js';
import { parseEnv } from './env.js';
import { createLogger } from './lib/logger.js';

const env = parseEnv(process.env);
const logger = createLogger(env.LOG_LEVEL);

const server = createApp({ logger }).listen(env.PORT, (error) => {
  if (error) {
    logger.fatal({ err: error }, 'Server gagal dijalankan');
    process.exit(1);
  }
  logger.info({ port: env.PORT }, 'Server berjalan');
});

for (const signal of ['SIGINT', 'SIGTERM'] as const) {
  process.once(signal, () => {
    logger.info({ signal }, 'Server berhenti');
    server.close(() => process.exit(0));
  });
}
