import { afterEach, beforeAll, describe, expect, test } from 'vitest';
import { createStaff, errorOf, login, PIN, randomPhone, registerOwner, type Account } from './support/accounts.js';
import { buildApp, call } from './support/app.js';
import { createProduct, kemasan, productOf } from './support/products.js';
import { expectSound, line, payload, post, saleLine, stockOf } from './support/transactions.js';

const app = buildApp();
let owner: Account;
let staff: Account;

beforeAll(async () => {
  owner = await registerOwner(app);
  staff = await createStaff(app, owner.warungId);
});
afterEach(expectSound);

describe('pengaturan dan karyawan', () => {
  test('pemilik mengubah pengaturan, penjaga hanya melihat', async () => {
    const res = await call(app, 'patch', '/warung', owner.token).send({ name: 'Warung Baru', staffCanPurchase: true, expiryAlertDays: 14 }).expect(200);
    expect(res.body).toMatchObject({ data: { name: 'Warung Baru', staffCanPurchase: true, expiryAlertDays: 14 } });
    expect((await call(app, 'get', '/warung', staff.token).expect(200)).body).toMatchObject({ data: { name: 'Warung Baru' } });
    await call(app, 'patch', '/warung', staff.token).send({ name: 'Diretas' }).expect(403);
    await call(app, 'patch', '/warung', owner.token).send({ timezone: 'Asia/Jayapura' }).expect(400);
  });

  test('tambah penjaga, PIN sementara, reset, dan nonaktif', async () => {
    const phone = randomPhone();
    const body = { name: 'Dewi', phone, pin: PIN };
    const created = await call(app, 'post', '/staff', owner.token).send(body).expect(201);
    const { id } = (created.body as { data: { id: string } }).data;
    expect(created.body).toEqual({ data: { id, name: 'Dewi', phone, role: 'STAFF', isActive: true } });
    expect(errorOf(await call(app, 'post', '/staff', owner.token).send(body).expect(409)).code).toBe('PHONE_TAKEN');
    expect(errorOf(await call(app, 'post', '/staff', owner.token).send({ ...body, phone: randomPhone(), pin: '111111' }).expect(400)).code).toBe('WEAK_PIN');

    const guard = await login(app, phone);
    expect(errorOf(await call(app, 'get', '/products', guard.token).expect(403)).code).toBe('PIN_CHANGE_REQUIRED');
    await call(app, 'post', `/staff/${id}/reset-pin`, owner.token).send({ pin: '739154' }).expect(204);
    expect(errorOf(await call(app, 'get', '/me', guard.token).expect(401)).code).toBe('SESSION_EXPIRED');
    const again = await login(app, phone, '739154');
    await call(app, 'patch', `/staff/${id}`, owner.token).send({ isActive: false }).expect(200);
    expect(errorOf(await call(app, 'get', '/me', again.token).expect(403)).code).toBe('ACCOUNT_INACTIVE');
    await call(app, 'get', '/staff', staff.token).expect(403);
  });

  test('E23 pemilik terakhir tidak bisa dinonaktifkan; warung lain 404', async () => {
    const res = await call(app, 'patch', `/staff/${owner.userId}`, owner.token).send({ isActive: false }).expect(409);
    expect(errorOf(res).code).toBe('LAST_OWNER');
    const stranger = await registerOwner(app);
    await call(app, 'patch', `/staff/${staff.userId}`, stranger.token).send({ isActive: false }).expect(404);
    await call(app, 'post', `/staff/${staff.userId}/reset-pin`, stranger.token).send({ pin: PIN }).expect(404);
    await call(app, 'post', `/staff/${owner.userId}/reset-pin`, owner.token).send({ pin: '739154' }).expect(403);
  });
});

test('supplier: tambah, nama ganda, arsip, izin, dan dipakai saat belanja', async () => {
  const boss = await registerOwner(app);
  const guard = await createStaff(app, boss.warungId);
  const res = await call(app, 'post', '/suppliers', boss.token).send({ name: 'Pasar Induk', phone: '' }).expect(201);
  const { id } = (res.body as { data: { id: string } }).data;
  expect(errorOf(await call(app, 'post', '/suppliers', boss.token).send({ name: 'pasar induk' }).expect(409)).code).toBe('DUPLICATE_NAME');
  await call(app, 'get', '/suppliers', guard.token).expect(403);
  const item = await createProduct(app, boss, kemasan('Kopi'));
  const buy = (who: Account) => post(app, who, 'purchases', payload([line(item, { qty: '1', subtotal: 1000 })], { supplierId: id }));
  expect((await buy(boss).expect(201)).body).toMatchObject({ data: { supplier: { id, name: 'Pasar Induk' } } });
  await call(app, 'patch', `/suppliers/${id}`, boss.token).send({ archived: true }).expect(200);
  await call(app, 'patch', `/suppliers/${id}`, owner.token).send({ name: 'Curian' }).expect(404);
});

test('harga massal: semua atau tidak sama sekali', async () => {
  const a = await createProduct(app, owner, kemasan('Harga A'));
  const b = await createProduct(app, owner, kemasan('Harga B'));
  const [unitA, unitB] = [a.units[0]?.id, b.units[0]?.id];
  const patch = (items: object[], who = owner) => call(app, 'patch', '/prices', who.token).send({ items });
  const res = await patch([{ productUnitId: unitA, sellPrice: 4000 }, { productUnitId: unitB, sellPrice: 3500 }]).expect(200);
  expect(res.body).toEqual({ data: { updated: 1 } });
  await patch([{ productUnitId: unitA, sellPrice: 1 }, { productUnitId: owner.userId, sellPrice: 1 }]).expect(404);
  await patch([{ productUnitId: unitA, sellPrice: 1 }, { productUnitId: unitA, sellPrice: 2 }]).expect(400);
  await patch([{ productUnitId: unitA, sellPrice: 1 }], staff).expect(403);
  await patch([{ productUnitId: unitA, sellPrice: 1 }], await registerOwner(app)).expect(404);
  const after = productOf(await call(app, 'get', `/products/${a.id}`, owner.token).expect(200));
  expect(after.units[0]?.sellPrice).toBe(4000);
  expect(after.updatedAt > a.updatedAt).toBe(true);
});

describe('stok opname', () => {
  const opnameOf = (res: { body: unknown }) => (res.body as { data: { id: string; diffValue: number; transactionId: string | null } }).data;
  const count = (id: string, productId: string, countedQty: string) =>
    call(app, 'put', `/opnames/${id}/items/${productId}`, owner.token).send({ countedQty, countedAt: new Date().toISOString() });

  test('E18 penjualan di tengah opname tidak hilang', async () => {
    const lost = await createProduct(app, owner, kemasan('Opname A', { opening: { qty: '10', totalCost: 10_000 } }));
    const found = await createProduct(app, owner, kemasan('Opname B', { opening: { qty: '1', totalCost: 500 } }));
    const { id } = opnameOf(await call(app, 'post', '/opnames', owner.token).send({}).expect(201));
    const active = errorOf(await call(app, 'post', '/opnames', owner.token).send({}).expect(409));
    expect(active).toMatchObject({ code: 'OPNAME_ACTIVE', details: { opnameId: id } });
    expect(errorOf(await call(app, 'post', `/opnames/${id}/complete`, owner.token).expect(422)).code).toBe('OPNAME_EMPTY');

    expect((await count(id, lost.id, '8').expect(200)).body).toMatchObject({ data: { systemQty: '10.000', diff: '-2.000', baseUnit: 'pcs' } });
    await count(id, found.id, '3').expect(200);
    await post(app, owner, 'sales', payload([saleLine(lost, '3')])).expect(201);
    expect(errorOf(await call(app, 'post', `/products/${found.id}/archive`, owner.token).expect(409)).code).toBe('PRODUCT_HAS_STOCK');

    const results = await Promise.all([1, 2].map(() => call(app, 'post', `/opnames/${id}/complete`, owner.token)));
    expect(results.map((r) => r.status).toSorted()).toEqual([200, 409]);
    expect((await stockOf(lost.id)).qty).toBe('5.000');
    expect(await stockOf(found.id)).toMatchObject({ qty: '3.000', avgCost: '500.0000' });
    const done = opnameOf(await call(app, 'get', `/opnames/${id}`, owner.token).expect(200));
    expect(done).toMatchObject({ status: 'COMPLETED', diffValue: -1000, diffCount: 2, itemCount: 2 });
    await count(id, lost.id, '1').expect(409);
  });

  test('tanpa selisih tidak membuat transaksi; batal; izin', async () => {
    const item = await createProduct(app, owner, kemasan('Opname C', { opening: { qty: '4', totalCost: 4000 } }));
    const first = opnameOf(await call(app, 'post', '/opnames', owner.token).send({ note: 'Rak sayur' }).expect(201));
    await count(first.id, item.id, '1').expect(200);
    await count(first.id, item.id, '4').expect(200);
    const done = await call(app, 'post', `/opnames/${first.id}/complete`, owner.token).expect(200);
    expect(opnameOf(done).transactionId).toBeNull();
    const second = opnameOf(await call(app, 'post', '/opnames', owner.token).send({}).expect(201));
    await count(second.id, item.id, '0').expect(200);
    await call(app, 'delete', `/opnames/${second.id}/items/${item.id}`, owner.token).expect(204);
    await count(second.id, item.id, '0').expect(200);
    await call(app, 'post', `/opnames/${second.id}/cancel`, owner.token).expect(200);
    expect((await stockOf(item.id)).qty).toBe('4.000');
    await call(app, 'get', '/opnames', staff.token).expect(403);
    const stranger = await registerOwner(app);
    await call(app, 'get', `/opnames/${first.id}`, stranger.token).expect(404);
    const list = await call(app, 'get', '/opnames?limit=1', owner.token).expect(200);
    expect(list.body).toMatchObject({ data: [{ id: second.id, status: 'CANCELLED' }], meta: { nextCursor: expect.any(String) as string } });
  });
});
