import type { Customer, PrismaClient } from '../../../generated/prisma/client.js';
import { AppError, notFound } from '../../lib/errors.js';
import { inTransaction, isUniqueViolation } from '../../lib/prisma.js';
import { decodeCursor, encodeCursor } from '../../lib/validation.js';
import type { Session } from '../auth/service.js';
import { DebtLedger } from '../debts/ledger.js';
import { productCursorSchema, type ListProductsInput } from '../products/schema.js';
import { canVoid } from '../transactions/void-rules.js';
import { entryCursorSchema, type CreateCustomerInput, type UpdateCustomerInput } from './schema.js';

export class CustomerService {
  constructor(private readonly prisma: PrismaClient) {}

  /** Sinkronisasi ke HP, caranya sama dengan daftar barang. */
  async list({ warungId }: Session, { updatedAfter, cursor, limit, includeArchived }: ListProductsInput) {
    const serverTime = new Date().toISOString();
    const after = cursor ? decodeCursor(productCursorSchema, cursor) : null;
    const customers = await this.prisma.customer.findMany({
      where: {
        warungId,
        ...(includeArchived ? {} : { archivedAt: null }),
        ...(updatedAfter ? { updatedAt: { gt: updatedAfter } } : {}),
        ...(after ? { OR: [{ updatedAt: { gt: after.updatedAt } }, { updatedAt: after.updatedAt, id: { gt: after.id } }] } : {}),
      },
      orderBy: [{ updatedAt: 'asc' }, { id: 'asc' }],
      take: limit + 1,
    });
    const page = customers.slice(0, limit);
    const last = page.at(-1);
    return {
      data: page.map(presentCustomer),
      meta: {
        nextCursor:
          customers.length > limit && last ? encodeCursor({ updatedAt: last.updatedAt.toISOString(), id: last.id }) : null,
        serverTime,
      },
    };
  }

  async get({ warungId }: Session, id: string) {
    const customer = await this.prisma.customer.findFirst({ where: { id, warungId } });
    if (!customer) throw notFound();
    return presentCustomer(customer);
  }

  /** Id dibuat di HP, jadi pengiriman ulang tidak menghasilkan pelanggan ganda. */
  async create(session: Session, input: CreateCustomerInput) {
    if (session.role === 'STAFF') {
      if (!session.user.warung.staffCanGiveCredit) throw new AppError('CREDIT_NOT_ALLOWED', 403);
      if (input.debtLimit !== null) throw new AppError('FORBIDDEN', 403);
    }
    try {
      const customer = await this.prisma.customer.create({ data: { ...input, warungId: session.warungId } });
      return { isNew: true, data: presentCustomer(customer) };
    } catch (error) {
      if (!isUniqueViolation(error)) throw error;
      return { isNew: false, data: await this.get(session, input.id) };
    }
  }

  async update(session: Session, id: string, { archived, ...input }: UpdateCustomerInput) {
    return inTransaction(this.prisma, async (tx) => {
      const customer = await DebtLedger.lock(tx, session.warungId, id);
      let { archivedAt } = customer;
      if (archived === true) {
        if (customer.debtBalance !== 0) throw new AppError('CUSTOMER_HAS_BALANCE', 409, { debtBalance: customer.debtBalance });
        archivedAt ??= new Date();
      }
      if (archived === false) archivedAt = null;
      return presentCustomer(await tx.customer.update({ where: { id }, data: { ...input, archivedAt } }));
    });
  }

  /** Isi buku kasbon. Urut pencatatan, supaya `balanceAfter` selalu nyambung. */
  async entries(session: Session, customerId: string, { cursor, limit }: { cursor?: string; limit: number }) {
    await this.get(session, customerId);
    const before = cursor ? decodeCursor(entryCursorSchema, cursor).id : null;
    const source = { include: { createdBy: { select: { name: true } } } };
    const rows = await this.prisma.debtEntry.findMany({
      where: { customerId, ...(before === null ? {} : { id: { lt: before } }) },
      orderBy: { id: 'desc' },
      take: limit + 1,
      include: { transaction: source, debtRecord: source },
    });
    const page = rows.slice(0, limit);
    return {
      data: page.flatMap(({ transaction, debtRecord, ...entry }) => {
        const origin = transaction ?? debtRecord;
        if (!origin) return [];
        const rule = { ...origin, kind: transaction ? ('STOCK' as const) : ('DEBT' as const) };
        return {
          kind: origin.type,
          sourceId: origin.id,
          isReversal: entry.isReversal,
          amount: entry.amount,
          balanceAfter: entry.balanceAfter,
          occurredAt: entry.occurredAt.toISOString(),
          note: origin.note,
          createdByName: origin.createdBy.name,
          canVoid: !entry.isReversal && canVoid(rule, session),
        };
      }),
      meta: { nextCursor: rows.length > limit ? encodeCursor({ id: String(page.at(-1)?.id) }) : null },
    };
  }
}

/** Bentuk Customer di api-contract.md bagian 7. */
export const presentCustomer = (customer: Customer) => ({
  id: customer.id,
  name: customer.name,
  phone: customer.phone,
  note: customer.note,
  debtLimit: customer.debtLimit,
  debtBalance: customer.debtBalance,
  debtSince: customer.debtSince?.toISOString() ?? null,
  lastPaymentAt: customer.lastPaymentAt?.toISOString() ?? null,
  archived: customer.archivedAt !== null,
  updatedAt: customer.updatedAt.toISOString(),
});
