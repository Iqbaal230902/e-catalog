import { z } from 'zod';

const schema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production'], 'wajib diisi: development, test, atau production'),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
  LOG_LEVEL: z.enum(['fatal', 'error', 'warn', 'info', 'debug', 'trace', 'silent']).default('info'),
  DATABASE_URL: z.string().startsWith('mysql://', 'harus diawali mysql://'),
  JWT_SECRET: z.string().min(32, 'minimal 32 karakter'),
  MIN_APP_VERSION: z.string().regex(/^\d+\.\d+\.\d+$/, 'harus berbentuk 1.2.3'),
  PUBLIC_URL: z.url({ protocol: /^https?$/ }).transform((url) => url.replace(/\/+$/, '')),
  UPLOAD_DIR: z.string().min(1).default('uploads'),
  TRUST_PROXY: z.coerce.number().int().min(0).default(0),
});

export type Env = z.infer<typeof schema>;

export function parseEnv(source: NodeJS.ProcessEnv): Env {
  const result = schema.safeParse(source);
  if (!result.success) {
    throw new Error(`Environment variable belum benar:\n${z.prettifyError(result.error)}`);
  }
  if (result.data.NODE_ENV === 'production' && result.data.JWT_SECRET.startsWith('hanya-untuk-pengembangan')) {
    throw new Error('JWT_SECRET contoh tidak boleh dipakai di production.');
  }
  return result.data;
}

/** Skrip yang hanya memakai database tidak perlu semua variabel server. */
export function parseDatabaseEnv(source: NodeJS.ProcessEnv): Pick<Env, 'NODE_ENV' | 'LOG_LEVEL' | 'DATABASE_URL'> {
  const result = schema.pick({ NODE_ENV: true, LOG_LEVEL: true, DATABASE_URL: true }).safeParse(source);
  if (!result.success) {
    throw new Error(`Environment variable belum benar:\n${z.prettifyError(result.error)}`);
  }
  return result.data;
}
