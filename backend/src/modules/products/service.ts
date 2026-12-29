import type { PrismaClient } from '../../../generated/prisma/client.js';
import { AppError, invalidFields, notFound } from '../../lib/errors.js';
import { inTransaction, isUniqueViolation, type Tx } from '../../lib/prisma.js';
import { decodeCursor, encodeCursor } from '../../lib/validation.js';
import type { Session } from '../auth/service.js';
import { StockService } from '../stock/service.js';
import { presentProducts, withUnits } from './presenter.js';
import {
  freshDaysError,
  productCursorSchema,
  type CreateProductInput,
  type ListProductsInput,
  type UpdateProductInput,
} from './schema.js';

export const MAX_ACTIVE_PRODUCTS = 5_000;

export class ProductService {
  constructor(
    private readonly prisma: PrismaClient,
    private readonly publicUrl: string,
  ) {}

  async list(session: Session, { updatedAfter, cursor, limit, includeArchived }: ListProductsInput) {
    // Diambil sebelum query: perubahan yang terjadi sesudahnya akan ikut sinkronisasi berikutnya.
    const serverTime = new Date().toISOString();
    const after = cursor ? decodeCursor(productCursorSchema, cursor) : null;
    const products = await this.prisma.product.findMany({
      where: {
        warungId: session.warungId,
        ...(includeArchived ? {} : { archivedAt: null }),
        ...(updatedAfter ? { updatedAt: { gt: updatedAfter } } : {}),
        ...(after ? { OR: [{ updatedAt: { gt: after.updatedAt } }, { updatedAt: after.updatedAt, id: { gt: after.id } }] } : {}),
      },
      orderBy: [{ updatedAt: 'asc' }, { id: 'asc' }],
      take: limit + 1,
      include: withUnits,
    });
    const page = products.slice(0, limit);
    const last = page.at(-1);
    return {
      data: await presentProducts(this.prisma, page, this.viewer(session)),
      meta: {
        nextCursor:
          products.length > limit && last ? encodeCursor({ updatedAt: last.updatedAt.toISOString(), id: last.id }) : null,
        serverTime,
      },
    };
  }

  async get(session: Session, id: string) {
    const product = await this.prisma.product.findFirst({ where: { id, warungId: session.warungId }, include: withUnits });
    if (!product) throw notFound();
    const [data] = await presentProducts(this.prisma, [product], this.viewer(session));
    return data;
  }

  async create(session: Session, input: CreateProductInput) {
    const { warungId, userId, user } = session;
    const units = [{ ...input.baseUnit, factor: '1', isBase: true }, ...input.units.map((u) => ({ ...u, isBase: false }))];
    try {
      const id = await inTransaction(this.prisma, async (tx) => {
        await assertRoomForProduct(tx, warungId);
        await assertCategory(tx, warungId, input.categoryId);
        const product = await tx.product.create({
          data: {
            warungId,
            categoryId: input.categoryId,
            name: input.name,
            kind: input.kind,
            freshDays: input.freshDays,
            minStock: input.minStock,
          },
        });
        for (const unit of units) {
          const created = await tx.productUnit.create({ data: { ...unit, warungId, productId: product.id } });
          await tx.priceHistory.create({
            data: { productUnitId: created.id, newPrice: created.sellPrice, changedById: userId },
          });
          if (created.isBase && input.opening) {
            await StockService.postOpening(tx, {
              product,
              baseUnit: created,
              ...input.opening,
              occurredAt: new Date(),
              timezone: user.warung.timezone,
              createdById: userId,
            });
          }
        }
        return product.id;
      });
      return await this.get(session, id);
    } catch (error) {
      if (!isUniqueViolation(error)) throw error;
      await this.throwConflict(warungId, { name: input.name, barcodes: units.map((u) => u.barcode) });
      throw new AppError('DUPLICATE_NAME', 409);
    }
  }

  async update(session: Session, id: string, input: UpdateProductInput) {
    const { warungId } = session;
    try {
      await inTransaction(this.prisma, async (tx) => {
        const product = await lockProduct(tx, warungId, id);
        if (input.freshDays !== undefined) {
          const error = freshDaysError(product.kind, input.freshDays);
          if (error) throw invalidFields({ freshDays: error });
        }
        await assertCategory(tx, warungId, input.categoryId);
        await tx.product.update({ where: { id }, data: input });
      });
    } catch (error) {
      if (!isUniqueViolation(error)) throw error;
      await this.throwConflict(warungId, { name: input.name, exceptProductId: id });
      throw error;
    }
    return this.get(session, id);
  }

  /** Setelah bentrok kolom unik: cari pemiliknya supaya aplikasi bisa menawarkan "Buka" atau "Aktifkan lagi". */
  private async throwConflict(
    warungId: string,
    { name, exceptProductId, barcodes = [] }: { name?: string; exceptProductId?: string; barcodes?: (string | null)[] },
  ): Promise<void> {
    if (name !== undefined) {
      const product = await this.prisma.product.findFirst({ where: { warungId, name, id: { not: exceptProductId } } });
      if (product) throw new AppError('DUPLICATE_PRODUCT', 409, owner(product));
    }
    const wanted = barcodes.filter((barcode) => barcode !== null);
    if (wanted.length === 0) return;
    const unit = await this.prisma.productUnit.findFirst({
      where: { warungId, barcode: { in: wanted } },
      include: { product: true },
    });
    if (unit) throw new AppError('DUPLICATE_BARCODE', 409, owner(unit.product));
  }

  private viewer(session: Session) {
    return { role: session.role, publicUrl: this.publicUrl };
  }
}

const owner = (product: { id: string; name: string; archivedAt: Date | null }) => ({
  productId: product.id,
  productName: product.name,
  archived: product.archivedAt !== null,
});

/** Mengunci barang supaya perubahan bersamaan bergantian. Milik warung lain dianggap tidak ada. */
export async function lockProduct(tx: Tx, warungId: string, id: string) {
  await tx.$queryRaw`SELECT id FROM Product WHERE id = ${id} AND warungId = ${warungId} FOR UPDATE`;
  const product = await tx.product.findFirst({ where: { id, warungId } });
  if (!product) throw notFound();
  return product;
}

export async function assertRoomForProduct(tx: Tx, warungId: string): Promise<void> {
  const active = await tx.product.count({ where: { warungId, archivedAt: null } });
  if (active >= MAX_ACTIVE_PRODUCTS) throw invalidFields({ body: 'Maksimal 5.000 barang aktif' });
}

async function assertCategory(tx: Tx, warungId: string, categoryId: string | null | undefined): Promise<void> {
  if (!categoryId) return;
  if ((await tx.category.count({ where: { id: categoryId, warungId } })) === 0) throw notFound();
}
