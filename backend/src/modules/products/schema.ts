import { z } from 'zod';
import { Prisma } from '../../../generated/prisma/client.js';
import { name, pageQuery, uuid } from '../../lib/validation.js';

/** Angka desimal sebagai string, sesuai kontrak. Angka JSON biasa ditolak. */
const decimal = (scale: number, max: string, message: string, allowZero: boolean) =>
  z
    .string(message)
    .regex(new RegExp(`^\\d{1,9}(\\.\\d{1,${scale}})?$`), message)
    .transform((value) => new Prisma.Decimal(value))
    .refine((value) => value.lte(max) && (allowZero || value.gt(0)), message);

const sellPrice = z.int('Isi harga jual').min(0, 'Isi harga jual').max(100_000_000, 'Harga jual terlalu besar');
const minStock = decimal(3, '99999999', 'Batas menipis belum benar', true);
const freshDays = z.int().min(1, 'Masa segar 1–60 hari').max(60, 'Masa segar 1–60 hari').nullable();
const factor = decimal(4, '100000', 'Isi harus lebih dari 0', false);
const unitName = name(1, 20, 'Isi nama satuan');
const productName = name(2, 100, 'Isi nama barang');

const barcode = z
  .string()
  .trim()
  .transform((value) => value || null)
  .pipe(z.string().regex(/^[A-Za-z0-9]{4,32}$/, 'Barcode 4–32 huruf atau angka').nullable())
  .nullable();

export const createProductSchema = z
  .strictObject({
    name: productName,
    kind: z.enum(['FRESH', 'PACKAGED'], 'Pilih jenis barang'),
    categoryId: uuid.nullable().default(null),
    freshDays: freshDays.default(null),
    minStock: minStock.default(new Prisma.Decimal(0)),
    baseUnit: z.strictObject({ name: unitName, sellPrice, barcode: barcode.default(null) }),
    units: z
      .array(z.strictObject({ name: unitName, factor, sellPrice, barcode: barcode.default(null) }))
      .max(9, 'Maksimal 10 satuan per barang')
      .default([]),
    opening: z
      .strictObject({
        qty: decimal(3, '99999999', 'Angka stok belum benar', false),
        totalCost: z.int('Isi total modal').min(0, 'Isi total modal').max(2_000_000_000, 'Total modal terlalu besar'),
        expiresOn: z.iso
          .date('Tanggal belum benar')
          .refine((date) => date >= '2000-01-01' && date <= '2100-12-31', 'Tanggal belum benar')
          .nullable()
          .default(null),
      })
      .nullable()
      .default(null),
  })
  .superRefine((product, ctx) => {
    const freshError = freshDaysError(product.kind, product.freshDays);
    if (freshError) ctx.addIssue({ code: 'custom', path: ['freshDays'], message: freshError });

    const names = new Set([product.baseUnit.name.toLowerCase()]);
    const barcodes = new Set([product.baseUnit.barcode?.toLowerCase()]);
    for (const [i, unit] of product.units.entries()) {
      const unitKey = unit.name.toLowerCase();
      const barcodeKey = unit.barcode?.toLowerCase();
      if (names.has(unitKey)) ctx.addIssue({ code: 'custom', path: ['units', i, 'name'], message: 'Nama satuan sudah dipakai' });
      if (barcodeKey && barcodes.has(barcodeKey)) {
        ctx.addIssue({ code: 'custom', path: ['units', i, 'barcode'], message: 'Barcode sudah dipakai satuan lain' });
      }
      names.add(unitKey);
      barcodes.add(barcodeKey);
    }
  });

export const updateProductSchema = z
  .strictObject({ name: productName, categoryId: uuid.nullable(), freshDays, minStock })
  .partial();

export const listProductsSchema = z.strictObject({
  ...pageQuery,
  updatedAfter: z.iso
    .datetime('Waktu belum benar')
    .transform((value) => new Date(value))
    .optional(),
  includeArchived: z
    .enum(['true', 'false'])
    .default('false')
    .transform((value) => value === 'true'),
});

export const productCursorSchema = z.object({
  updatedAt: z.iso.datetime().transform((value) => new Date(value)),
  id: z.uuid(),
});

export type CreateProductInput = z.output<typeof createProductSchema>;
export type UpdateProductInput = z.output<typeof updateProductSchema>;
export type ListProductsInput = z.output<typeof listProductsSchema>;

export function freshDaysError(kind: 'FRESH' | 'PACKAGED', days: number | null): string | null {
  if (kind === 'FRESH' && days === null) return 'Isi masa segar';
  if (kind === 'PACKAGED' && days !== null) return 'Masa segar hanya untuk barang segar';
  return null;
}

export const createUnitSchema = z.strictObject({ name: unitName, factor, sellPrice, barcode: barcode.default(null) });

export const updateUnitSchema = z
  .strictObject({ name: unitName, factor, sellPrice, barcode, archived: z.boolean() })
  .partial();

export const movementsQuerySchema = z.strictObject(pageQuery);
export const movementCursorSchema = z.object({ id: z.string().regex(/^\d{1,19}$/).transform(BigInt) });

export type CreateUnitInput = z.output<typeof createUnitSchema>;
export type UpdateUnitInput = z.output<typeof updateUnitSchema>;
export type MovementsQuery = z.output<typeof movementsQuerySchema>;
