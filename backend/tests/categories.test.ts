import { randomUUID } from 'node:crypto';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createStaff, errorOf, registerOwner, type Account } from './support/accounts.js';
import { buildApp, call, prisma } from './support/app.js';
import { createProduct, kemasan } from './support/products.js';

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

interface Category {
  id: string;
  name: string;
  sortOrder: number;
}
const create = async (name: string, token = owner.token) =>
  ((await call(app, 'post', '/categories', token).send({ name }).expect(201)).body as { data: Category }).data;

describe('/categories', () => {
  it('STAFF bisa melihat, urut sortOrder, hanya milik warungnya', async () => {
    await create('Punya Warung Lain', stranger.token);
    const res = await call(app, 'get', '/categories', staff.token).expect(200);
    const { data } = res.body as { data: Category[] };
    expect(data.slice(0, 2)).toMatchObject([
      { name: 'Sayuran', sortOrder: 0 },
      { name: 'Buah', sortOrder: 1 },
    ]);
    expect(data.map((c) => c.name)).not.toContain('Punya Warung Lain');
    expect(Object.keys(data[0] ?? {}).sort()).toEqual(['id', 'name', 'sortOrder']);
  });

  it('nama ganda ditolak tanpa membedakan huruf besar/kecil', async () => {
    const res = await call(app, 'post', '/categories', owner.token).send({ name: 'sayuran' }).expect(409);
    expect(errorOf(res).code).toBe('DUPLICATE_NAME');
    const category = await create('Rokok');
    const patch = await call(app, 'patch', `/categories/${category.id}`, owner.token).send({ name: 'BUAH' }).expect(409);
    expect(errorOf(patch).code).toBe('DUPLICATE_NAME');
  });

  it('mengubah sebagian field', async () => {
    const category = await create('Obat');
    const res = await call(app, 'patch', `/categories/${category.id}`, owner.token).send({ sortOrder: 5 }).expect(200);
    expect(res.body).toEqual({ data: { id: category.id, name: 'Obat', sortOrder: 5 } });
  });

  it('PATCH tanpa field tidak mengubah apa pun', async () => {
    const category = await create('Alat Tulis');
    const res = await call(app, 'patch', `/categories/${category.id}`, owner.token).send({}).expect(200);
    expect(res.body).toEqual({ data: { id: category.id, name: 'Alat Tulis', sortOrder: 0 } });
    await call(app, 'patch', `/categories/${category.id}`, stranger.token).send({}).expect(404);
  });

  it('kategori dihapus saat barang disimpan: berhasil atau 404, tidak pernah 500', async () => {
    const product = await createProduct(app, owner, kemasan('Barang Balapan'));
    for (let i = 0; i < 25; i++) {
      const category = await create(`Balapan ${i}`);
      const [created, updated, removed] = await Promise.all([
        call(app, 'post', '/products', owner.token).send(kemasan(`Balapan ${i}`, { categoryId: category.id })),
        call(app, 'patch', `/products/${product.id}`, owner.token).send({ categoryId: category.id }),
        call(app, 'delete', `/categories/${category.id}`, owner.token),
      ]);
      expect([201, 404]).toContain(created.status);
      expect([200, 404]).toContain(updated.status);
      expect(removed.status).toBe(204);
    }
  });

  it('menghapus kategori membuat barangnya tanpa kategori dan ikut tersinkron', async () => {
    const category = await create('Sementara');
    const old = new Date('2026-01-01T00:00:00.000Z');
    const product = await prisma.product.create({
      data: { warungId: owner.warungId, categoryId: category.id, name: 'Barang Kategori', kind: 'PACKAGED', updatedAt: old },
    });
    await call(app, 'delete', `/categories/${category.id}`, owner.token).expect(204);
    const after = await prisma.product.findUniqueOrThrow({ where: { id: product.id } });
    expect(after.categoryId).toBeNull();
    expect(after.updatedAt.getTime()).toBeGreaterThan(old.getTime());
  });

  it('STAFF tidak bisa mengubah', async () => {
    const { id } = await create('Terkunci');
    const results = [
      await call(app, 'post', '/categories', staff.token).send({ name: 'X' }),
      await call(app, 'patch', `/categories/${id}`, staff.token).send({ name: 'X' }),
      await call(app, 'delete', `/categories/${id}`, staff.token),
    ];
    for (const res of results) {
      expect(res.status).toBe(403);
      expect(errorOf(res).code).toBe('FORBIDDEN');
    }
  });

  it('E20: id warung lain, tidak ada, atau bukan UUID → 404', async () => {
    const { id } = await create('Milik Saya');
    for (const target of [id, randomUUID(), 'bukan-uuid']) {
      await call(app, 'patch', `/categories/${target}`, stranger.token).send({ name: 'Dicuri' }).expect(404);
      await call(app, 'delete', `/categories/${target}`, stranger.token).expect(404);
    }
    expect(await prisma.category.findUnique({ where: { id } })).toMatchObject({ name: 'Milik Saya' });
  });
});
