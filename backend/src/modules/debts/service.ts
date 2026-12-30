import type { Customer, DebtRecordType, Prisma, PrismaClient } from '../../../generated/prisma/client.js';
import { AppError, notFound } from '../../lib/errors.js';
import { newId } from '../../lib/id.js';
import { checkOccurredAt, hashPayload, matchReplay, retryOnDuplicate } from '../../lib/idempotency.js';
import { inTransaction, type Tx } from '../../lib/prisma.js';
import { startOfDay } from '../../lib/time.js';
import { decodeCursor, encodeCursor } from '../../lib/validation.js';
import type { Session } from '../auth/service.js';
import type { AdjustmentInput, ListDebtRecordsInput, PaymentInput } from '../customers/schema.js';
import { occurredCursorSchema } from '../transactions/schema.js';
import { canVoid, voidError } from '../transactions/void-rules.js';
import { DebtLedger, presentBalance } from './ledger.js';

const person = { select: { id: true, name: true } };
const withPeople = { customer: person, createdBy: person, voidedBy: person } satisfies Prisma.DebtRecordInclude;
type Row = Prisma.DebtRecordGetPayload<{ include: typeof withPeople }>;

interface RecordInput {
  type: DebtRecordType;
  clientRef: string;
  occurredAt: Date;
  amount: number;
  note: string | null;
  allowOverpay: boolean;
}

/** Catatan kasbon di luar penjualan: pembayaran, utang lama, dan hapus utang. */
export class DebtService {
  constructor(private readonly prisma: PrismaClient) {}

  pay(session: Session, customerId: string, input: PaymentInput, rawOccurredAt: string) {
    return this.record(session, customerId, { ...input, type: 'PAYMENT' }, rawOccurredAt);
  }

  adjust(session: Session, customerId: string, input: AdjustmentInput, rawOccurredAt: string) {
    return this.record(session, customerId, { ...input, allowOverpay: false }, rawOccurredAt);
  }

  async list(session: Session, query: ListDebtRecordsInput) {
    const { timezone } = session.user.warung;
    const after = query.cursor ? decodeCursor(occurredCursorSchema, query.cursor) : null;
    const rows = await this.prisma.debtRecord.findMany({
      where: {
        ...visibleTo(session),
        ...(query.type ? { type: query.type } : {}),
        ...(query.customerId ? { customerId: query.customerId } : {}),
        occurredAt: {
          ...(query.from ? { gte: startOfDay(query.from, timezone) } : {}),
          ...(query.to ? { lt: startOfDay(query.to, timezone, 1) } : {}),
        },
        ...(after ? { OR: [{ occurredAt: { lt: after.occurredAt } }, { occurredAt: after.occurredAt, id: { lt: after.id } }] } : {}),
      },
      orderBy: [{ occurredAt: 'desc' }, { id: 'desc' }],
      take: query.limit + 1,
      include: withPeople,
    });
    const page = rows.slice(0, query.limit);
    const last = page.at(-1);
    return {
      data: page.map((row) => present(row, session)),
      meta: {
        nextCursor: rows.length > query.limit && last ? encodeCursor({ occurredAt: last.occurredAt.toISOString(), id: last.id }) : null,
      },
    };
  }

  async void(session: Session, id: string, reason: string) {
    const customer = await inTransaction(this.prisma, async (tx) => {
      const found = await tx.debtRecord.findFirst({ where: { id, ...visibleTo(session) }, select: { customerId: true } });
      if (!found) throw notFound();
      const locked = await DebtLedger.lock(tx, session.warungId, found.customerId);
      const record = await tx.debtRecord.findUniqueOrThrow({ where: { id } });
      if (record.status === 'VOIDED') return locked;
      const error = voidError({ kind: 'DEBT', ...record }, session);
      if (error) throw error;
      // Status lebih dulu, supaya `lastPaymentAt` tidak lagi menghitung catatan ini.
      await tx.debtRecord.update({
        where: { id },
        data: { status: 'VOIDED', voidedById: session.userId, voidedAt: new Date(), voidReason: reason },
      });
      return DebtLedger.post(tx, locked, {
        amount: -signed(record.type, record.amount),
        source: { debtRecordId: id },
        occurredAt: record.occurredAt,
        isReversal: true,
      });
    });
    return { data: await this.get(session, id), meta: { customer: presentBalance(customer) } };
  }

  private async get(session: Session, id: string) {
    return present(await this.prisma.debtRecord.findUniqueOrThrow({ where: { id }, include: withPeople }), session);
  }

  private async record(session: Session, customerId: string, input: RecordInput, rawOccurredAt: string) {
    const { warungId, userId } = session;
    const { type, clientRef, amount, note } = input;
    const payloadHash = hashPayload({ type, customerId, occurredAt: rawOccurredAt, amount, note });
    const findReplay = async (db: Tx) =>
      matchReplay(await db.debtRecord.findUnique({ where: { warungId_clientRef: { warungId, clientRef } } }), payloadHash, session);

    const result = await retryOnDuplicate(() =>
      inTransaction(this.prisma, async (tx): Promise<{ id: string; replayed: boolean; customer: Customer }> => {
        const customer = await DebtLedger.lock(tx, warungId, customerId);
        const doneId = await findReplay(tx);
        if (doneId) return { id: doneId, replayed: true, customer };

        const occurredAt = checkOccurredAt(input.occurredAt);
        if (type === 'OPENING' && customer.archivedAt) throw new AppError('CUSTOMER_ARCHIVED', 422, { customerId });
        if (type !== 'OPENING' && !input.allowOverpay && amount > customer.debtBalance) {
          throw new AppError('AMOUNT_EXCEEDS_DEBT', 409, { debtBalance: customer.debtBalance });
        }
        const id = newId();
        await tx.debtRecord.create({
          data: { id, warungId, customerId, type, clientRef, payloadHash, amount, occurredAt, note, createdById: userId },
        });
        // Pelanggan yang diarsipkan otomatis aktif lagi saat membayar.
        if (customer.archivedAt) await tx.customer.update({ where: { id: customerId }, data: { archivedAt: null } });
        const updated = await DebtLedger.post(tx, customer, { amount: signed(type, amount), source: { debtRecordId: id }, occurredAt });
        return { id, replayed: false, customer: updated };
      }),
    );
    return { data: await this.get(session, result.id), meta: { replayed: result.replayed, customer: presentBalance(result.customer) } };
  }
}

const signed = (type: DebtRecordType, amount: number) => (type === 'OPENING' ? amount : -amount);

const visibleTo = (session: Session) => ({
  warungId: session.warungId,
  ...(session.role === 'OWNER' ? {} : { createdById: session.userId }),
});

const present = (row: Row, session: Session) => ({
  id: row.id,
  clientRef: row.clientRef,
  type: row.type,
  status: row.status,
  customer: row.customer,
  amount: row.amount,
  occurredAt: row.occurredAt.toISOString(),
  note: row.note,
  createdBy: row.createdBy,
  canVoid: canVoid({ kind: 'DEBT', ...row }, session),
  void: row.voidedAt && { at: row.voidedAt.toISOString(), by: row.voidedBy, reason: row.voidReason },
});
