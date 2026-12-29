import { setTimeout as sleep } from 'node:timers/promises';
import { PrismaMariaDb } from '@prisma/adapter-mariadb';
import { Prisma, PrismaClient } from '../../generated/prisma/client.js';

export type Tx = Prisma.TransactionClient;

export function createPrisma(databaseUrl: string): PrismaClient {
  return new PrismaClient({
    adapter: new PrismaMariaDb(databaseUrl),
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
      if (!hasPrismaCode(error, 'P2034') || attempt >= MAX_DEADLOCK_RETRIES) throw error;
      await sleep(20 + Math.random() * 80 * (attempt + 1));
    }
  }
}

function hasPrismaCode(error: unknown, code: string): boolean {
  return error instanceof Prisma.PrismaClientKnownRequestError && error.code === code;
}

/** Bentrok dengan kolom unik. */
export const isUniqueViolation = (error: unknown) => hasPrismaCode(error, 'P2002');
