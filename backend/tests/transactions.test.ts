import { randomUUID } from 'node:crypto';
import { afterEach, beforeAll, describe, expect, test } from 'vitest';
import { createStaff, errorOf, registerOwner, type Account } from './support/accounts.js';
import { buildApp, call, prisma } from './support/app.js';
import { cabai, createProduct, kemasan, type ProductBody } from './support/products.js';
import { bodyOf, expectSound, line, payload, post, saleLine, stockOf, voidTransaction } from './support/transactions.js';

const app = buildApp();
const DAY_MS = 86_400_000;
let owner: Account;
let staff: Account;
let n = 0;

beforeAll(async () => {
  owner = await registerOwner(app);
  staff = await createStaff(app, owner.warungId);
});
afterEach(expectSound);

const packaged = (qty?: string, totalCost = 0, extra: object = {}): Promise<ProductBody> =>
  createProduct(app, owner, kemasan(`Kemasan ${++n}`, { ...(qty ? { opening: { qty, totalCost } } : {}), ...extra }));
const fresh = (qty: string, totalCost: number): Promise<ProductBody> =>
  createProduct(app, owner, cabai(`Cabai ${++n}`, { opening: { qty, totalCost } }));

describe('penjualan', () => {
  test('stok berkurang, modal dan laba tercatat, balasan sesuai kontrak', async () => {
    const product = await packaged('10', 20_000);
    const res = await post(app, owner, 'sales', payload([saleLine(product, '3')])).expect(201);
    const { data, meta } = bodyOf(res);
    expect(data).toMatchObject({
      type: 'SALE', status: 'POSTED', totalAmount: 10_500, paidAmount: 10_500, debtAmount: 0, totalCost: 6000,
      canVoid: true, void: null, customer: null, supplier: null, createdBy: { id: owner.userId, name: 'Pemilik' },
    });
    expect(data.items).toHaveLength(1);
    expect(meta).toEqual({
      replayed: false,
      stock: [{ productId: product.id, stockQty: '7.000', stockStatus: 'OK' }],
      customer: null,
    });
  });

  test('E10 jual per nominal: qty dibulatkan, subtotal tepat', async () => {
    const product = await fresh('2', 90_000);
    const item = line(product, { priceMode: 'NOMINAL', nominal: 5000, unitPrice: 60_000 });
    const { data } = bodyOf(await post(app, owner, 'sales', payload([item])).expect(201));
    expect(data.items[0]).toMatchObject({ qty: '0.083', qtyBase: '0.083', subtotal: 5000, costTotal: 3735 });
  });

  test('E11 nominal terlalu kecil ditolak', async () => {
    const product = await fresh('2', 90_000);
    const item = line(product, { priceMode: 'NOMINAL', nominal: 10, unitPrice: 60_000 });
    const error = errorOf(await post(app, owner, 'sales', payload([item])).expect(400));
    expect(error.details).toHaveProperty(['fields', 'items.0.nominal']);
  });

  test('keluar dari batch yang paling dulu kedaluwarsa', async () => {
    const product = await fresh('2', 80_000);
    const tomorrow = new Date(Date.now() + DAY_MS).toISOString().slice(0, 10);
    await post(app, owner, 'purchases', payload([line(product, { qty: '0.5', subtotal: 20_000, expiresOn: tomorrow })])).expect(201);
    await post(app, owner, 'sales', payload([saleLine(product, '0.8')])).expect(201);
    expect((await stockOf(product.id)).batches.toSorted()).toEqual(['0.000', '1.700']);
  });

  test('E05 dua baris barang sama yang totalnya kurang ditolak dengan rincian', async () => {
    const product = await packaged('5', 5000);
    const error = errorOf(await post(app, owner, 'sales', payload([saleLine(product, '3'), saleLine(product, '3')])).expect(409));
    expect(error).toMatchObject({
      code: 'INSUFFICIENT_STOCK',
      details: { items: [{ productId: product.id, productName: product.name, available: '5.000', requested: '6.000', baseUnit: 'pcs' }] },
    });
    expect((await stockOf(product.id)).qty).toBe('5.000');
  });

  test('E01 dua HP menjual barang terakhir bersamaan', async () => {
    const product = await packaged('1', 1000);
    const results = await Promise.all([owner, staff].map((who) => post(app, who, 'sales', payload([saleLine(product, '1')]))));
    expect(results.map((r) => r.status).toSorted()).toEqual([201, 409]);
    expect((await stockOf(product.id)).qty).toBe('0.000');
  });

  test('E02 kiriman kembar, berurutan dan bersamaan, hanya tercatat sekali', async () => {
    const product = await packaged('1', 1000);
    const body = payload([saleLine(product, '1')]);
    const results = await Promise.all([1, 2, 3].map(() => post(app, owner, 'sales', body)));
    expect(results.map((r) => r.status).toSorted()).toEqual([200, 200, 201]);
    expect(new Set(results.map((r) => bodyOf(r).data.id)).size).toBe(1);
    const again = bodyOf(await post(app, owner, 'sales', body).expect(200));
    expect(again.meta).toMatchObject({ replayed: true, stock: [{ stockQty: '0.000' }] });
  });

  test('E03 clientRef sama dengan isi berbeda, dan milik penjaga lain', async () => {
    const product = await packaged('9', 9000);
    const body = payload([saleLine(product, '1')]);
    await post(app, owner, 'sales', body).expect(201);
    const changed = { ...body, items: [saleLine(product, '2')] };
    expect(errorOf(await post(app, owner, 'sales', changed).expect(409)).code).toBe('IDEMPOTENCY_CONFLICT');
    expect(errorOf(await post(app, staff, 'sales', body).expect(409)).code).toBe('IDEMPOTENCY_CONFLICT');
  });

  test('E04 dikirim ulang dengan allowNegative tetap dikenali', async () => {
    const product = await packaged('2', 2000);
    const body = payload([saleLine(product, '2')]);
    await post(app, owner, 'sales', body).expect(201);
    const { meta } = bodyOf(await post(app, owner, 'sales', { ...body, allowNegative: true, allowOverLimit: true }).expect(200));
    expect(meta.replayed).toBe(true);
  });

  test('E14 harga lama dari HP diterima dan harga server dicatat', async () => {
    const product = await packaged('5', 5000);
    const { data } = bodyOf(await post(app, owner, 'sales', payload([saleLine(product, '1', 3000)])).expect(201));
    expect(data.items[0]).toMatchObject({ listPrice: 3500, unitPrice: 3000, subtotal: 3000 });
  });

  test('E15 jam HP maju memakai waktu server, lebih dari 30 hari ditolak', async () => {
    const product = await packaged('5', 5000);
    const future = payload([saleLine(product, '1')], { occurredAt: new Date(Date.now() + 2 * DAY_MS).toISOString() });
    const { data } = bodyOf(await post(app, owner, 'sales', future).expect(201));
    expect(Math.abs(Date.parse(data.occurredAt) - Date.now())).toBeLessThan(5000);
    const old = payload([saleLine(product, '1')], { occurredAt: new Date(Date.now() - 31 * DAY_MS).toISOString() });
    expect(errorOf(await post(app, owner, 'sales', old).expect(422)).code).toBe('OCCURRED_AT_TOO_OLD');
  });

  test('E17 barang diarsipkan, satuan salah, dan barang tak dikenal', async () => {
    const product = await packaged();
    const other = await packaged();
    await call(app, 'post', `/products/${product.id}/archive`, owner.token).expect(200);
    const archived = payload([saleLine(product, '1')], { allowNegative: true });
    expect(errorOf(await post(app, owner, 'sales', archived).expect(422)).code).toBe('PRODUCT_ARCHIVED');
    const wrongUnit = { ...saleLine(other, '1'), productUnitId: product.units[0]?.id };
    expect(errorOf(await post(app, owner, 'sales', payload([wrongUnit])).expect(422)).code).toBe('UNIT_MISMATCH');
    await post(app, owner, 'sales', payload([{ ...saleLine(other, '1'), productId: randomUUID() }])).expect(404);
  });

  test('penjaga tanpa izin ubah harga: harga bebas ditolak, harga lama tetap diterima', async () => {
    const boss = await registerOwner(app);
    const guard = await createStaff(app, boss.warungId);
    await prisma.warung.update({ where: { id: boss.warungId }, data: { staffCanChangePrice: false } });
    const product = await createProduct(app, boss, kemasan('Kopi', { opening: { qty: '9', totalCost: 9000 } }));
    const unit = product.units[0];
    await call(app, 'patch', `/products/${product.id}/units/${unit?.id}`, boss.token).send({ sellPrice: 4000 }).expect(200);
    await post(app, guard, 'sales', payload([saleLine(product, '1', 3500)])).expect(201);
    await post(app, guard, 'sales', payload([saleLine(product, '1', 4000)])).expect(201);
    const error = errorOf(await post(app, guard, 'sales', payload([saleLine(product, '1', 100)])).expect(403));
    expect(error.code).toBe('PRICE_CHANGE_NOT_ALLOWED');
    await post(app, boss, 'sales', payload([saleLine(product, '1', 100)])).expect(201);
  });

  test('input salah: qty angka, tanpa barang, uang melebihi total', async () => {
    const product = await packaged('5', 5000);
    await post(app, owner, 'sales', payload([{ ...saleLine(product, '1'), qty: 1 }])).expect(400);
    await post(app, owner, 'sales', payload([])).expect(400);
    await post(app, owner, 'sales', payload([saleLine(product, '1')], { paidAmount: 3501 })).expect(400);
    await post(app, owner, 'sales', payload([saleLine(product, '1')], { warungId: owner.warungId })).expect(400);
  });
});

describe('barang masuk', () => {
  test('modal rata-rata tertimbang', async () => {
    const product = await fresh('2', 84_000);
    await post(app, owner, 'purchases', payload([line(product, { qty: '5', subtotal: 240_000 })])).expect(201);
    expect(await stockOf(product.id)).toMatchObject({ qty: '7.000', avgCost: '46285.7143' });
  });

  test('E06 minus tertutup dulu, batch hanya berisi sisanya', async () => {
    const product = await packaged();
    await post(app, owner, 'sales', payload([saleLine(product, '3')], { allowNegative: true })).expect(201);
    expect(await stockOf(product.id)).toMatchObject({ qty: '-3.000', batches: [] });
    await post(app, owner, 'purchases', payload([line(product, { qty: '10', subtotal: 20_000 })])).expect(201);
    expect(await stockOf(product.id)).toEqual({ qty: '7.000', avgCost: '2000.0000', batches: ['7.000'] });
  });

  test('E12 beli dus, jual satuan', async () => {
    const product = await packaged(undefined, 0, { units: [{ name: 'dus', factor: '40', sellPrice: 125_000 }] });
    const dus = product.units.find((unit) => unit.name === 'dus');
    await post(app, owner, 'purchases', payload([line(product, { qty: '1', subtotal: 115_000 }, dus)])).expect(201);
    const { data } = bodyOf(await post(app, owner, 'sales', payload([saleLine(product, '1')])).expect(201));
    expect(data.items[0]?.costTotal).toBe(2875);
  });

  test('E13 barang gratis menurunkan modal rata-rata', async () => {
    const product = await packaged('10', 20_000);
    await post(app, owner, 'purchases', payload([line(product, { qty: '10', subtotal: 0 })])).expect(201);
    expect((await stockOf(product.id)).avgCost).toBe('1000.0000');
  });

  test('kedaluwarsa lampau ditolak; izin penjaga dan modalnya', async () => {
    const boss = await registerOwner(app);
    const guard = await createStaff(app, boss.warungId);
    const product = await createProduct(app, boss, kemasan('Teh'));
    const past = payload([line(product, { qty: '1', subtotal: 1000, expiresOn: '2020-01-01' })]);
    await post(app, boss, 'purchases', past).expect(400);
    const body = payload([line(product, { qty: '2', subtotal: 5000 })]);
    await post(app, guard, 'purchases', body).expect(403);
    await prisma.warung.update({ where: { id: boss.warungId }, data: { staffCanPurchase: true } });
    const { data } = bodyOf(await post(app, guard, 'purchases', body).expect(201));
    expect(data).toMatchObject({ totalAmount: 5000, totalCost: null, canVoid: false });
    expect(data.items[0]).toMatchObject({ subtotal: 5000, costTotal: null });
    await voidTransaction(app, guard, data.id).expect(403);
  });
});

describe('rusak dan susut', () => {
  test('stok keluar tanpa omzet, alasan lainnya wajib catatan', async () => {
    const product = await packaged('10', 20_000);
    const item = line(product, { qty: '2', reason: 'DAMAGED' });
    const { data } = bodyOf(await post(app, staff, 'wastes', payload([item])).expect(201));
    expect(data).toMatchObject({ type: 'WASTE', totalAmount: 0, totalCost: null });
    const other = [line(product, { qty: '1', reason: 'OTHER' })];
    expect(errorOf(await post(app, owner, 'wastes', payload(other)).expect(400)).details).toHaveProperty(['fields', 'note']);
    await post(app, owner, 'wastes', payload(other, { note: 'Hilang' })).expect(201);
    expect((await stockOf(product.id)).qty).toBe('7.000');
    await post(app, owner, 'wastes', payload([line(product, { qty: '8', reason: 'ROTTEN' })])).expect(409);
  });
});

describe('pembatalan', () => {
  test('E09 penjualan dibatalkan dua kali, bersamaan: stok kembali sekali', async () => {
    const product = await fresh('2', 80_000);
    const { data } = bodyOf(await post(app, owner, 'sales', payload([saleLine(product, '1.5')])).expect(201));
    const results = await Promise.all([1, 2].map(() => voidTransaction(app, owner, data.id)));
    expect(results.map((r) => r.status)).toEqual([200, 200]);
    const voided = bodyOf(await voidTransaction(app, owner, data.id).expect(200));
    expect(voided.data).toMatchObject({ status: 'VOIDED', canVoid: false, void: { reason: 'Salah input' } });
    expect(await stockOf(product.id)).toMatchObject({ qty: '2.000', batches: ['2.000'] });
  });

  test('E07 minus ditutup dulu, sisanya menjadi batch', async () => {
    const product = await packaged('5', 5000);
    const first = bodyOf(await post(app, owner, 'sales', payload([saleLine(product, '4')])).expect(201));
    await post(app, owner, 'sales', payload([saleLine(product, '3')], { allowNegative: true })).expect(201);
    expect((await stockOf(product.id)).qty).toBe('-2.000');
    await voidTransaction(app, owner, first.data.id).expect(200);
    expect(await stockOf(product.id)).toMatchObject({ qty: '2.000', batches: ['2.000'] });
  });

  test('penjualan saat minus yang dibatalkan setelah barang masuk membuat batch baru', async () => {
    const product = await packaged();
    const sale = bodyOf(await post(app, owner, 'sales', payload([saleLine(product, '3')], { allowNegative: true })).expect(201));
    await post(app, owner, 'purchases', payload([line(product, { qty: '5', subtotal: 5000 })])).expect(201);
    await voidTransaction(app, owner, sale.data.id).expect(200);
    expect((await stockOf(product.id)).batches.toSorted()).toEqual(['2.000', '3.000']);
  });

  test('pembelian: modal kembali; E08 ditolak jika barangnya sudah bergerak', async () => {
    const product = await packaged('10', 10_000);
    const buy = () => post(app, owner, 'purchases', payload([line(product, { qty: '5', subtotal: 20_000 }), line(product, { qty: '5', subtotal: 9000 })]));
    const first = bodyOf(await buy().expect(201));
    await voidTransaction(app, owner, first.data.id).expect(200);
    expect(await stockOf(product.id)).toMatchObject({ qty: '10.000', avgCost: '1000.0000' });
    const second = bodyOf(await buy().expect(201));
    await post(app, owner, 'sales', payload([saleLine(product, '1')])).expect(201);
    const error = errorOf(await voidTransaction(app, owner, second.data.id).expect(409));
    expect(error).toMatchObject({ code: 'NOT_VOIDABLE', details: { reason: 'STOCK_MOVED' } });
  });

  test('batas waktu dan kepemilikan', async () => {
    const product = await packaged('10', 10_000);
    const sell = async (who: Account) => bodyOf(await post(app, who, 'sales', payload([saleLine(product, '1')])).expect(201)).data.id;
    const age = (id: string, days: number) =>
      prisma.stockTransaction.update({ where: { id }, data: { createdAt: new Date(Date.now() - days * DAY_MS) } });
    const mine = await sell(staff);
    await voidTransaction(app, staff, mine).expect(200);
    const yesterday = await sell(staff);
    await age(yesterday, 1);
    expect(errorOf(await voidTransaction(app, staff, yesterday).expect(409)).details).toEqual({ reason: 'TOO_OLD' });
    await voidTransaction(app, owner, yesterday).expect(200);
    const old = await sell(owner);
    await voidTransaction(app, staff, old).expect(404);
    await age(old, 31);
    expect(errorOf(await voidTransaction(app, owner, old).expect(409)).details).toEqual({ reason: 'TOO_OLD' });
    const opening = await prisma.stockTransaction.findFirstOrThrow({ where: { type: 'OPENING', items: { some: { productId: product.id } } } });
    expect(errorOf(await voidTransaction(app, owner, opening.id).expect(409)).details).toEqual({ reason: 'TYPE' });
  });
});

describe('daftar transaksi', () => {
  test('saringan, halaman, dan E16 hari menurut zona warung', async () => {
    const boss = await registerOwner(app, 'Asia/Makassar');
    const names = ['A1', 'B1', 'C1'];
    const products = [];
    for (const name of names) products.push(await createProduct(app, boss, kemasan(name, { opening: { qty: '9', totalCost: 900 } })));
    const at = new Date(Date.now() - 3 * DAY_MS);
    at.setUTCHours(15, 30, 0, 0); // 23.30 WITA
    const day = at.toISOString().slice(0, 10);
    const next = new Date(at.getTime() + DAY_MS).toISOString().slice(0, 10);
    await post(app, boss, 'sales', payload(products.map((p) => saleLine(p, '1')), { occurredAt: at.toISOString() })).expect(201);
    await post(app, boss, 'sales', payload([saleLine(products[0] as ProductBody, '1')])).expect(201);

    const list = async (query: string) =>
      (await call(app, 'get', `/transactions?${query}`, boss.token).expect(200)).body as {
        data: { summary: string; itemCount: number }[];
        meta: { nextCursor: string | null };
      };
    expect((await list(`type=SALE&from=${day}&to=${day}`)).data).toMatchObject([{ summary: 'A1, B1 +1 lainnya', itemCount: 3 }]);
    expect((await list(`type=SALE&from=${next}&to=${next}`)).data).toEqual([]);
    const first = await list('type=SALE&limit=1');
    expect(first.data).toMatchObject([{ summary: 'A1' }]);
    const second = await list(`type=SALE&limit=1&cursor=${first.meta.nextCursor}`);
    expect(second.data).toMatchObject([{ itemCount: 3 }]);
    expect(second.meta.nextCursor).toBeNull();
  });

  test('E19, E20 penjaga hanya melihat miliknya, warung lain 404', async () => {
    const product = await packaged('10', 10_000);
    const { data } = bodyOf(await post(app, owner, 'sales', payload([saleLine(product, '1')])).expect(201));
    const list = await call(app, 'get', '/transactions?limit=200', staff.token).expect(200);
    const rows = (list.body as { data: { createdBy: { id: string }; totalCost: null }[] }).data;
    expect(rows.every((row) => row.createdBy.id === staff.userId && row.totalCost === null)).toBe(true);
    await call(app, 'get', `/transactions/${data.id}`, staff.token).expect(404);
    const stranger = await registerOwner(app);
    await call(app, 'get', `/transactions/${data.id}`, stranger.token).expect(404);
    await voidTransaction(app, stranger, data.id).expect(404);
    await post(app, stranger, 'sales', payload([saleLine(product, '1')])).expect(404);
  });
});
