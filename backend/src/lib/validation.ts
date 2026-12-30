import type { Request } from 'express';
import { z } from 'zod';
import { Prisma } from '../../generated/prisma/client.js';
import { invalidFields, notFound } from './errors.js';

z.config(z.locales.id());

/** Menjalankan skema Zod. Kesalahan menjadi `VALIDATION_ERROR` dengan pesan per field. */
export function parse<T extends z.ZodType>(schema: T, input: unknown): z.output<T> {
  const result = schema.safeParse(input ?? {});
  if (result.success) return result.data;

  const fields: Record<string, string> = {};
  for (const issue of result.error.issues) {
    const path = issue.path.map(String);
    if (issue.code === 'unrecognized_keys') {
      for (const key of issue.keys) fields[[...path, key].join('.')] = 'Field tidak dikenal';
    } else {
      fields[path.join('.') || 'body'] ??= issue.message;
    }
  }
  throw invalidFields(fields);
}

/** Id di URL. Yang bukan UUID pasti tidak ada, jadi dibalas 404. */
export function idParam(req: Request, name = 'id'): string {
  const result = z.uuid().safeParse(req.params[name]);
  if (!result.success) throw notFound();
  return result.data.toLowerCase();
}

// Karakter kontrol dan tak terlihat. ZWJ hanya dipertahankan di dalam emoji gabungan.
const INVISIBLE = /(?!\u200D)[\p{Cc}\p{Cf}\u115F\u1160\u2800\u3164\uFFA0]/gu;
const STRAY_JOINER = /(?<![\p{Extended_Pictographic}\p{Emoji_Modifier}\uFE0F])\u200D|\u200D(?!\p{Extended_Pictographic})/gu;

const cleanName = (value: string) =>
  value.replace(/\s+/g, ' ').replace(INVISIBLE, '').replace(STRAY_JOINER, '').replace(/ +/g, ' ').trim();

export const name = (min: number, max: number, message: string) =>
  z
    .string(message)
    .transform(cleanName)
    .pipe(z.string().min(min, message).max(max, `Maksimal ${max} karakter`));

export const uuid = z.uuid().transform((value) => value.toLowerCase());

/** Cursor paginasi: isinya hanya dibaca server. */
export function encodeCursor(value: Record<string, string>): string {
  return Buffer.from(JSON.stringify(value)).toString('base64url');
}

export function decodeCursor<T extends z.ZodType>(schema: T, cursor: string): z.output<T> {
  try {
    return schema.parse(JSON.parse(Buffer.from(cursor, 'base64url').toString('utf8')));
  } catch {
    throw invalidFields({ cursor: 'Cursor tidak dikenal' });
  }
}

export const pageQuery = {
  cursor: z.string().max(300).optional(),
  limit: z.coerce.number().int().min(1).max(200).default(50),
};


/** Angka desimal sebagai string, sesuai kontrak. Angka JSON biasa ditolak. */
export const decimal = (scale: number, max: string, message: string, allowZero: boolean) =>
  z
    .string(message)
    .regex(new RegExp(`^\\d{1,9}(\\.\\d{1,${scale}})?$`), message)
    .transform((value) => new Prisma.Decimal(value))
    .refine((value) => value.lte(max) && (allowZero || value.gt(0)), message);

export const note = z
  .string()
  .trim()
  .max(255, 'Catatan maksimal 255 karakter')
  .transform((value) => value || null)
  .nullable()
  .default(null);

export const voidSchema = z.strictObject({
  reason: z.string('Isi alasan').trim().min(3, 'Isi alasan').max(255, 'Alasan maksimal 255 karakter'),
});

export const instant = z.iso.datetime('Waktu belum benar').transform((value) => new Date(value));

export const localDay = z.iso
  .date('Tanggal belum benar')
  .refine((date) => date >= '2000-01-01' && date <= '2100-12-31', 'Tanggal belum benar');

export const queryFlag = z.enum(['true', 'false']).transform((value) => value === 'true');
