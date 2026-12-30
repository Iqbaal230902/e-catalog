import { z } from 'zod';
import { decimal, instant, localDay, note, pageQuery, queryFlag, uuid } from '../../lib/validation.js';

const MAX_PRICE = 100_000_000;
const MAX_TOTAL = 2_000_000_000;

const qty = decimal(3, '99999999', 'Jumlah harus lebih dari 0', false);
const amount = (message: string) => z.int(message).min(0, message).max(MAX_TOTAL, 'Angka terlalu besar');
const product = { productId: uuid, productUnitId: uuid };
const unitPrice = z.int('Isi harga').min(0, 'Isi harga').max(MAX_PRICE, 'Harga terlalu besar');

const header = { clientRef: uuid, occurredAt: instant, note };
const items = <T extends z.ZodType>(item: T) => z.array(item).min(1, 'Pilih minimal satu barang').max(100, 'Maksimal 100 barang');

export const saleSchema = z.strictObject({
  ...header,
  allowNegative: z.boolean().default(false),
  allowOverLimit: z.boolean().default(false),
  customerId: uuid.nullable().default(null),
  paidAmount: amount('Isi uang diterima').nullable().default(null),
  items: items(
    z.discriminatedUnion('priceMode', [
      z.strictObject({ ...product, priceMode: z.literal('QTY'), qty, unitPrice }),
      z.strictObject({
        ...product,
        priceMode: z.literal('NOMINAL'),
        nominal: z.int('Isi nominal').min(1, 'Isi nominal').max(MAX_TOTAL, 'Angka terlalu besar'),
        unitPrice: unitPrice.min(1, 'Harga harus lebih dari 0'),
      }),
    ]),
  ),
});

export const purchaseSchema = z.strictObject({
  ...header,
  supplierId: uuid.nullable().default(null),
  items: items(
    z.strictObject({
      ...product,
      qty,
      subtotal: amount('Isi total harga beli'),
      expiresOn: localDay.nullable().default(null),
    }),
  ),
});

export const wasteSchema = z
  .strictObject({
    ...header,
    allowNegative: z.boolean().default(false),
    items: items(
      z.strictObject({
        ...product,
        qty,
        reason: z.enum(['ROTTEN', 'DAMAGED', 'EXPIRED', 'SHRINKAGE', 'OWN_USE', 'OTHER'], 'Pilih alasan'),
      }),
    ),
  })
  .refine((waste) => waste.note !== null || waste.items.every((item) => item.reason !== 'OTHER'), {
    path: ['note'],
    message: 'Isi catatan untuk alasan lainnya',
  });

export const listTransactionsSchema = z.strictObject({
  ...pageQuery,
  type: z.enum(['OPENING', 'PURCHASE', 'SALE', 'WASTE', 'ADJUSTMENT']).optional(),
  status: z.enum(['POSTED', 'VOIDED']).optional(),
  from: localDay.optional(),
  to: localDay.optional(),
  productId: uuid.optional(),
  customerId: uuid.optional(),
  createdById: uuid.optional(),
  hasDebt: queryFlag.optional(),
});

/** Cursor untuk daftar yang urut `occurredAt`, `id` turun. */
export const occurredCursorSchema = z.object({ occurredAt: instant, id: z.uuid() });

export type SaleInput = z.output<typeof saleSchema>;
export type PurchaseInput = z.output<typeof purchaseSchema>;
export type WasteInput = z.output<typeof wasteSchema>;
export type ListTransactionsInput = z.output<typeof listTransactionsSchema>;
