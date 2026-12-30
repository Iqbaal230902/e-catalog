import { createHash } from 'node:crypto';
import { AppError } from './errors.js';
import { isUniqueViolation } from './prisma.js';

/** Hash isi kiriman HP. Urutan kunci tidak berpengaruh, dan field kosong sama dengan `null`. */
export function hashPayload(payload: Record<string, unknown>): string {
  return createHash('sha256').update(JSON.stringify(canonical(payload))).digest('hex');
}

function canonical(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(canonical);
  if (value === null || typeof value !== 'object') return value ?? null;
  return Object.fromEntries(
    Object.entries(value)
      .filter(([, item]) => item !== undefined && item !== null)
      .sort(([a], [b]) => (a < b ? -1 : 1))
      .map(([key, item]) => [key, canonical(item)]),
  );
}

interface Recorded {
  id: string;
  payloadHash: string;
  createdById: string;
}

/** Catatan dengan `clientRef` yang sama: `null` jika belum ada, error jika isinya berbeda. */
export function matchReplay(found: Recorded | null, payloadHash: string, viewer: { userId: string; role: string }) {
  if (!found) return null;
  const isVisible = viewer.role === 'OWNER' || found.createdById === viewer.userId;
  if (found.payloadHash !== payloadHash || !isVisible) throw new AppError('IDEMPOTENCY_CONFLICT', 409);
  return found.id;
}

/** Dua kiriman bersamaan: yang kalah cepat membaca hasil yang menang. */
export async function retryOnDuplicate<T>(run: () => Promise<T>): Promise<T> {
  try {
    return await run();
  } catch (error) {
    if (!isUniqueViolation(error)) throw error;
    return run();
  }
}

const MAX_AGE_MS = 30 * 86_400_000;

/** Waktu di masa depan (jam HP maju) diganti waktu server. Terlalu lama ditolak. */
export function checkOccurredAt(occurredAt: Date, now = new Date()): Date {
  if (now.getTime() - occurredAt.getTime() > MAX_AGE_MS) throw new AppError('OCCURRED_AT_TOO_OLD', 422);
  return occurredAt > now ? now : occurredAt;
}
