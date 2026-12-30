import type { Customer } from '../../../generated/prisma/client.js';
import { invalidFields, notFound } from '../../lib/errors.js';
import type { Tx } from '../../lib/prisma.js';

const MAX_BALANCE = 2_000_000_000;

interface DebtChange {
  /** Positif menambah utang. */
  amount: number;
  source: { transactionId: string } | { debtRecordId: string };
  /** Waktu kejadian aslinya, dipakai untuk `debtSince`. */
  occurredAt: Date;
  isReversal?: boolean;
}

/** Satu-satunya tempat yang mengubah saldo kasbon (CLAUDE.md aturan 8). */
export const DebtLedger = {
  /** Selalu dikunci setelah barang. Milik warung lain dianggap tidak ada. */
  async lock(tx: Tx, warungId: string, customerId: string): Promise<Customer> {
    await tx.$queryRaw`SELECT id FROM Customer WHERE id = ${customerId} AND warungId = ${warungId} FOR UPDATE`;
    const customer = await tx.customer.findFirst({ where: { id: customerId, warungId } });
    if (!customer) throw notFound();
    return customer;
  },

  async post(tx: Tx, customer: Customer, { amount, source, occurredAt, isReversal = false }: DebtChange): Promise<Customer> {
    const debtBalance = customer.debtBalance + amount;
    if (Math.abs(debtBalance) > MAX_BALANCE) throw invalidFields({ amount: 'Saldo kasbon terlalu besar' });
    await tx.debtEntry.create({
      data: {
        customerId: customer.id,
        ...source,
        amount,
        balanceAfter: debtBalance,
        isReversal,
        occurredAt: isReversal ? new Date() : occurredAt,
      },
    });
    const debtSince = debtBalance <= 0 ? null : customer.debtBalance > 0 ? customer.debtSince : occurredAt;
    const lastPayment = await tx.debtRecord.aggregate({
      where: { customerId: customer.id, type: 'PAYMENT', status: 'POSTED' },
      _max: { occurredAt: true },
    });
    return tx.customer.update({
      where: { id: customer.id },
      data: { debtBalance, debtSince, lastPaymentAt: lastPayment._max.occurredAt },
    });
  },
};

/** Bentuk `meta.customer` di kontrak. */
export const presentBalance = (customer: Customer | null) =>
  customer && {
    id: customer.id,
    debtBalance: customer.debtBalance,
    debtSince: customer.debtSince?.toISOString() ?? null,
  };
