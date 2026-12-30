import type { TransactionStatus, TransactionType, DebtRecordType } from '../../../generated/prisma/client.js';
import { AppError } from '../../lib/errors.js';
import { localDate } from '../../lib/time.js';
import type { Session } from '../auth/service.js';

const OWNER_LIMIT_MS = 30 * 86_400_000;
const NEVER = new Set<string>(['OPENING', 'ADJUSTMENT']);
const STAFF_ALLOWED = new Set<string>(['SALE', 'WASTE', 'PAYMENT']);

interface Voidable {
  kind: 'STOCK' | 'DEBT';
  type: TransactionType | DebtRecordType;
  status: TransactionStatus;
  createdById: string;
  createdAt: Date;
}

/** Alasan tidak bisa dibatalkan, atau `null`. Batas waktu dihitung dari `createdAt`. */
export function voidError(record: Voidable, session: Session, now = new Date()): AppError | null {
  if (record.kind === 'STOCK' && NEVER.has(record.type)) return new AppError('NOT_VOIDABLE', 409, { reason: 'TYPE' });
  const tooOld = () => new AppError('NOT_VOIDABLE', 409, { reason: 'TOO_OLD' });
  if (session.role === 'OWNER') return now.getTime() - record.createdAt.getTime() > OWNER_LIMIT_MS ? tooOld() : null;
  if (!STAFF_ALLOWED.has(record.type) || record.createdById !== session.userId) return new AppError('FORBIDDEN', 403);
  const { timezone } = session.user.warung;
  return localDate(record.createdAt, timezone) === localDate(now, timezone) ? null : tooOld();
}

export const canVoid = (record: Voidable, session: Session) =>
  record.status === 'POSTED' && voidError(record, session) === null;
