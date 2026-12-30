import { setTimeout as sleep } from 'node:timers/promises';
import { PrismaMariaDb } from '@prisma/adapter-mariadb';
import { Prisma, PrismaClient } from '../../generated/prisma/client.js';

export type Tx = Prisma.TransactionClient;

/** Batas menunggu koneksi. Bawaan driver jauh lebih lama daripada kesabaran HP (5 detik). */
const ACQUIRE_TIMEOUT_MS = 4_000;

export function createPrisma(databaseUrl: string): PrismaClient {
  const url = new URL(databaseUrl);
  if (!url.searchParams.has('acquireTimeout')) url.searchParams.set('acquireTimeout', String(ACQUIRE_TIMEOUT_MS));
  return new PrismaClient({
    adapter: new PrismaMariaDb(url.toString()),
    // Pesan error tanpa isi query, supaya nomor HP dan data pelanggan tidak masuk log.
    errorFormat: 'minimal',
  });
}

const MAX_DEADLOCK_RETRIES = 3;

/** Transaksi database standar: READ COMMITTED, 10 detik, diulang jika deadlock. */
export async function inTransaction<T>(prisma: PrismaClient, fn: (tx: Tx) => Promise<T>): Promise<T> {
  for (let attempt = 0; ; attempt++) {
    try {
      return await prisma.$transaction(fn, {
        isolationLevel: Prisma.TransactionIsolationLevel.ReadCommitted,
        timeout: 10_000,
        maxWait: 5_000,
      });
    } catch (error) {
      if (!isDeadlock(error) || attempt >= MAX_DEADLOCK_RETRIES) throw error;
      await sleep(20 + Math.random() * 80 * (attempt + 1));
    }
  }
}

/** Deadlock di raw SQL (penguncian baris) dilaporkan sebagai error umum dengan nomor MySQL 1213. */
function isDeadlock(error: unknown): boolean {
  if (hasPrismaCode(error, 'P2034')) return true;
  return hasPrismaCode(error, 'P2010') && error instanceof Error && /\b1213\b|deadlock/i.test(`${error.message} ${JSON.stringify((error as { meta?: unknown }).meta)}`);
}

function hasPrismaCode(error: unknown, code: string): boolean {
  return error instanceof Prisma.PrismaClientKnownRequestError && error.code === code;
}

// Database tidak terjangkau, koneksi habis, atau transaksi tidak kebagian giliran.
const UNAVAILABLE_CODES = new Set(['P1000', 'P1001', 'P1002', 'P1008', 'P1017', 'P2024', 'P2028']);

export function isDatabaseUnavailable(error: unknown): boolean {
  if (error instanceof Prisma.PrismaClientInitializationError) return true;
  if (!(error instanceof Prisma.PrismaClientKnownRequestError)) return false;
  // Driver mariadb melaporkan kegagalan mengambil koneksi sebagai error umum bernomor 45028.
  return UNAVAILABLE_CODES.has(error.code) || (error.code === 'P2039' && error.message.includes('45028'));
}

/** Bentrok dengan kolom unik. */
export const isUniqueViolation = (error: unknown) => hasPrismaCode(error, 'P2002');
