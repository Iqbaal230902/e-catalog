import { existsSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import sharp from 'sharp';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createStaff, errorOf, registerOwner, type Account } from './support/accounts.js';
import { buildApp, call, config, prisma } from './support/app.js';
import { createProduct, kemasan, productOf, type ProductBody } from './support/products.js';

const app = buildApp();
let owner: Account;
let product: ProductBody;

beforeAll(async () => {
  owner = await registerOwner(app);
  product = await createProduct(app, owner, kemasan('Berfoto'));
});
afterAll(() => prisma.$disconnect());

const upload = (file: Buffer, filename = 'foto.jpg', token = owner.token, id = product.id) =>
  call(app, 'put', `/products/${id}/image`, token).attach('file', file, filename);
const canvas = (width: number, height: number) => sharp({ create: { width, height, channels: 3, background: '#1f6b45' } });
const pathOf = (url: string | null) => new URL(url ?? '').pathname;
const fileOf = (url: string | null) => join(config.uploadDir, pathOf(url).replace('/files/', ''));

describe('PUT /products/{id}/image', () => {
  it('mengubah ke WebP maks 800 px, memutar sesuai EXIF, dan membuang GPS', async () => {
    const photo = await canvas(1600, 1000)
      .withExif({ IFD0: { Make: 'HP' }, IFD3: { GPSLatitudeRef: 'S', GPSLatitude: '6/1 12/1 0/1' } })
      .withMetadata({ orientation: 6 })
      .jpeg()
      .toBuffer();
    expect((await sharp(photo).metadata()).exif).toBeDefined();

    const updated = productOf(await upload(photo).expect(200));
    expect(updated.imageUrl).toMatch(/^http:\/\/localhost:3000\/files\/[0-9a-f-]{36}\.webp$/);
    const res = await request(app).get(pathOf(updated.imageUrl)).responseType('blob').expect(200);
    expect(res.headers['content-type']).toBe('image/webp');
    expect(res.headers['cache-control']).toContain('immutable');
    const meta = await sharp(res.body as Buffer).metadata();
    expect(meta).toMatchObject({ format: 'webp', width: 500, height: 800 });
    expect(meta.exif).toBeUndefined();
  });

  it('gambar kecil tidak diperbesar', async () => {
    const updated = productOf(await upload(await canvas(100, 50).png().toBuffer(), 'a.png').expect(200));
    expect(await sharp(fileOf(updated.imageUrl)).metadata()).toMatchObject({ width: 100, height: 50 });
  });

  it('mengganti dan menghapus foto ikut menghapus file lama', async () => {
    const first = productOf(await upload(await canvas(10, 10).png().toBuffer()).expect(200)).imageUrl;
    const second = productOf(await upload(await canvas(10, 10).webp().toBuffer()).expect(200)).imageUrl;
    expect(second).not.toBe(first);
    expect(existsSync(fileOf(first))).toBe(false);
    expect(existsSync(fileOf(second))).toBe(true);

    const removed = await call(app, 'delete', `/products/${product.id}/image`, owner.token).expect(200);
    expect(productOf(removed).imageUrl).toBeNull();
    expect(existsSync(fileOf(second))).toBe(false);
  });

  it('memeriksa isi file, bukan ekstensinya', async () => {
    const svg = Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"/>');
    const broken = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.from('bukan gambar')]);
    const gif = await canvas(10, 10).gif().toBuffer();
    const before = existsSync(config.uploadDir) ? readdirSync(config.uploadDir).length : 0;
    for (const file of [svg, broken, gif]) {
      expect(errorOf(await upload(file, 'foto.jpg').expect(415)).code).toBe('UNSUPPORTED_FILE');
    }
    expect(existsSync(config.uploadDir) ? readdirSync(config.uploadDir).length : 0).toBe(before);
  });

  it('lebih dari 2 MB → FILE_TOO_LARGE; tanpa file → VALIDATION_ERROR', async () => {
    expect(errorOf(await upload(Buffer.alloc(2 * 1024 * 1024 + 1)).expect(413)).code).toBe('FILE_TOO_LARGE');
    const empty = await call(app, 'put', `/products/${product.id}/image`, owner.token).expect(400);
    expect(errorOf(empty).code).toBe('VALIDATION_ERROR');
    const wrongField = await call(app, 'put', `/products/${product.id}/image`, owner.token)
      .attach('gambar', await canvas(10, 10).png().toBuffer(), 'a.png')
      .expect(400);
    expect(errorOf(wrongField).code).toBe('VALIDATION_ERROR');
  });

  it('STAFF ditolak, dan E20: warung lain → 404', async () => {
    const image = await canvas(10, 10).png().toBuffer();
    const staff = await createStaff(app, owner.warungId);
    const stranger = await registerOwner(app);
    await upload(image, 'a.png', staff.token).expect(403);
    await upload(image, 'a.png', stranger.token).expect(404);
    await call(app, 'delete', `/products/${product.id}/image`, staff.token).expect(403);
    await call(app, 'delete', `/products/${product.id}/image`, stranger.token).expect(404);
  });
});

describe('GET /files', () => {
  it('file yang tidak ada dan keluar folder → 404', async () => {
    await request(app).get('/files/tidak-ada.webp').expect(404);
    await request(app).get('/files/..%2f..%2fpackage.json').expect((res) => {
      expect([400, 403, 404]).toContain(res.status);
    });
  });
});
