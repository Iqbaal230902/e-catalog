import { randomUUID } from 'node:crypto';
import type { PrismaClient } from '../../../generated/prisma/client.js';
import { AppError, invalidFields, notFound } from '../../lib/errors.js';
import { inTransaction, isUniqueViolation, type Tx } from '../../lib/prisma.js';
import { decodeCursor, encodeCursor } from '../../lib/validation.js';
import type { Session } from '../auth/service.js';
import { toProductImage } from '../files/image.js';
import type { FileStorage } from '../files/storage.js';
import { StockService } from '../stock/service.js';
import { presentProducts, withUnits } from './presenter.js';
import {
  freshDaysError,
  movementCursorSchema,
  productCursorSchema,
  type CreateProductInput,
  type CreateUnitInput,
  type ListProductsInput,
  type MovementsQuery,
  type UpdateProductInput,
  type UpdateUnitInput,
} from './schema.js';

const MAX_ACTIVE_PRODUCTS = 5_000;
const MAX_ACTIVE_UNITS = 10;

export class ProductService {
  constructor(
    private readonly prisma: PrismaClient,
    private readonly storage: FileStorage,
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

  async archive(session: Session, id: string) {
    await inTransaction(this.prisma, async (tx) => {
      const product = await lockProduct(tx, session.warungId, id);
      if (product.archivedAt) return;
      if (!product.stockQty.isZero()) throw new AppError('PRODUCT_HAS_STOCK', 409);
      const counting = await tx.stockOpnameItem.count({ where: { productId: id, opname: { status: 'DRAFT' } } });
      if (counting > 0) throw new AppError('PRODUCT_IN_OPNAME', 409);
      await tx.product.update({ where: { id }, data: { archivedAt: new Date() } });
    });
    return this.get(session, id);
  }

  async restore(session: Session, id: string) {
    await inTransaction(this.prisma, async (tx) => {
      const product = await lockProduct(tx, session.warungId, id);
      if (!product.archivedAt) return;
      await assertRoomForProduct(tx, session.warungId);
      await tx.product.update({ where: { id }, data: { archivedAt: null } });
    });
    return this.get(session, id);
  }

  async addUnit(session: Session, productId: string, input: CreateUnitInput) {
    const { warungId, userId } = session;
    try {
      await inTransaction(this.prisma, async (tx) => {
        await lockProduct(tx, warungId, productId);
        await assertRoomForUnit(tx, productId);
        const unit = await tx.productUnit.create({ data: { ...input, warungId, productId } });
        await tx.priceHistory.create({ data: { productUnitId: unit.id, newPrice: unit.sellPrice, changedById: userId } });
        await touch(tx, productId);
      });
    } catch (error) {
      await this.rethrowUnitConflict(warungId, input.barcode, error);
    }
    return this.get(session, productId);
  }

  async updateUnit(session: Session, productId: string, unitId: string, { archived, ...input }: UpdateUnitInput) {
    const { warungId, userId } = session;
    try {
      await inTransaction(this.prisma, async (tx) => {
        await lockProduct(tx, warungId, productId);
        const unit = await tx.productUnit.findFirst({ where: { id: unitId, productId } });
        if (!unit) throw notFound();

        const factorChanged = input.factor !== undefined && !input.factor.eq(unit.factor);
        if (unit.isBase && (factorChanged || archived)) throw new AppError('BASE_UNIT_LOCKED', 409);
        if (factorChanged && (await tx.stockTransactionItem.count({ where: { productUnitId: unitId } })) > 0) {
          throw new AppError('UNIT_IN_USE', 409);
        }

        let archivedAt = unit.archivedAt;
        if (archived === true) archivedAt ??= new Date();
        if (archived === false && archivedAt) {
          await assertRoomForUnit(tx, productId);
          archivedAt = null;
        }

        await tx.productUnit.update({ where: { id: unitId }, data: { ...input, archivedAt } });
        if (input.sellPrice !== undefined && input.sellPrice !== unit.sellPrice) {
          await tx.priceHistory.create({
            data: { productUnitId: unitId, oldPrice: unit.sellPrice, newPrice: input.sellPrice, changedById: userId },
          });
        }
        await touch(tx, productId);
      });
    } catch (error) {
      await this.rethrowUnitConflict(warungId, input.barcode ?? null, error, unitId);
    }
    return this.get(session, productId);
  }

  async setImage(session: Session, id: string, file: Buffer) {
    // Pastikan barangnya ada sebelum memproses gambar.
    await this.get(session, id);
    const image = await toProductImage(file);
    const imagePath = `${randomUUID()}.webp`;
    await this.storage.save(imagePath, image);
    try {
      await this.replaceImage(session, id, imagePath);
    } catch (error) {
      await this.storage.remove(imagePath);
      throw error;
    }
    return this.get(session, id);
  }

  async removeImage(session: Session, id: string) {
    await this.replaceImage(session, id, null);
    return this.get(session, id);
  }

  private async replaceImage(session: Session, id: string, imagePath: string | null): Promise<void> {
    const previous = await inTransaction(this.prisma, async (tx) => {
      const product = await lockProduct(tx, session.warungId, id);
      if (product.imagePath !== imagePath) await tx.product.update({ where: { id }, data: { imagePath } });
      return product.imagePath;
    });
    // Foto lama yang gagal dihapus hanya memakan tempat, jadi tidak menggagalkan permintaan.
    if (previous) await this.storage.remove(previous).catch(() => undefined);
  }

  /** Satu baris per item transaksi: movement per batch dijumlahkan. */
  async movements(session: Session, id: string, { cursor, limit }: MovementsQuery) {
    const product = await this.prisma.product.findFirst({ where: { id, warungId: session.warungId }, select: { id: true } });
    if (!product) throw notFound();

    const before = cursor ? decodeCursor(movementCursorSchema, cursor).id : null;
    const groups = await this.prisma.stockMovement.groupBy({
      by: ['itemId', 'isReversal'],
      where: { productId: id },
      _sum: { qtyChange: true },
      _max: { id: true },
      ...(before === null ? {} : { having: { id: { _max: { lt: before } } } }),
      orderBy: { _max: { id: 'desc' } },
      take: limit + 1,
    });
    const page = groups.slice(0, limit);
    const lastIds = page.flatMap((group) => group._max.id ?? []);
    const details = await this.prisma.stockMovement.findMany({
      where: { id: { in: lastIds } },
      include: { item: { include: { transaction: { include: { createdBy: { select: { name: true } } } } } } },
    });
    const byId = new Map(details.map((movement) => [movement.id, movement]));

    return {
      data: page.flatMap((group) => {
        const movement = byId.get(group._max.id ?? 0n);
        if (!movement) return [];
        const { transaction } = movement.item;
        return {
          transactionId: transaction.id,
          type: transaction.type,
          isReversal: group.isReversal,
          occurredAt: transaction.occurredAt.toISOString(),
          qtyChange: group._sum.qtyChange?.toFixed(3) ?? '0.000',
          balanceAfter: movement.balanceAfter.toFixed(3),
          createdByName: transaction.createdBy.name,
        };
      }),
      meta: { nextCursor: groups.length > limit ? encodeCursor({ id: String(lastIds.at(-1)) }) : null },
    };
  }

  private async rethrowUnitConflict(
    warungId: string,
    barcode: string | null,
    error: unknown,
    exceptUnitId?: string,
  ): Promise<never> {
    if (!isUniqueViolation(error)) throw error;
    await this.throwConflict(warungId, { barcodes: [barcode], exceptUnitId });
    throw new AppError('DUPLICATE_NAME', 409);
  }

  /** Setelah bentrok kolom unik: cari pemiliknya supaya aplikasi bisa menawarkan "Buka" atau "Aktifkan lagi". */
  private async throwConflict(
    warungId: string,
    { name, exceptProductId, barcodes = [], exceptUnitId }: ConflictQuery,
  ): Promise<void> {
    if (name !== undefined) {
      const product = await this.prisma.product.findFirst({ where: { warungId, name, id: { not: exceptProductId } } });
      if (product) throw new AppError('DUPLICATE_PRODUCT', 409, owner(product));
    }
    const wanted = barcodes.filter((barcode) => barcode !== null);
    if (wanted.length === 0) return;
    const unit = await this.prisma.productUnit.findFirst({
      where: { warungId, barcode: { in: wanted }, id: { not: exceptUnitId } },
      include: { product: true },
    });
    if (unit) throw new AppError('DUPLICATE_BARCODE', 409, owner(unit.product));
  }

  private viewer(session: Session) {
    return { role: session.role, publicUrl: this.publicUrl };
  }
}

interface ConflictQuery {
  name?: string;
  exceptProductId?: string;
  barcodes?: (string | null)[];
  exceptUnitId?: string;
}

const owner = (product: { id: string; name: string; archivedAt: Date | null }) => ({
  productId: product.id,
  productName: product.name,
  archived: product.archivedAt !== null,
});

/** Mengunci barang supaya perubahan bersamaan bergantian. Milik warung lain dianggap tidak ada. */
async function lockProduct(tx: Tx, warungId: string, id: string) {
  await tx.$queryRaw`SELECT id FROM Product WHERE id = ${id} AND warungId = ${warungId} FOR UPDATE`;
  const product = await tx.product.findFirst({ where: { id, warungId } });
  if (!product) throw notFound();
  return product;
}

async function assertRoomForProduct(tx: Tx, warungId: string): Promise<void> {
  const active = await tx.product.count({ where: { warungId, archivedAt: null } });
  if (active >= MAX_ACTIVE_PRODUCTS) throw invalidFields({ body: 'Maksimal 5.000 barang aktif' });
}

async function assertRoomForUnit(tx: Tx, productId: string): Promise<void> {
  const active = await tx.productUnit.count({ where: { productId, archivedAt: null } });
  if (active >= MAX_ACTIVE_UNITS) throw invalidFields({ body: 'Maksimal 10 satuan per barang' });
}

/** Perubahan satuan juga memperbarui barangnya, supaya sinkronisasi ke HP menangkapnya. */
async function touch(tx: Tx, productId: string): Promise<void> {
  await tx.product.update({ where: { id: productId }, data: { updatedAt: new Date() } });
}

async function assertCategory(tx: Tx, warungId: string, categoryId: string | null | undefined): Promise<void> {
  if (!categoryId) return;
  if ((await tx.category.count({ where: { id: categoryId, warungId } })) === 0) throw notFound();
}
