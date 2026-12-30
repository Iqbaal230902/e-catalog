import { randomUUID } from 'node:crypto';
import express, { type Express } from 'express';
import helmet from 'helmet';
import type { Logger } from 'pino';
import { pinoHttp } from 'pino-http';
import type { PrismaClient } from '../generated/prisma/client.js';
import { requireAppVersion } from './middleware/app-version.js';
import { byUser, requireAuth, requirePinChanged } from './middleware/auth.js';
import { errorHandler, notFoundHandler } from './middleware/error-handler.js';
import { limitPerMinute, limitUnauthorizedPerMinute } from './middleware/rate-limit.js';
import { authRoutes, meRoutes } from './modules/auth/routes.js';
import { AuthService } from './modules/auth/service.js';
import { AccessTokens } from './modules/auth/tokens.js';
import { categoryRoutes } from './modules/categories/routes.js';
import { CategoryService } from './modules/categories/service.js';
import { LocalFileStorage } from './modules/files/storage.js';
import { customerRoutes, debtRecordRoutes } from './modules/customers/routes.js';
import { CustomerService } from './modules/customers/service.js';
import { DebtService } from './modules/debts/service.js';
import { healthRoutes } from './modules/health/routes.js';
import { opnameRoutes } from './modules/opnames/routes.js';
import { OpnameService } from './modules/opnames/service.js';
import { PriceService, priceRoutes } from './modules/products/prices.js';
import { productRoutes } from './modules/products/routes.js';
import { ProductService } from './modules/products/service.js';
import { reportRoutes } from './modules/reports/routes.js';
import { ReportService } from './modules/reports/service.js';
import { SupplierService, supplierRoutes } from './modules/suppliers/index.js';
import { transactionRoutes } from './modules/transactions/routes.js';
import { TransactionService } from './modules/transactions/service.js';
import { staffRoutes, WarungService, warungRoutes } from './modules/warung/index.js';

export interface AppConfig {
  jwtSecret: string;
  minAppVersion: string;
  publicUrl: string;
  uploadDir: string;
  trustProxy: number;
  /** Permintaan per menit: masuk dan daftar per IP, sisanya per pengguna. `unauthorized`: respons 401 per IP. */
  rateLimits: { auth: number; general: number; unauthorized: number };
}

export interface AppDeps {
  prisma: PrismaClient;
  logger: Logger;
  config: AppConfig;
}

export function createApp({ prisma, logger, config }: AppDeps): Express {
  const auth = new AuthService(prisma, new AccessTokens(config.jwtSecret));
  const { rateLimits } = config;
  const signedIn = [limitUnauthorizedPerMinute(rateLimits.unauthorized), requireAuth(auth), limitPerMinute(rateLimits.general, byUser)];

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
  api.use(
    '/auth',
    authRoutes(auth, {
      authLimit: limitPerMinute(rateLimits.auth),
      publicLimit: limitPerMinute(rateLimits.general),
      signedIn,
    }),
  );
  api.use(signedIn);
  api.use('/me', meRoutes(auth));
  api.use(requirePinChanged);
  api.use('/categories', categoryRoutes(new CategoryService(prisma)));
  api.use('/products', productRoutes(new ProductService(prisma, new LocalFileStorage(config.uploadDir), config.publicUrl)));
  api.use('/prices', priceRoutes(new PriceService(prisma)));
  api.use('/transactions', transactionRoutes(new TransactionService(prisma)));
  const debts = new DebtService(prisma);
  api.use('/customers', customerRoutes(new CustomerService(prisma), debts));
  api.use('/debt-records', debtRecordRoutes(debts));
  api.use('/suppliers', supplierRoutes(new SupplierService(prisma)));
  const warung = new WarungService(prisma);
  api.use('/warung', warungRoutes(warung));
  api.use('/staff', staffRoutes(warung));
  api.use('/opnames', opnameRoutes(new OpnameService(prisma)));
  api.use(reportRoutes(new ReportService(prisma)));

  app.use('/api/v1', api);
  // Nama file acak dan tidak pernah dipakai ulang, jadi aman disimpan di cache selamanya.
  app.use('/files', express.static(config.uploadDir, { index: false, dotfiles: 'ignore', immutable: true, maxAge: '1y' }));
  app.use(notFoundHandler);
  app.use(errorHandler);
  return app;
}
