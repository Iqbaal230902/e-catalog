import request from 'supertest';
import { afterAll, describe, expect, it } from 'vitest';
import { createApp } from '../src/app.js';
import { createLogger } from '../src/lib/logger.js';
import { createPrisma } from '../src/lib/prisma.js';
import { buildApp, call, config, prisma } from './support/app.js';

const app = buildApp();
afterAll(() => prisma.$disconnect());

describe('GET /health', () => {
  it('membalas ok dan X-Request-Id tanpa header wajib', async () => {
    const res = await request(app).get('/api/v1/health').expect(200);
    expect(res.body).toEqual({ data: { status: 'ok' } });
    expect(res.headers['x-request-id']).toMatch(/^[0-9a-f-]{36}$/);
  });
});

describe('X-App-Version', () => {
  it.each(['', '1.2', 'abc', '1.2.0-beta'])('"%s" ditolak', async (version) => {
    const res = await request(app).get('/api/v1/apa-saja').set('X-App-Version', version).expect(400);
    expect(res.body).toMatchObject({ error: { code: 'VALIDATION_ERROR' } });
  });

  it.each([
    ['1.1.9', 426],
    ['0.9.9', 426],
    ['1.2.0', 401],
    ['1.10.0', 401],
    ['2.0.0', 401],
  ])('%s dengan minimum 1.2.0 → %i', async (version, status) => {
    await request(app).get('/api/v1/apa-saja').set('X-App-Version', version).expect(status);
  });
});

describe('bentuk error', () => {
  it('rute tidak dikenal menjadi NOT_FOUND', async () => {
    const res = await request(app).get('/tidak-ada').expect(404);
    expect(res.body).toEqual({
      error: {
        code: 'NOT_FOUND',
        message: 'Data tidak ditemukan',
        details: {},
        requestId: res.headers['x-request-id'],
      },
    });
  });

  it('JSON rusak menjadi VALIDATION_ERROR', async () => {
    const res = await call(app, 'post', '/tidak-ada').set('Content-Type', 'application/json').send('{"rusak"').expect(400);
    expect(res.body).toMatchObject({ error: { code: 'VALIDATION_ERROR' } });
  });
});

describe('database mati', () => {
  it('membalas SERVICE_UNAVAILABLE', async () => {
    const down = createPrisma('mysql://a:b@127.0.0.1:1/x?acquireTimeout=300');
    const broken = createApp({ prisma: down, logger: createLogger('silent'), config });
    const res = await call(broken, 'post', '/auth/login').send({ phone: '081234567890', pin: '482913' }).expect(503);
    expect(res.body).toMatchObject({ error: { code: 'SERVICE_UNAVAILABLE' } });
  });
});
