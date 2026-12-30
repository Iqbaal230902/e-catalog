import { z } from 'zod';
import { instant, localDay, name, note, pageQuery, uuid } from '../../lib/validation.js';
import { phoneSchema } from '../auth/phone-pin.js';

const MAX_AMOUNT = 100_000_000;
const customerName = name(2, 80, 'Isi nama pelanggan');
const phone = z
  .string()
  .trim()
  .transform((value) => value || null)
  .pipe(phoneSchema.nullable())
  .nullable();
const debtLimit = z.int('Batas kasbon belum benar').min(0, 'Batas kasbon belum benar').max(MAX_AMOUNT, 'Batas kasbon terlalu besar').nullable();
const amount = z.int('Isi jumlah uang').min(1, 'Isi jumlah uang').max(MAX_AMOUNT, 'Jumlah terlalu besar');

export const createCustomerSchema = z.strictObject({
  id: uuid,
  name: customerName,
  phone: phone.default(null),
  note,
  debtLimit: debtLimit.default(null),
});

export const updateCustomerSchema = z
  .strictObject({ name: customerName, phone, note: note.unwrap(), debtLimit, archived: z.boolean() })
  .partial();

const record = { clientRef: uuid, occurredAt: instant, amount };

export const paymentSchema = z.strictObject({ ...record, allowOverpay: z.boolean().default(false), note });

export const adjustmentSchema = z
  .strictObject({ ...record, type: z.enum(['OPENING', 'WRITE_OFF'], 'Pilih jenis catatan'), note })
  .refine(({ type, note: reason }) => type !== 'WRITE_OFF' || reason !== null, { path: ['note'], message: 'Isi alasan menghapus utang' });

export const entriesSchema = z.strictObject(pageQuery);
export const entryCursorSchema = z.object({ id: z.string().regex(/^\d{1,19}$/).transform(BigInt) });

export const listDebtRecordsSchema = z.strictObject({
  ...pageQuery,
  type: z.enum(['OPENING', 'PAYMENT', 'WRITE_OFF']).optional(),
  customerId: uuid.optional(),
  from: localDay.optional(),
  to: localDay.optional(),
});

export type CreateCustomerInput = z.output<typeof createCustomerSchema>;
export type UpdateCustomerInput = z.output<typeof updateCustomerSchema>;
export type PaymentInput = z.output<typeof paymentSchema>;
export type AdjustmentInput = z.output<typeof adjustmentSchema>;
export type ListDebtRecordsInput = z.output<typeof listDebtRecordsSchema>;
