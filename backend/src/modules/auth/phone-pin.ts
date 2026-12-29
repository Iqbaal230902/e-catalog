import argon2 from 'argon2';
import { z } from 'zod';
import { AppError } from '../../lib/errors.js';

const PHONE_MESSAGE = 'Nomor HP belum benar';

/** Menerima 08…, 62…, +62…, spasi, dan tanda hubung. Hasilnya selalu +62…, atau null jika salah. */
export function normalizePhone(input: string): string | null {
  const digits = input.replace(/[\s-]/g, '');
  const match = /^(?:\+62|62|0)(8\d{8,11})$/.exec(digits);
  return match ? `+62${match[1]}` : null;
}

export const phoneSchema = z.string(PHONE_MESSAGE).transform((value, ctx) => {
  const phone = normalizePhone(value);
  if (phone) return phone;
  ctx.addIssue({ code: 'custom', message: PHONE_MESSAGE });
  return z.NEVER;
});

export const pinSchema = z.string('PIN harus 6 digit').regex(/^\d{6}$/, 'PIN harus 6 digit');

/** Angka sama semua, urutan naik/turun (termasuk lewat 9 ke 0), atau akhir nomor HP. */
export function isWeakPin(pin: string, phone: string): boolean {
  const digits = [...pin].map(Number);
  const steps = digits.slice(1).map((digit, i) => (digit - (digits[i] ?? 0) + 10) % 10);
  const sameStep = steps.every((step) => step === steps[0]);
  return (sameStep && [0, 1, 9].includes(steps[0] ?? 0)) || phone.endsWith(pin);
}

export function assertStrongPin(pin: string, phone: string): void {
  if (isWeakPin(pin, phone)) throw new AppError('WEAK_PIN', 400);
}

export const hashPin = (pin: string) => argon2.hash(pin, { type: argon2.argon2id });

let dummyHash: Promise<string> | undefined;

/** Tanpa hash (nomor tidak terdaftar) tetap memakan waktu yang sama. */
export async function verifyPin(pin: string, hash: string | null): Promise<boolean> {
  dummyHash ??= hashPin('dummy');
  const valid = await argon2.verify(hash ?? (await dummyHash), pin);
  return hash !== null && valid;
}
