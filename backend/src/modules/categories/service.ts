import type { PrismaClient } from '../../../generated/prisma/client.js';
import { AppError, notFound } from '../../lib/errors.js';
import { inTransaction, isUniqueViolation } from '../../lib/prisma.js';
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
    const { count } = await this.prisma.category
      .updateMany({ where: { id, warungId }, data: { name, sortOrder } })
      .catch(rethrowDuplicate);
    if (count === 0) throw notFound();
    return this.prisma.category.findUniqueOrThrow({ where: { id }, select });
  }

  async remove(warungId: string, id: string): Promise<void> {
    await inTransaction(this.prisma, async (tx) => {
      const category = await tx.category.findFirst({ where: { id, warungId }, select: { id: true } });
      if (!category) throw notFound();
      // Tidak mengandalkan ON DELETE SET NULL: updatedAt harus ikut berubah supaya HP menyinkronkan barangnya.
      await tx.product.updateMany({ where: { categoryId: id }, data: { categoryId: null } });
      await tx.category.delete({ where: { id } });
    });
  }
}

function rethrowDuplicate(error: unknown): never {
  if (isUniqueViolation(error)) throw new AppError('DUPLICATE_NAME', 409);
  throw error;
}
