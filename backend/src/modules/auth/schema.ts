import { z } from 'zod';
import { name } from '../../lib/validation.js';
import { phoneSchema, pinSchema } from './phone-pin.js';

export const registerSchema = z.strictObject({
  warungName: name(2, 100, 'Isi nama warung'),
  name: name(2, 80, 'Isi nama Anda'),
  phone: phoneSchema,
  pin: pinSchema,
  timezone: z.enum(['Asia/Jakarta', 'Asia/Makassar', 'Asia/Jayapura'], 'Pilih zona waktu'),
});
export type RegisterInput = z.output<typeof registerSchema>;

export const loginSchema = z.strictObject({ phone: phoneSchema, pin: pinSchema });
export type LoginInput = z.output<typeof loginSchema>;

export const refreshSchema = z.strictObject({ refreshToken: z.string().min(1).max(200) });

export const changePinSchema = z.strictObject({ currentPin: pinSchema, newPin: pinSchema });
export type ChangePinInput = z.output<typeof changePinSchema>;
