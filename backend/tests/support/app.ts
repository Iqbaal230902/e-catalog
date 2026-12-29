import { mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import request from 'supertest';
import { createApp, type AppConfig } from '../../src/app.js';
import { createLogger } from '../../src/lib/logger.js';
import { createPrisma } from '../../src/lib/prisma.js';

export const prisma = createPrisma(process.env.TEST_DATABASE_URL ?? '');

export const config: AppConfig = {
  jwtSecret: 'rahasia-khusus-tes-minimal-32-karakter',
  minAppVersion: '1.2.0',
  publicUrl: 'http://localhost:3000',
  uploadDir: mkdtempSync(join(tmpdir(), 'stokwarung-test-')),
  trustProxy: 0,
  rateLimits: { auth: 1000, general: 1000, unauthorized: 1000 },
};

export const buildApp = (overrides: Partial<AppConfig> = {}) =>
  createApp({ prisma, logger: createLogger('silent'), config: { ...config, ...overrides } });

type Method = 'get' | 'post' | 'patch' | 'put' | 'delete';

/** Request ke API dengan header wajib. */
export const call = (app: ReturnType<typeof buildApp>, method: Method, path: string, token?: string) => {
  const req = request(app)[method](`/api/v1${path}`).set('X-App-Version', '1.2.0');
  return token ? req.set('Authorization', `Bearer ${token}`) : req;
};
