import { randomUUID } from 'node:crypto';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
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
afterAll(() => prisma.$disconnect());

const post = (path: string, body?: object, token = owner.token) => call(app, 'post', `/products/${path}`, token).send(body);
const patch = (path: string, body: object, token = owner.token) => call(app, 'patch', `/products/${path}`, token).send(body);
const unitOf = (product: ProductBody, name: string) => {
  const unit = product.units.find((u) => u.name === name);
  if (!unit) throw new Error(`Satuan ${name} tidak ada`);
  return unit;
};

describe('satuan', () => {
  it('menambah satuan mencatat harga dan memperbarui updatedAt barang', async () => {
    const product = await createProduct(app, owner, kemasan('Mi Instan'));
    const res = await post(`${product.id}/units`, { name: 'dus', factor: '40', sellPrice: 118000, barcode: '89911111' }).expect(201);
    const updated = productOf(res);
    const dus = unitOf(updated, 'dus');
    expect(dus).toMatchObject({ factor: '40.0000', isBase: false, sellPrice: 118000, barcode: '89911111' });
    expect(Date.parse(updated.updatedAt)).toBeGreaterThan(Date.parse(product.updatedAt));
    expect(await prisma.priceHistory.count({ where: { productUnitId: dus.id } })).toBe(1);
  });

  it('PriceHistory hanya ditulis jika harga benar-benar berubah', async () => {
    const product = await createProduct(app, owner, kemasan('Berubah Harga'));
    const { id } = unitOf(product, 'pcs');
    await patch(`${product.id}/units/${id}`, { sellPrice: 3500 }).expect(200);
    await patch(`${product.id}/units/${id}`, { sellPrice: 4000 }).expect(200);
    const history = await prisma.priceHistory.findMany({ where: { productUnitId: id }, orderBy: { createdAt: 'asc' } });
    expect(history.map((h) => [h.oldPrice, h.newPrice])).toEqual([[null, 3500], [3500, 4000]]);
    expect(history[1]?.changedById).toBe(owner.userId);
  });

  it('nama satuan ganda dan barcode milik barang lain ditolak', async () => {
    const other = await createProduct(app, owner, kemasan('Pemilik', { baseUnit: { name: 'pcs', sellPrice: 1, barcode: 'KODE1234' } }));
    const product = await createProduct(app, owner, cabai('Cabai Satuan'));
    const name = await post(`${product.id}/units`, { name: 'ONS', factor: '2', sellPrice: 1 }).expect(409);
    expect(errorOf(name).code).toBe('DUPLICATE_NAME');
    const barcode = await post(`${product.id}/units`, { name: 'karung', factor: '2', sellPrice: 1, barcode: 'KODE1234' }).expect(409);
    expect(errorOf(barcode)).toMatchObject({ code: 'DUPLICATE_BARCODE', details: { productId: other.id } });
    const viaPatch = await patch(`${product.id}/units/${unitOf(product, 'ons').id}`, { barcode: 'KODE1234' }).expect(409);
    expect(errorOf(viaPatch).code).toBe('DUPLICATE_BARCODE');
    const own = await patch(`${other.id}/units/${unitOf(other, 'pcs').id}`, { barcode: 'KODE1234' }).expect(200);
    expect(productOf(own).units[0]?.barcode).toBe('KODE1234');
  });

  it('satuan dasar: factor dan arsip terkunci, harga dan nama boleh', async () => {
    const product = await createProduct(app, owner, cabai('Dasar Terkunci'));
    const base = `${product.id}/units/${unitOf(product, 'kg').id}`;
    expect(errorOf(await patch(base, { factor: '2' }).expect(409)).code).toBe('BASE_UNIT_LOCKED');
    expect(errorOf(await patch(base, { archived: true }).expect(409)).code).toBe('BASE_UNIT_LOCKED');
    await patch(base, { factor: '1.0', sellPrice: 65000, name: 'kilo' }).expect(200);
  });

  it('factor yang sudah dipakai transaksi terkunci, yang belum dipakai boleh diubah', async () => {
    const product = await createProduct(app, owner, cabai('Pernah Dijual', { opening: { qty: '1', totalCost: 1000 } }));
    const ons = unitOf(product, 'ons');
    const path = `${product.id}/units/${ons.id}`;
    expect(unitOf(productOf(await patch(path, { factor: '0.2' }).expect(200)), 'ons').factor).toBe('0.2000');

    // Penjualan baru ada di Sprint 2, jadi pemakaiannya ditiru dengan memindahkan item stok awal.
    await prisma.stockTransactionItem.updateMany({ where: { productId: product.id }, data: { productUnitId: ons.id } });
    expect(errorOf(await patch(path, { factor: '0.1' }).expect(409)).code).toBe('UNIT_IN_USE');
    await patch(path, { factor: '0.2', sellPrice: 13000 }).expect(200);
  });

  it('maksimal 10 satuan aktif, juga saat memulihkan', async () => {
    const units = Array.from({ length: 9 }, (_, i) => ({ name: `s${i}`, factor: '2', sellPrice: 1 }));
    const product = await createProduct(app, owner, kemasan('Penuh', { units }));
    const extra = { name: 'lebih', factor: '3', sellPrice: 1 };
    expect(errorOf(await post(`${product.id}/units`, extra).expect(400)).code).toBe('VALIDATION_ERROR');
    const archivedPath = `${product.id}/units/${unitOf(product, 's0').id}`;
    expect(unitOf(productOf(await patch(archivedPath, { archived: true }).expect(200)), 's0').archived).toBe(true);
    await post(`${product.id}/units`, extra).expect(201);
    expect(errorOf(await patch(archivedPath, { archived: false }).expect(400)).code).toBe('VALIDATION_ERROR');
  });

  it('menambah satuan bersamaan tidak melewati batas', async () => {
    const units = Array.from({ length: 8 }, (_, i) => ({ name: `s${i}`, factor: '2', sellPrice: 1 }));
    const product = await createProduct(app, owner, kemasan('Rebutan', { units }));
    const results = await Promise.all(
      ['a', 'b', 'c'].map((name) => post(`${product.id}/units`, { name, factor: '3', sellPrice: 1 })),
    );
    expect(results.map((r) => r.status).sort()).toEqual([201, 400, 400]);
  });
});

describe('arsip', () => {
  it('barang berstok ditolak; barang kosong bisa diarsipkan lalu dipulihkan', async () => {
    const stocked = await createProduct(app, owner, kemasan('Ada Stok', { opening: { qty: '1', totalCost: 1 } }));
    expect(errorOf(await post(`${stocked.id}/archive`).expect(409)).code).toBe('PRODUCT_HAS_STOCK');

    const empty = await createProduct(app, owner, kemasan('Kosong'));
    expect(productOf(await post(`${empty.id}/archive`).expect(200)).archived).toBe(true);
    expect(productOf(await post(`${empty.id}/archive`).expect(200)).archived).toBe(true);
    expect(productOf(await post(`${empty.id}/restore`).expect(200)).archived).toBe(false);
  });

  it('barang di opname yang sedang berjalan ditolak', async () => {
    const product = await createProduct(app, owner, kemasan('Sedang Dihitung'));
    const opname = await prisma.stockOpname.create({
      data: {
        warungId: owner.warungId,
        activeKey: owner.warungId,
        createdById: owner.userId,
        items: { create: { productId: product.id, systemQty: 0, countedQty: 0, countedAt: new Date() } },
      },
    });
    expect(errorOf(await post(`${product.id}/archive`).expect(409)).code).toBe('PRODUCT_IN_OPNAME');
    await prisma.stockOpname.update({ where: { id: opname.id }, data: { status: 'CANCELLED', activeKey: null } });
    await post(`${product.id}/archive`).expect(200);
  });
});

describe('GET /products/{id}/movements', () => {
  it('membalas stok awal', async () => {
    const product = await createProduct(app, owner, cabai('Bergerak', { opening: { qty: '2.5', totalCost: 1000 } }));
    const res = await call(app, 'get', `/products/${product.id}/movements`, owner.token).expect(200);
    const anyString = expect.any(String) as string;
    expect(res.body).toEqual({
      data: [
        {
          transactionId: anyString,
          type: 'OPENING',
          isReversal: false,
          occurredAt: anyString,
          qtyChange: '2.500',
          balanceAfter: '2.500',
          createdByName: 'Pemilik',
        },
      ],
      meta: { nextCursor: null },
    });
  });

  it('menggabungkan movement per batch dan membagi halaman, terbaru dulu', async () => {
    // Beberapa item dan batch untuk satu barang baru bisa dibuat lewat API di Sprint 2, jadi ditulis langsung.
    const shop = await registerOwner(app);
    const product = await prisma.product.create({
      data: {
        warungId: shop.warungId,
        name: 'Banyak Gerak',
        kind: 'PACKAGED',
        units: { create: { warungId: shop.warungId, name: 'pcs', factor: 1, isBase: true, sellPrice: 1 } },
      },
      include: { units: true },
    });
    const addItem = async (changes: number[], balances: number[]) => {
      const item = { productId: product.id, productUnitId: product.units[0]?.id ?? '', productName: 'x', unitName: 'pcs' };
      const transaction = await prisma.stockTransaction.create({
        data: {
          warungId: shop.warungId,
          type: 'ADJUSTMENT',
          clientRef: randomUUID(),
          payloadHash: '0'.repeat(64),
          occurredAt: new Date(),
          createdById: shop.userId,
          items: { create: { ...item, factor: 1, qty: 1, qtyBase: 1, costPerBase: 0, avgCostBefore: 0 } },
        },
        include: { items: true },
      });
      const itemId = transaction.items[0]?.id ?? '';
      for (const [i, qtyChange] of changes.entries()) {
        await prisma.stockMovement.create({ data: { productId: product.id, itemId, qtyChange, balanceAfter: balances[i] ?? 0 } });
      }
    };
    await addItem([5], [5]);
    await addItem([-2, -1], [3, 2]);
    await addItem([-2], [0]);

    interface Page {
      data: { qtyChange: string; balanceAfter: string }[];
      meta: { nextCursor: string | null };
    }
    const get = async (query: string) =>
      (await call(app, 'get', `/products/${product.id}/movements?${query}`, shop.token).expect(200)).body as Page;
    const first = await get('limit=2');
    expect(first.data.map((m) => [m.qtyChange, m.balanceAfter])).toEqual([['-2.000', '0.000'], ['-3.000', '2.000']]);
    const second = await get(`limit=2&cursor=${first.meta.nextCursor}`);
    expect(second.data.map((m) => [m.qtyChange, m.balanceAfter])).toEqual([['5.000', '5.000']]);
    expect(second.meta.nextCursor).toBeNull();
  });
});

describe('izin akses', () => {
  it('STAFF ditolak, dan E20: id warung lain → 404', async () => {
    const product = await createProduct(app, owner, cabai('Dijaga'));
    const unitId = unitOf(product, 'ons').id;
    const attempts = (token: string) => [
      post(`${product.id}/units`, { name: 'x', factor: '2', sellPrice: 1 }, token),
      patch(`${product.id}/units/${unitId}`, { sellPrice: 1 }, token),
      post(`${product.id}/archive`, undefined, token),
      post(`${product.id}/restore`, undefined, token),
      call(app, 'get', `/products/${product.id}/movements`, token),
    ];
    for (const attempt of attempts(staff.token)) expect((await attempt).status).toBe(403);
    for (const attempt of attempts(stranger.token)) expect((await attempt).status).toBe(404);

    // Satuan milik barang lain, walaupun warungnya sama.
    const other = await createProduct(app, owner, kemasan('Barang Lain'));
    await patch(`${other.id}/units/${unitId}`, { sellPrice: 1 }).expect(404);
  });
});
