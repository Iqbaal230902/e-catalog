import { z } from 'zod';
import { name } from '../../lib/validation.js';

const categoryName = name(1, 50, 'Isi nama kategori');
const sortOrder = z.int().min(0).max(9999);

export const createCategorySchema = z.strictObject({ name: categoryName, sortOrder: sortOrder.default(0) });
export const updateCategorySchema = z.strictObject({ name: categoryName, sortOrder }).partial();

export type CreateCategoryInput = z.output<typeof createCategorySchema>;
export type UpdateCategoryInput = z.output<typeof updateCategorySchema>;
