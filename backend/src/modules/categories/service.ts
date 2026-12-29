import type { PrismaClient } from '../../../generated/prisma/client.js';
import { AppError, notFound } from '../../lib/errors.js';
import { inTransaction, isUniqueViolation, type Tx } from '../../lib/prisma.js';
import type { CreateCategoryInput, UpdateCategoryInput } from './schema.js';

const select = { id: true, name: true, sortOrder: true };

export class CategoryService {
  constructor(private readonly prisma: PrismaClient) {}

  list(warungId: string) {
    return this.prisma.category.findMany({ where: { warungId }, orderBy: [{ sortOrder: 'asc' }, { name: 'asc' }], select });
  }

  create(warungId: string, input: CreateCategoryInput) {
    return this.prisma.category.create({ data: { warungId, ...input }, select }).catch(rethrowDuplicate);
  }

  async update(warungId: string, id: string, { name, sortOrder }: UpdateCategoryInput) {
    return inTransaction(this.prisma, async (tx) => {
      await lockCategory(tx, warungId, id, 'UPDATE');
      return tx.category.update({ where: { id }, data: { name, sortOrder }, select });
    }).catch(rethrowDuplicate);
  }

  async remove(warungId: string, id: string): Promise<void> {
    await inTransaction(this.prisma, async (tx) => {
      await lockCategory(tx, warungId, id, 'UPDATE');
      // Tidak mengandalkan ON DELETE SET NULL: updatedAt harus ikut berubah supaya HP menyinkronkan barangnya.
      await tx.product.updateMany({ where: { categoryId: id }, data: { categoryId: null } });
      await tx.category.delete({ where: { id } });
    });
  }
}

/**
 * Mengunci kategori sampai transaksi selesai. Milik warung lain dianggap tidak ada.
 * Selalu dikunci sebelum baris Product, supaya menghapus kategori dan menyimpan barang tidak saling menunggu.
 */
export async function lockCategory(tx: Tx, warungId: string, id: string, mode: 'UPDATE' | 'SHARE'): Promise<void> {
  const rows =
    mode === 'UPDATE'
      ? await tx.$queryRaw<unknown[]>`SELECT id FROM Category WHERE id = ${id} AND warungId = ${warungId} FOR UPDATE`
      : await tx.$queryRaw<unknown[]>`SELECT id FROM Category WHERE id = ${id} AND warungId = ${warungId} FOR SHARE`;
  if (rows.length === 0) throw notFound();
}

function rethrowDuplicate(error: unknown): never {
  if (isUniqueViolation(error)) throw new AppError('DUPLICATE_NAME', 409);
  throw error;
}
