import { randomUUID } from 'node:crypto';
import { afterEach, beforeAll, describe, expect, test } from 'vitest';
import { createStaff, errorOf, registerOwner, type Account } from './support/accounts.js';
import { buildApp, call, prisma } from './support/app.js';
import { createProduct, kemasan, type ProductBody } from './support/products.js';
import { bodyOf, expectSound, payload, post, saleLine, stockOf, voidTransaction } from './support/transactions.js';

const app = buildApp();
const DAY_MS = 86_400_000;
let owner: Account;
let staff: Account;
let product: ProductBody;

interface CustomerBody { id: string; debtBalance: number; debtSince: string | null; lastPaymentAt: string | null; archived: boolean }
const customerOf = (res: { body: unknown }) => (res.body as { data: CustomerBody }).data;

beforeAll(async () => {
  owner = await registerOwner(app);
  staff = await createStaff(app, owner.warungId);
  product = await createProduct(app, owner, kemasan('Beras', { baseUnit: { name: 'kg', sellPrice: 1000 }, opening: { qty: '5000', totalCost: 2_500_000 } }));
});
afterEach(expectSound);

const newCustomer = async (extra: object = {}, who = owner) =>
  customerOf(await call(app, 'post', '/customers', who.token).send({ id: randomUUID(), name: 'Bu Ani', ...extra }).expect(201));
const read = async (id: string) => customerOf(await call(app, 'get', `/customers/${id}`, owner.token).expect(200));
const owe = (customerId: string, total: number, paidAmount: number, extra: object = {}, who = owner) =>
  post(app, who, 'sales', payload([saleLine(product, String(total / 1000))], { customerId, paidAmount, ...extra }));
const record = (path: string, amount: number, extra: object = {}) => ({ clientRef: randomUUID(), occurredAt: new Date().toISOString(), amount, ...extra, path });
const send = (customerId: string, { path, ...body }: ReturnType<typeof record>, who = owner) =>
  call(app, 'post', `/customers/${customerId}/${path}`, who.token).send(body);
const pay = (customerId: string, amount: number, extra: object = {}, who = owner) => send(customerId, record('payments', amount, extra), who);
const idOf = (res: { body: unknown }) => (res.body as { data: { id: string } }).data.id;

describe('kasbon', () => {
  test('E24 dibayar sebagian, lalu dicicil', async () => {
    const { id } = await newCustomer();
    await send(id, record('adjustments', 125_000, { type: 'OPENING' })).expect(201);
    const since = (await read(id)).debtSince;
    const sale = bodyOf(await owe(id, 14_000, 4000).expect(201));
    expect(sale.data).toMatchObject({ totalAmount: 14_000, paidAmount: 4000, debtAmount: 10_000, customer: { id, name: 'Bu Ani' } });
    expect(sale.meta.customer).toEqual({ id, debtBalance: 135_000, debtSince: since });
    const paid = await pay(id, 50_000, {}, staff).expect(201);
    expect(paid.body).toMatchObject({ data: { type: 'PAYMENT', amount: 50_000, canVoid: true, void: null }, meta: { replayed: false, customer: { debtBalance: 85_000 } } });
    expect(await read(id)).toMatchObject({ debtBalance: 85_000, debtSince: since });
    const entries = await call(app, 'get', `/customers/${id}/entries?limit=2`, staff.token).expect(200);
    expect(entries.body).toMatchObject({
      data: [
        { kind: 'PAYMENT', amount: -50_000, balanceAfter: 85_000, createdByName: 'Penjaga', canVoid: true },
        { kind: 'SALE', sourceId: sale.data.id, amount: 10_000, balanceAfter: 135_000, canVoid: false },
      ],
      meta: { nextCursor: expect.any(String) as string },
    });
  });

  test('E26 pembayaran kembar bersamaan hanya mengurangi sekali; isi beda ditolak', async () => {
    const { id } = await newCustomer();
    await owe(id, 10_000, 0).expect(201);
    const body = record('payments', 10_000);
    const results = await Promise.all([1, 2, 3].map(() => send(id, body)));
    expect(results.map((r) => r.status).toSorted()).toEqual([200, 200, 201]);
    expect(await read(id)).toMatchObject({ debtBalance: 0, debtSince: null });
    expect(errorOf(await send(id, { ...body, amount: 9000 }).expect(409)).code).toBe('IDEMPOTENCY_CONFLICT');
  });

  test('E25 dua pelunasan dari HP offline: menjadi titipan, salah satu dibatalkan', async () => {
    const { id } = await newCustomer();
    await owe(id, 20_000, 0).expect(201);
    await pay(id, 20_000, { allowOverpay: true }).expect(201);
    expect(errorOf(await pay(id, 1).expect(409))).toMatchObject({ code: 'AMOUNT_EXCEEDS_DEBT', details: { debtBalance: 0 } });
    const second = idOf(await pay(id, 20_000, { allowOverpay: true }).expect(201));
    expect((await read(id)).debtBalance).toBe(-20_000);
    const cancel = () => call(app, 'post', `/debt-records/${second}/void`, owner.token).send({ reason: 'Dobel' }).expect(200);
    const results = await Promise.all([cancel(), cancel()]);
    expect(results[0]?.body).toMatchObject({ data: { status: 'VOIDED' }, meta: { customer: { debtBalance: 0 } } });
    expect((await read(id)).debtBalance).toBe(0);
  });

  test('membatalkan satu-satunya pembayaran mengosongkan lastPaymentAt', async () => {
    const { id } = await newCustomer();
    await owe(id, 5000, 0).expect(201);
    const payment = idOf(await pay(id, 5000).expect(201));
    expect((await read(id)).lastPaymentAt).not.toBeNull();
    await call(app, 'post', `/debt-records/${payment}/void`, owner.token).send({ reason: 'Salah orang' }).expect(200);
    const customer = await read(id);
    expect(customer).toMatchObject({ debtBalance: 5000, lastPaymentAt: null });
    expect(customer.debtSince).not.toBeNull();
  });

  test('E27 penjualan kasbon yang sudah lunas dibatalkan: stok kembali, saldo jadi titipan', async () => {
    const { id } = await newCustomer();
    const before = (await stockOf(product.id)).qty;
    const sale = bodyOf(await owe(id, 8000, 0).expect(201));
    await pay(id, 8000).expect(201);
    const voided = bodyOf(await voidTransaction(app, owner, sale.data.id).expect(200));
    expect(voided.meta.customer?.debtBalance).toBe(-8000);
    expect((await stockOf(product.id)).qty).toBe(before);
    // Kasbon berikutnya memakai titipan itu.
    expect(bodyOf(await owe(id, 10_000, 0).expect(201)).meta.customer?.debtBalance).toBe(2000);
  });

  test('E28 pelanggan dan kasbon offline dikirim ulang', async () => {
    const id = randomUUID();
    const customer = { id, name: 'Pak Baru' };
    const sale = payload([saleLine(product, '3')], { customerId: id, paidAmount: 0, allowOverLimit: true, allowNegative: true });
    for (const status of [201, 200]) {
      await call(app, 'post', '/customers', staff.token).send(customer).expect(status);
      await post(app, staff, 'sales', sale).expect(status);
    }
    expect((await read(id)).debtBalance).toBe(3000);
  });

  test('E29, E30 gagal tidak mengubah stok maupun saldo', async () => {
    const { id } = await newCustomer();
    const before = await stockOf(product.id);
    const noCustomer = payload([saleLine(product, '1')], { paidAmount: 0 });
    expect(errorOf(await post(app, owner, 'sales', noCustomer).expect(400)).details).toHaveProperty(['fields', 'customerId']);
    expect(errorOf(await owe(id, 99_000_000, 0).expect(409)).code).toBe('INSUFFICIENT_STOCK');
    await owe(randomUUID(), 1000, 0).expect(404);
    expect(await stockOf(product.id)).toEqual(before);
    expect((await read(id)).debtBalance).toBe(0);
  });

  test('batas kasbon: peringatan yang bisa dilewati', async () => {
    const { id } = await newCustomer({ debtLimit: 10_000 });
    await owe(id, 10_000, 0).expect(201);
    expect(errorOf(await owe(id, 5000, 0).expect(409))).toMatchObject({
      code: 'DEBT_LIMIT_EXCEEDED',
      details: { customerId: id, debtBalance: 10_000, debtLimit: 10_000, requested: 5000 },
    });
    await owe(id, 5000, 5000).expect(201);
    await owe(id, 5000, 0, { allowOverLimit: true }).expect(201);
  });

  test('E31 izin penjaga', async () => {
    const boss = await registerOwner(app);
    const guard = await createStaff(app, boss.warungId);
    const item = await createProduct(app, boss, kemasan('Kopi', { opening: { qty: '9', totalCost: 9000 } }));
    const customer = await newCustomer({}, boss);
    const body = { id: randomUUID(), name: 'Pak Joko' };
    await call(app, 'post', '/customers', guard.token).send({ ...body, debtLimit: 5000 }).expect(403);
    await call(app, 'patch', '/warung', boss.token).send({ staffCanGiveCredit: false }).expect(200);
    const sale = payload([saleLine(item, '1')], { customerId: customer.id, paidAmount: 0 });
    expect(errorOf(await post(app, guard, 'sales', sale).expect(403)).code).toBe('CREDIT_NOT_ALLOWED');
    expect(errorOf(await call(app, 'post', '/customers', guard.token).send(body).expect(403)).code).toBe('CREDIT_NOT_ALLOWED');
    await call(app, 'patch', `/customers/${customer.id}`, guard.token).send({ note: 'x' }).expect(403);
    await send(customer.id, record('adjustments', 1000, { type: 'OPENING' }), guard).expect(403);
  });

  test('E32, E33 kasbon dan pembayaran bersamaan dengan urutan barang berbeda', async () => {
    const { id } = await newCustomer();
    const other = await createProduct(app, owner, kemasan('Gula', { baseUnit: { name: 'kg', sellPrice: 1000 }, opening: { qty: '100', totalCost: 1000 } }));
    const extra = { customerId: id, paidAmount: 0 };
    const lines = [saleLine(product, '1'), saleLine(other, '1')];
    const jobs = Array.from({ length: 6 }, (_, i) => [
      post(app, owner, 'sales', payload(i % 2 ? lines : lines.toReversed(), extra)),
      pay(id, 500, { allowOverpay: true }),
    ]).flat();
    for (const res of await Promise.all(jobs)) expect(res.status).toBe(201);
    expect((await read(id)).debtBalance).toBe(6 * 2000 - 6 * 500);
  });

  test('hapus utang, arsip, dan pelanggan aktif lagi saat membayar', async () => {
    const { id } = await newCustomer();
    await owe(id, 7000, 0).expect(201);
    await send(id, record('adjustments', 1000, { type: 'WRITE_OFF' })).expect(400);
    await send(id, record('adjustments', 7001, { type: 'WRITE_OFF', note: 'Pindah rumah' })).expect(409);
    expect(errorOf(await call(app, 'patch', `/customers/${id}`, owner.token).send({ archived: true }).expect(409)).code).toBe('CUSTOMER_HAS_BALANCE');
    await send(id, record('adjustments', 7000, { type: 'WRITE_OFF', note: 'Pindah rumah' })).expect(201);
    await call(app, 'patch', `/customers/${id}`, owner.token).send({ archived: true }).expect(200);
    expect(errorOf(await owe(id, 1000, 0).expect(422)).code).toBe('CUSTOMER_ARCHIVED');
    await pay(id, 1000, { allowOverpay: true }).expect(201);
    expect(await read(id)).toMatchObject({ archived: false, debtBalance: -1000 });
  });

  test('batas waktu penjaga, daftar catatan, dan warung lain', async () => {
    const { id } = await newCustomer();
    await owe(id, 5000, 0).expect(201);
    const payment = idOf(await pay(id, 1000, {}, staff).expect(201));
    const mine = idOf(await pay(id, 1000).expect(201));
    await call(app, 'post', `/debt-records/${mine}/void`, staff.token).send({ reason: 'Coba' }).expect(404);
    await prisma.debtRecord.update({ where: { id: payment }, data: { createdAt: new Date(Date.now() - DAY_MS) } });
    const late = await call(app, 'post', `/debt-records/${payment}/void`, staff.token).send({ reason: 'Telat' }).expect(409);
    expect(errorOf(late).details).toEqual({ reason: 'TOO_OLD' });
    const list = await call(app, 'get', `/debt-records?customerId=${id}`, staff.token).expect(200);
    expect((list.body as { data: { id: string }[] }).data.map((row) => row.id)).toEqual([payment]);
    const stranger = await registerOwner(app);
    await call(app, 'get', `/customers/${id}`, stranger.token).expect(404);
    await call(app, 'get', `/customers/${id}/entries`, stranger.token).expect(404);
    await pay(id, 1000, {}, stranger).expect(404);
    await call(app, 'post', '/customers', stranger.token).send({ id, name: 'Curian' }).expect(404);
  });
});
