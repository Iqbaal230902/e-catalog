import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { createApp } from '../src/app.js';
import { createLogger } from '../src/lib/logger.js';

const app = createApp({ logger: createLogger('silent') });

describe('GET /api/v1/health', () => {
  it('membalas ok dan X-Request-Id', async () => {
    const res = await request(app).get('/api/v1/health').expect(200);
    expect(res.body).toEqual({ data: { status: 'ok' } });
    expect(res.headers['x-request-id']).toMatch(/^[0-9a-f-]{36}$/);
  });
});

describe('bentuk error', () => {
  it('rute tidak dikenal menjadi NOT_FOUND', async () => {
    const res = await request(app).get('/api/v1/tidak-ada').expect(404);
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
    const res = await request(app)
      .post('/api/v1/health')
      .set('Content-Type', 'application/json')
      .send('{"rusak"')
      .expect(400);
    expect(res.body).toMatchObject({ error: { code: 'VALIDATION_ERROR' } });
  });
});
