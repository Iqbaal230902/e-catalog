import { randomUUID } from 'node:crypto';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { localDate } from '../src/lib/time.js';
import { findViolations } from '../src/modules/stock/invariants.js';
import { createStaff, errorOf, registerOwner, type Account } from './support/accounts.js';
import { buildApp, call, prisma } from './support/app.js';
import { cabai, createProduct, kemasan, productOf, type ProductBody } from './support/products.js';

const app = buildApp();
let owner: Account;
let staff: Account;
let stranger: Account;

beforeAll(async () => {
  owner = await registerOwner(app);
  staff = await createStaff(app, owner.warungId);
  stranger = await registerOwner(app);
});
afterAll(async () => {
  expect(await findViolations(prisma)).toEqual([]);
  await prisma.$disconnect();
});

const post = (body: object, token = owner.token) => call(app, 'post', '/products', token).send(body);
const patch = (id: string, body: object, token = owner.token) => call(app, 'patch', `/products/${id}`, token).send(body);
const fieldsOf = (res: { body: unknown }) => errorOf(res).details.fields as Record<string, string>;
const inDays = (days: number, timeZone = 'Asia/Jakarta') => localDate(new Date(Date.now() + days * 86_400_000), timeZone);

describe('POST /products', () => {
  it('membuat barang, satuan, riwayat harga, dan stok awal sekaligus', async () => {
    const category = await prisma.category.findFirstOrThrow({ where: { warungId: owner.warungId } });
    const res = await post(
      cabai('Cabai  Rawit ', { categoryId: category.id, opening: { qty: '2.5', totalCost: 112500, expiresOn: null } }),
    ).expect(201);
    const anyString = expect.any(String) as string;
    expect(res.body).toEqual({
      data: {
        id: anyString,
        name: 'Cabai Rawit',
        kind: 'FRESH',
        categoryId: category.id,
        freshDays: 4,
        minStock: '1.000',
        stockQty: '2.500',
        stockStatus: 'OK',
        nearestExpiry: inDays(4),
        avgCost: '45000.0000',
        imageUrl: null,
        archived: false,
        updatedAt: anyString,
        units: [
          { id: anyString, name: 'kg', factor: '1.0000', isBase: true, sellPrice: 60000, barcode: null, archived: false },
          { id: anyString, name: 'ons', factor: '0.1000', isBase: false, sellPrice: 6500, barcode: null, archived: false },
        ],
      },
    });

    const product = productOf(res);
    const transaction = await prisma.stockTransaction.findFirstOrThrow({
      where: { items: { some: { productId: product.id } } },
      include: { items: { include: { movements: true } } },
    });
    expect(transaction).toMatchObject({ type: 'OPENING', totalAmount: 112500, totalCost: 112500, createdById: owner.userId });
    expect(transaction.items[0]?.movements).toHaveLength(1);
    const prices = await prisma.priceHistory.findMany({ where: { productUnit: { productId: product.id } } });
    expect(prices.map((p) => [p.oldPrice, p.newPrice]).sort()).toEqual([[null, 60000], [null, 6500]].sort());
  });

  it('tanpa stok awal: stok 0 dan tidak ada transaksi', async () => {
    const product = await createProduct(app, owner, kemasan('Tanpa Stok'));
    expect(product).toMatchObject({ stockQty: '0.000', stockStatus: 'OUT', avgCost: '0.0000', nearestExpiry: null });
    expect(await prisma.stockTransactionItem.count({ where: { productId: product.id } })).toBe(0);
  });

  it('modal rata-rata dibulatkan 4 desimal; barang gratis bermodal 0', async () => {
    const dus = await createProduct(app, owner, kemasan('Bagi Tiga', { opening: { qty: '3', totalCost: 10000 } }));
    expect(dus.avgCost).toBe('3333.3333');
    const gratis = await createProduct(app, owner, kemasan('Bonus', { opening: { qty: '3', totalCost: 0 } }));
    expect(gratis.avgCost).toBe('0.0000');
  });

  it('kedaluwarsa memakai tanggal lokal warung, atau tanggal yang diisi', async () => {
    const papua = await registerOwner(app, 'Asia/Jayapura');
    const fresh = await createProduct(app, papua, cabai('Sawi', { opening: { qty: '1', totalCost: 1 } }));
    expect(fresh.nearestExpiry).toBe(inDays(4, 'Asia/Jayapura'));
    const susu = await createProduct(
      app,
      papua,
      kemasan('Susu', { opening: { qty: '1', totalCost: 1, expiresOn: '2027-03-01' } }),
    );
    expect(susu.nearestExpiry).toBe('2027-03-01');
  });

  it('status stok: habis, menipis tepat di batas, cukup', async () => {
    const make = (name: string, qty: string) =>
      createProduct(app, owner, kemasan(name, { minStock: '5', opening: { qty, totalCost: 100 } }));
    expect((await make('Tepat Batas', '5')).stockStatus).toBe('LOW');
    expect((await make('Di Atas Batas', '5.001')).stockStatus).toBe('OK');
  });

  it.each([
    ['qty sebagai angka', cabai('X1', { opening: { qty: 2.5, totalCost: 1 } }), 'opening.qty'],
    ['qty 4 desimal', cabai('X2', { opening: { qty: '2.5555', totalCost: 1 } }), 'opening.qty'],
    ['qty 0', cabai('X3', { opening: { qty: '0', totalCost: 1 } }), 'opening.qty'],
    ['qty minus', cabai('X4', { opening: { qty: '-1', totalCost: 1 } }), 'opening.qty'],
    ['tanpa total modal', cabai('X5', { opening: { qty: '1' } }), 'opening.totalCost'],
    ['modal per satuan melebihi batas', cabai('X6', { opening: { qty: '0.001', totalCost: 2_000_000_000 } }), 'opening.totalCost'],
    ['segar tanpa masa segar', cabai('X7', { freshDays: null }), 'freshDays'],
    ['masa segar 61', cabai('X8', { freshDays: 61 }), 'freshDays'],
    ['kemasan dengan masa segar', kemasan('X9', { freshDays: 3 }), 'freshDays'],
    ['faktor 0', cabai('X10', { units: [{ name: 'ons', factor: '0', sellPrice: 1 }] }), 'units.0.factor'],
    ['harga pecahan', kemasan('X11', { baseUnit: { name: 'pcs', sellPrice: 10.5 } }), 'baseUnit.sellPrice'],
    ['harga terlalu besar', kemasan('X12', { baseUnit: { name: 'pcs', sellPrice: 100_000_001 } }), 'baseUnit.sellPrice'],
    ['satuan kembar', cabai('X13', { units: [{ name: 'KG', factor: '2', sellPrice: 1 }] }), 'units.0.name'],
    ['barcode aneh', kemasan('X14', { baseUnit: { name: 'pcs', sellPrice: 1, barcode: 'a-b c' } }), 'baseUnit.barcode'],
    ['nama 1 huruf', kemasan('X'), 'name'],
    ['field asing', kemasan('X15', { stockQty: '5' }), 'stockQty'],
  ])('ditolak: %s', async (_label, body, field) => {
    const res = await post(body).expect(400);
    expect(errorOf(res).code).toBe('VALIDATION_ERROR');
    expect(Object.keys(fieldsOf(res))).toContain(field);
  });

  it('lebih dari 10 satuan ditolak', async () => {
    const units = Array.from({ length: 10 }, (_, i) => ({ name: `s${i}`, factor: '2', sellPrice: 1 }));
    expect(fieldsOf(await post(kemasan('Banyak Satuan', { units })).expect(400))).toHaveProperty('units');
  });

  it('barcode kosong menjadi null', async () => {
    const product = await createProduct(app, owner, kemasan('Barcode Kosong', { baseUnit: { name: 'pcs', sellPrice: 1, barcode: ' ' } }));
    expect(product.units[0]?.barcode).toBeNull();
  });

  it('nama ganda → DUPLICATE_PRODUCT berisi barang lama, tanpa sisa data', async () => {
    const first = await createProduct(app, owner, kemasan('Indomie Goreng'));
    await prisma.product.update({ where: { id: first.id }, data: { archivedAt: new Date() } });
    const before = await prisma.productUnit.count({ where: { warungId: owner.warungId } });
    const res = await post(kemasan('indomie goreng', { opening: { qty: '1', totalCost: 1 } })).expect(409);
    expect(errorOf(res)).toMatchObject({
      code: 'DUPLICATE_PRODUCT',
      details: { productId: first.id, productName: 'Indomie Goreng', archived: true },
    });
    expect(await prisma.productUnit.count({ where: { warungId: owner.warungId } })).toBe(before);
  });

  it('barcode ganda lintas satuan → DUPLICATE_BARCODE; warung lain boleh memakainya', async () => {
    const units = [{ name: 'dus', factor: '40', sellPrice: 1, barcode: '8991234567890' }];
    const first = await createProduct(app, owner, kemasan('Pemilik Barcode', { units }));
    const body = kemasan('Peminjam', { baseUnit: { name: 'pcs', sellPrice: 1, barcode: '8991234567890' } });
    const res = await post(body).expect(409);
    expect(errorOf(res)).toMatchObject({ code: 'DUPLICATE_BARCODE', details: { productId: first.id, archived: false } });
    await post(body, stranger.token).expect(201);
  });

  it('barang sama dibuat bersamaan: satu berhasil, sisanya DUPLICATE_PRODUCT', async () => {
    const results = await Promise.all(
      Array.from({ length: 5 }, () => post(cabai('Balapan', { opening: { qty: '1', totalCost: 1000 } }))),
    );
    expect(results.map((r) => r.status).sort()).toEqual([201, 409, 409, 409, 409]);
    expect(results.filter((r) => r.status === 409).map((r) => errorOf(r).code)).toEqual(Array(4).fill('DUPLICATE_PRODUCT'));
  });

  it('melewati 5.000 barang aktif ditolak', async () => {
    const big = await registerOwner(app);
    await prisma.product.createMany({
      data: Array.from({ length: 5000 }, (_, i) => ({ warungId: big.warungId, name: `Barang ${i}`, kind: 'PACKAGED' as const })),
    });
    expect(errorOf(await post(kemasan('Ke-5001'), big.token).expect(400)).code).toBe('VALIDATION_ERROR');
  });
});

describe('PATCH /products/{id}', () => {
  it('mengubah sebagian field tanpa menyentuh stok', async () => {
    const product = await createProduct(app, owner, cabai('Tomat', { opening: { qty: '2', totalCost: 20000 } }));
    const res = await patch(product.id, { name: 'Tomat Merah', minStock: '3', freshDays: 6 }).expect(200);
    expect(productOf(res)).toMatchObject({
      name: 'Tomat Merah',
      minStock: '3.000',
      stockQty: '2.000',
      stockStatus: 'LOW',
      nearestExpiry: product.nearestExpiry,
    });
  });

  it('menolak kind, stok, dan masa segar yang tidak sesuai jenis', async () => {
    const product = await createProduct(app, owner, kemasan('Sabun'));
    expect(fieldsOf(await patch(product.id, { kind: 'FRESH', stockQty: '9' }).expect(400))).toEqual({
      kind: 'Field tidak dikenal',
      stockQty: 'Field tidak dikenal',
    });
    expect(fieldsOf(await patch(product.id, { freshDays: 3 }).expect(400))).toHaveProperty('freshDays');
  });

  it('nama milik barang lain → DUPLICATE_PRODUCT; ganti huruf besar namanya sendiri boleh', async () => {
    const a = await createProduct(app, owner, kemasan('Kopi A'));
    const b = await createProduct(app, owner, kemasan('Kopi B'));
    const res = await patch(b.id, { name: 'KOPI A' }).expect(409);
    expect(errorOf(res)).toMatchObject({ code: 'DUPLICATE_PRODUCT', details: { productId: a.id } });
    await patch(a.id, { name: 'KOPI A' }).expect(200);
  });
});

describe('izin akses', () => {
  it('E19: STAFF melihat barang dengan avgCost null', async () => {
    const product = await createProduct(app, owner, cabai('Rahasia Modal', { opening: { qty: '1', totalCost: 45000 } }));
    const detail = productOf(await call(app, 'get', `/products/${product.id}`, staff.token).expect(200));
    expect(detail).toMatchObject({ avgCost: null, stockQty: '1.000' });
    expect(detail.units[0]?.sellPrice).toBe(60000);

    const res = await call(app, 'get', '/products?limit=200', staff.token).expect(200);
    const { data } = res.body as { data: ProductBody[] };
    expect(data.length).toBeGreaterThan(0);
    expect(data.every((p) => p.avgCost === null)).toBe(true);
  });

  it('STAFF tidak bisa membuat atau mengubah barang', async () => {
    const product = await createProduct(app, owner, kemasan('Dijaga'));
    expect(errorOf(await post(kemasan('Baru'), staff.token).expect(403)).code).toBe('FORBIDDEN');
    expect(errorOf(await patch(product.id, { name: 'Baru' }, staff.token).expect(403)).code).toBe('FORBIDDEN');
  });

  it('E20: barang dan kategori warung lain → 404', async () => {
    const product = await createProduct(app, owner, kemasan('Milik Sri'));
    for (const id of [product.id, randomUUID(), 'bukan-uuid']) {
      await call(app, 'get', `/products/${id}`, stranger.token).expect(404);
      await patch(id, { name: 'Dicuri' }, stranger.token).expect(404);
    }
    const foreign = await prisma.category.findFirstOrThrow({ where: { warungId: owner.warungId } });
    await post(kemasan('Kategori Asing', { categoryId: foreign.id }), stranger.token).expect(404);
    const own = await createProduct(app, stranger, kemasan('Punya Sendiri'));
    await patch(own.id, { categoryId: foreign.id }, stranger.token).expect(404);
    const res = await call(app, 'get', '/products?limit=200', stranger.token).expect(200);
    expect((res.body as { data: ProductBody[] }).data.map((p) => p.id)).not.toContain(product.id);
  });
});

describe('GET /products (sinkronisasi)', () => {
  interface Page {
    data: ProductBody[];
    meta: { nextCursor: string | null; serverTime: string };
  }
  const page = async (token: string, query: string) =>
    (await call(app, 'get', `/products?${query}`, token).expect(200)).body as Page;

  it('semua halaman lengkap tanpa ganda, walaupun updatedAt sama', async () => {
    const shop = await registerOwner(app);
    const same = new Date('2026-12-01T00:00:00.000Z');
    await prisma.product.createMany({
      data: Array.from({ length: 7 }, (_, i) => ({ warungId: shop.warungId, name: `B${i}`, kind: 'PACKAGED' as const, updatedAt: same })),
    });
    const seen: string[] = [];
    let cursor: string | null = null;
    do {
      const result: Page = await page(shop.token, `limit=3${cursor ? `&cursor=${cursor}` : ''}`);
      seen.push(...result.data.map((p) => p.name));
      cursor = result.meta.nextCursor;
    } while (cursor);
    expect(seen).toHaveLength(7);
    expect(new Set(seen).size).toBe(7);
  });

  it('updatedAfter hanya mengirim perubahan, termasuk yang diarsipkan bila diminta', async () => {
    const shop = await registerOwner(app);
    const old = await createProduct(app, shop, kemasan('Lama'));
    const archived = await createProduct(app, shop, kemasan('Diarsipkan'));
    await prisma.product.updateMany({ where: { warungId: shop.warungId }, data: { updatedAt: new Date(Date.now() - 3_600_000) } });
    const since = encodeURIComponent((await page(shop.token, '')).meta.serverTime);
    await prisma.product.update({ where: { id: archived.id }, data: { archivedAt: new Date() } });

    expect((await page(shop.token, `updatedAfter=${since}`)).data).toEqual([]);
    const changed = await page(shop.token, `updatedAfter=${since}&includeArchived=true`);
    expect(changed.data.map((p) => [p.id, p.archived])).toEqual([[archived.id, true]]);
    expect((await page(shop.token, '')).data.map((p) => p.id)).toEqual([old.id]);
  });

  it.each(['limit=0', 'limit=201', 'cursor=rusak', 'updatedAfter=kemarin', 'asing=1'])('query salah ditolak: %s', async (query) => {
    const res = await call(app, 'get', `/products?${query}`, owner.token).expect(400);
    expect(errorOf(res).code).toBe('VALIDATION_ERROR');
  });
});
