import { randomUUID } from 'node:crypto';
import { beforeAll, describe, expect, test } from 'vitest';
import { localDate, shiftDate } from '../src/lib/time.js';
import { createStaff, registerOwner, type Account } from './support/accounts.js';
import { buildApp, call, prisma } from './support/app.js';
import { createProduct, kemasan, type ProductBody } from './support/products.js';
import { bodyOf, expectSound, line, payload, post, saleLine, voidTransaction } from './support/transactions.js';

const app = buildApp();
const DAY_MS = 86_400_000;
const TIMEZONE = 'Asia/Jakarta';
const today = localDate(new Date(), TIMEZONE);
const day = (offset: number) => shiftDate(today, offset);
let owner: Account;
let staff: Account;
let beras: ProductBody;
let sayur: ProductBody;

/** Hitungan manual ada di setiap harapan di bawah. Modal beras 700, sayur 2.000. */
beforeAll(async () => {
  owner = await registerOwner(app, TIMEZONE);
  staff = await createStaff(app, owner.warungId);
  beras = await createProduct(app, owner, kemasan('Beras', { minStock: '5', baseUnit: { name: 'kg', sellPrice: 1000 }, opening: { qty: '100', totalCost: 70_000 } }));
  sayur = await createProduct(app, owner, { name: 'Sayur', kind: 'FRESH', freshDays: 1, minStock: '2', baseUnit: { name: 'ikat', sellPrice: 3000 }, opening: { qty: '10', totalCost: 20_000 } });
  const customerId = randomUUID();
  await call(app, 'post', '/customers', owner.token).send({ id: customerId, name: 'Bu Ani' }).expect(201);

  const yesterday = { occurredAt: new Date(Date.now() - DAY_MS).toISOString() };
  await post(app, owner, 'sales', payload([saleLine(beras, '10')], yesterday)).expect(201); // 10.000, laba 3.000
  await post(app, owner, 'sales', payload([saleLine(beras, '20'), saleLine(sayur, '2')], { customerId, paidAmount: 16_000 })).expect(201); // 26.000, laba 8.000, kasbon 10.000
  await post(app, staff, 'sales', payload([saleLine(sayur, '1')])).expect(201); // 3.000, laba 1.000
  const wrong = bodyOf(await post(app, owner, 'sales', payload([saleLine(beras, '30')])).expect(201));
  await voidTransaction(app, owner, wrong.data.id).expect(200);
  await post(app, owner, 'wastes', payload([line(sayur, { qty: '3', reason: 'ROTTEN' }), line(beras, { qty: '1', reason: 'OWN_USE' })])).expect(201); // 6.000 + 700
  await post(app, owner, 'purchases', payload([line(beras, { qty: '10', subtotal: 7000 })])).expect(201);
  const pay = (path: string, amount: number, extra: object = {}) =>
    call(app, 'post', `/customers/${customerId}/${path}`, owner.token).send({ clientRef: randomUUID(), occurredAt: new Date().toISOString(), amount, ...extra }).expect(201);
  await pay('payments', 4000);
  await pay('adjustments', 1000, { type: 'WRITE_OFF', note: 'Ikhlas' });
  const opname = await call(app, 'post', '/opnames', owner.token).send({}).expect(201);
  const { id } = (opname.body as { data: { id: string } }).data;
  await call(app, 'put', `/opnames/${id}/items/${beras.id}`, owner.token).send({ countedQty: '77', countedAt: new Date().toISOString() }).expect(200); // 79 → 77
  await call(app, 'post', `/opnames/${id}/complete`, owner.token).expect(200); // rugi 1.400
  await expectSound();
});

test('dashboard pemilik cocok dengan hitungan manual', async () => {
  const { body } = (await call(app, 'get', '/dashboard', owner.token).expect(200)) as { body: unknown };
  expect(body).toMatchObject({
    data: {
      date: today,
      sales: { amount: 29_000, count: 2, yesterdayAmount: 10_000, creditAmount: 10_000 },
      cashIn: 16_000 + 3000 + 4000,
      debt: { total: 5000, customerCount: 1 },
      grossProfit: 9000,
      wasteCost: 6700,
      stockValue: 77 * 700 + 4 * 2000,
      counts: { out: 0, low: 0, expiring: 1, expired: 0 },
    },
  });
});

test('dashboard penjaga hanya catatannya, tanpa laba dan modal', async () => {
  const { body } = (await call(app, 'get', '/dashboard', staff.token).expect(200)) as { body: unknown };
  expect(body).toMatchObject({
    data: { sales: { amount: 3000, count: 1, yesterdayAmount: 0 }, cashIn: 3000, debt: null, grossProfit: null, wasteCost: null, stockValue: null },
  });
});

test('ringkasan laporan dan harian', async () => {
  const { body } = (await call(app, 'get', `/reports/summary?from=${day(-2)}&to=${today}`, owner.token).expect(200)) as { body: unknown };
  expect(body).toEqual({
    data: {
      from: day(-2), to: today,
      salesAmount: 39_000, salesCount: 3, cogs: 27_000, grossProfit: 12_000,
      wasteCost: 6700, adjustmentCost: 1400, writeOffAmount: 1000, netAfterLoss: 2900,
      creditSales: 10_000, cashSales: 29_000, debtCollected: 4000, cashIn: 33_000, purchaseAmount: 7000,
      wasteByReason: [{ reason: 'ROTTEN', cost: 6000 }, { reason: 'OWN_USE', cost: 700 }],
      daily: [
        { date: day(-2), salesAmount: 0, grossProfit: 0, wasteCost: 0 },
        { date: day(-1), salesAmount: 10_000, grossProfit: 3000, wasteCost: 0 },
        { date: today, salesAmount: 29_000, grossProfit: 9000, wasteCost: 6700 },
      ],
    },
  });
});

test('laporan per barang, urutan, dan halaman', async () => {
  const read = async (query: string) =>
    (await call(app, 'get', `/reports/products?from=${day(-1)}&to=${today}&${query}`, owner.token).expect(200)).body as {
      data: { productName: string }[];
      meta: { nextCursor: string | null };
    };
  const first = await read('limit=1');
  expect(first.data).toEqual([
    { productId: beras.id, productName: 'Beras', baseUnit: 'kg', qtySold: '30.000', salesAmount: 30_000, grossProfit: 9000, wasteQty: '1.000', wasteCost: 700 },
  ]);
  const second = await read(`limit=1&cursor=${first.meta.nextCursor}`);
  expect(second).toMatchObject({ data: [{ productName: 'Sayur', qtySold: '3.000', wasteCost: 6000 }], meta: { nextCursor: null } });
  expect((await read('sort=waste')).data[0]?.productName).toBe('Sayur');
});

test('rentang salah dan izin laporan', async () => {
  await call(app, 'get', `/reports/summary?from=${today}&to=${day(-1)}`, owner.token).expect(400);
  await call(app, 'get', `/reports/summary?from=${day(-92)}&to=${today}`, owner.token).expect(400);
  await call(app, 'get', `/reports/summary?from=${day(-91)}&to=${today}`, owner.token).expect(200);
  await call(app, 'get', `/reports/summary?from=${today}&to=${today}`, staff.token).expect(403);
  await call(app, 'get', `/reports/products?from=${today}&to=${today}`, staff.token).expect(403);
});

describe('peringatan', () => {
  test('segera jual', async () => {
    const { body } = (await call(app, 'get', '/expiring', staff.token).expect(200)) as { body: unknown };
    expect(body).toMatchObject({
      data: [{ productId: sayur.id, productName: 'Sayur', qtyRemaining: '4.000', baseUnit: 'ikat', expiresOn: day(1), daysLeft: 1 }],
    });
  });

  test('daftar belanja memakai contoh di PRD', async () => {
    const boss = await registerOwner(app);
    const cabai = await createProduct(app, boss, { name: 'Cabai', kind: 'FRESH', freshDays: 4, minStock: '1', baseUnit: { name: 'kg', sellPrice: 1000 }, opening: { qty: '13.35', totalCost: 1000 } });
    await createProduct(app, boss, kemasan('Habis tapi tak pernah laku'));
    await createProduct(app, boss, kemasan('Habis', { minStock: '3' }));
    const laris = await createProduct(app, boss, kemasan('Laris', { opening: { qty: '15', totalCost: 1000 } }));
    await prisma.product.updateMany({ where: { warungId: boss.warungId }, data: { createdAt: new Date(Date.now() - 20 * DAY_MS) } });
    await post(app, boss, 'sales', payload([saleLine(cabai, '12.95'), saleLine(laris, '14')])).expect(201);
    const { body } = (await call(app, 'get', '/restock-suggestions', boss.token).expect(200)) as { body: unknown };
    expect((body as { data: object[] }).data).toMatchObject([
      { productName: 'Habis', reason: 'OUT', suggestedQty: '6.000' },
      { productName: 'Cabai', reason: 'LOW', stockQty: '0.400', avgDailySales: '1.850', suggestedQty: '4.000' },
      { productName: 'Laris', reason: 'SOON', suggestedQty: '13.000' },
    ]);
  });
});
