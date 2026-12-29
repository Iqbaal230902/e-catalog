import { randomUUID } from 'node:crypto';
import express, { type Express } from 'express';
import helmet from 'helmet';
import type { Logger } from 'pino';
import { pinoHttp } from 'pino-http';
import type { PrismaClient } from '../generated/prisma/client.js';
import { requireAppVersion } from './middleware/app-version.js';
import { errorHandler, notFoundHandler } from './middleware/error-handler.js';
import { healthRoutes } from './modules/health/routes.js';

export interface AppConfig {
  jwtSecret: string;
  minAppVersion: string;
  publicUrl: string;
  uploadDir: string;
  trustProxy: number;
  /** Permintaan per menit: masuk dan daftar per IP, sisanya per pengguna. */
  rateLimits: { auth: number; general: number };
}

export interface AppDeps {
  prisma: PrismaClient;
  logger: Logger;
  config: AppConfig;
}

export function createApp({ logger, config }: AppDeps): Express {
  const app = express();
  app.set('trust proxy', config.trustProxy);

  app.use(
    pinoHttp({
      logger,
      genReqId: (_req, res) => {
        const id = randomUUID();
        res.setHeader('X-Request-Id', id);
        return id;
      },
      // Hanya yang perlu. Header, query, dan body bisa berisi token atau data pelanggan.
      serializers: {
        req: (req: { id: string; method: string; url: string }) => ({
          id: req.id,
          method: req.method,
          path: req.url.split('?')[0],
        }),
        res: (res: { statusCode: number }) => ({ statusCode: res.statusCode }),
      },
      customProps: (_req, res) => {
        const locals = (res as express.Response).locals as { userId?: string; warungId?: string; errorCode?: string };
        return { userId: locals.userId, warungId: locals.warungId, errorCode: locals.errorCode };
      },
    }),
  );
  app.use(helmet());

  const api = express.Router();
  api.use('/health', healthRoutes);
  api.use(requireAppVersion(config.minAppVersion));
  api.use(express.json({ limit: '256kb' }));

  app.use('/api/v1', api);
  app.use(notFoundHandler);
  app.use(errorHandler);
  return app;
}
