import { Prisma, type PrismaClient } from '../../../generated/prisma/client.js';
import { isoDate, localDate, offsetOf, shiftDate, startOfDay } from '../../lib/time.js';
import { decodeCursor, encodeCursor } from '../../lib/validation.js';
import type { Session } from '../auth/service.js';
import { stockStatus } from '../products/presenter.js';
import { pageCursorSchema, type ProductReportInput, type RangeInput } from './schema.js';

const DAY_MS = 86_400_000;
/** Barang segar diperingatkan sehari sebelum kedaluwarsa. */
const FRESH_ALERT_DAYS = 1;

/** SUM di MySQL menghasilkan desimal atau NULL. */
const int = (value: unknown) => Number(value ?? 0);
type Row<K extends string> = Record<K, unknown>;

/** Hanya membaca. Rumusnya di prd-backend.md bagian 9. */
export class ReportService {
  constructor(private readonly prisma: PrismaClient) {}

  async dashboard(session: Session) {
    const { warungId, userId } = session;
    const { timezone } = session.user.warung;
    const isOwner = session.role === 'OWNER';
    const now = new Date();
    const date = localDate(now, timezone);
    const [start, end, yesterday] = [startOfDay(date, timezone), startOfDay(date, timezone, 1), startOfDay(date, timezone, -1)];
    const mine = isOwner ? Prisma.empty : Prisma.sql`AND createdById = ${userId}`;

    const [[totals], [payments], [stock], debt, batches] = await Promise.all([
      this.prisma.$queryRaw<Row<'amount' | 'count' | 'paid' | 'debt' | 'cost' | 'waste' | 'yesterday'>[]>`
        SELECT SUM(IF(type = 'SALE' AND occurredAt >= ${start}, totalAmount, 0)) AS amount,
          SUM(type = 'SALE' AND occurredAt >= ${start}) AS count,
          SUM(IF(type = 'SALE' AND occurredAt >= ${start}, paidAmount, 0)) AS paid,
          SUM(IF(type = 'SALE' AND occurredAt >= ${start}, debtAmount, 0)) AS debt,
          SUM(IF(type = 'SALE' AND occurredAt >= ${start}, totalCost, 0)) AS cost,
          SUM(IF(type = 'WASTE' AND occurredAt >= ${start}, totalCost, 0)) AS waste,
          SUM(IF(type = 'SALE' AND occurredAt < ${start}, totalAmount, 0)) AS yesterday
        FROM StockTransaction
        WHERE warungId = ${warungId} AND status = 'POSTED' AND type IN ('SALE', 'WASTE')
          AND occurredAt >= ${yesterday} AND occurredAt < ${end} ${mine}`,
      this.prisma.$queryRaw<Row<'amount'>[]>`
        SELECT SUM(amount) AS amount FROM DebtRecord
        WHERE warungId = ${warungId} AND status = 'POSTED' AND type = 'PAYMENT'
          AND occurredAt >= ${start} AND occurredAt < ${end} ${mine}`,
      this.prisma.$queryRaw<Row<'value' | 'out' | 'low'>[]>`
        SELECT SUM(GREATEST(stockQty, 0) * avgCost) AS value, SUM(stockQty <= 0) AS \`out\`,
          SUM(stockQty > 0 AND stockQty <= minStock) AS low
        FROM Product WHERE warungId = ${warungId} AND archivedAt IS NULL`,
      this.prisma.customer.aggregate({ where: { warungId, debtBalance: { gt: 0 } }, _sum: { debtBalance: true }, _count: true }),
      this.expiring(session),
    ]);
    const amount = int(totals?.amount);
    return {
      data: {
        date,
        sales: { amount, count: int(totals?.count), yesterdayAmount: int(totals?.yesterday), creditAmount: int(totals?.debt) },
        cashIn: int(totals?.paid) + int(payments?.amount),
        debt: isOwner ? { total: debt._sum.debtBalance ?? 0, customerCount: debt._count } : null,
        grossProfit: isOwner ? amount - int(totals?.cost) : null,
        wasteCost: isOwner ? int(totals?.waste) : null,
        stockValue: isOwner ? Math.round(int(stock?.value)) : null,
        counts: {
          out: int(stock?.out),
          low: int(stock?.low),
          expiring: batches.filter((batch) => batch.daysLeft >= 0).length,
          expired: batches.filter((batch) => batch.daysLeft < 0).length,
        },
      },
      meta: { serverTime: now.toISOString() },
    };
  }

  async expiring({ warungId, user }: Session) {
    const { timezone, expiryAlertDays } = user.warung;
    const today = localDate(new Date(), timezone);
    const until = (days: number) => new Date(`${shiftDate(today, days)}T00:00:00.000Z`);
    const batches = await this.prisma.stockBatch.findMany({
      where: {
        qtyRemaining: { gt: 0 },
        OR: [
          { product: { warungId, archivedAt: null, kind: 'FRESH' }, expiresOn: { lte: until(FRESH_ALERT_DAYS) } },
          { product: { warungId, archivedAt: null, kind: 'PACKAGED' }, expiresOn: { lte: until(expiryAlertDays) } },
        ],
      },
      orderBy: [{ expiresOn: 'asc' }, { receivedAt: 'asc' }, { id: 'asc' }],
      include: { product: { select: { name: true, units: { where: { isBase: true }, select: { name: true } } } } },
    });
    return batches.flatMap(({ expiresOn, ...batch }) =>
      expiresOn
        ? [
            {
              productId: batch.productId,
              productName: batch.product.name,
              batchId: batch.id,
              qtyRemaining: batch.qtyRemaining.toFixed(3),
              baseUnit: batch.product.units[0]?.name ?? '',
              receivedAt: batch.receivedAt.toISOString(),
              expiresOn: isoDate(expiresOn),
              daysLeft: Math.round((expiresOn.getTime() - Date.parse(today)) / DAY_MS),
            },
          ]
        : [],
    );
  }

  async restock({ warungId }: Session) {
    const now = Date.now();
    const weekAgo = new Date(now - 7 * DAY_MS);
    const [products, sales] = await Promise.all([
      this.prisma.product.findMany({
        where: { warungId, archivedAt: null },
        include: { units: { where: { isBase: true }, select: { name: true } } },
      }),
      this.prisma.$queryRaw<{ productId: string; week: Prisma.Decimal | null }[]>`
        SELECT i.productId, SUM(IF(t.occurredAt >= ${weekAgo}, i.qtyBase, 0)) AS week
        FROM StockTransaction t JOIN StockTransactionItem i ON i.transactionId = t.id
        WHERE t.warungId = ${warungId} AND t.status = 'POSTED' AND t.type = 'SALE'
          AND t.occurredAt >= ${new Date(now - 30 * DAY_MS)}
        GROUP BY i.productId`,
    ]);
    const sold = new Map(sales.map((row) => [row.productId, new Prisma.Decimal(row.week ?? 0)]));
    const order = { OUT: 0, LOW: 1, SOON: 2 };

    return products
      .flatMap((product) => {
        const { stockQty, minStock } = product;
        const week = sold.get(product.id);
        const age = Math.ceil((now - product.createdAt.getTime()) / DAY_MS);
        const daily = (week ?? new Prisma.Decimal(0)).div(Math.min(7, Math.max(1, age)));
        const status = stockStatus(stockQty, minStock);
        const reason =
          status === 'OUT'
            ? minStock.gt(0) || week
              ? ('OUT' as const)
              : null
            : status === 'LOW'
              ? ('LOW' as const)
              : stockQty.lt(daily)
                ? ('SOON' as const)
                : null;
        if (!reason) return [];
        const days = product.kind === 'FRESH' ? Math.min(product.freshDays ?? 2, 2) : 7;
        const target = Prisma.Decimal.max(minStock.mul(2), daily.mul(days));
        const suggested = Prisma.Decimal.max(1, target.sub(Prisma.Decimal.max(stockQty, 0)).ceil());
        return [
          {
            productId: product.id,
            productName: product.name,
            kind: product.kind,
            baseUnit: product.units[0]?.name ?? '',
            stockQty: stockQty.toFixed(3),
            minStock: minStock.toFixed(3),
            avgDailySales: daily.toFixed(3),
            suggestedQty: suggested.toFixed(3),
            reason,
          },
        ];
      })
      .sort((a, b) => order[a.reason] - order[b.reason] || a.productName.localeCompare(b.productName, 'id'));
  }

  async summary({ warungId, user }: Session, { from, to }: RangeInput) {
    const { timezone } = user.warung;
    const [start, end] = [startOfDay(from, timezone), startOfDay(to, timezone, 1)];
    const offset = offsetOf(timezone);
    const [days, reasons, debts] = await Promise.all([
      this.prisma.$queryRaw<(Row<'count' | 'amount' | 'cost' | 'paid' | 'debt'> & { date: string; type: string })[]>`
        SELECT DATE_FORMAT(CONVERT_TZ(occurredAt, '+00:00', ${offset}), '%Y-%m-%d') AS date, type, COUNT(*) AS count,
          SUM(totalAmount) AS amount, SUM(totalCost) AS cost, SUM(paidAmount) AS paid, SUM(debtAmount) AS debt
        FROM StockTransaction
        WHERE warungId = ${warungId} AND status = 'POSTED' AND type IN ('SALE', 'WASTE', 'PURCHASE', 'ADJUSTMENT')
          AND occurredAt >= ${start} AND occurredAt < ${end}
        GROUP BY date, type`,
      this.prisma.$queryRaw<(Row<'cost'> & { reason: string })[]>`
        SELECT i.wasteReason AS reason, SUM(i.costTotal) AS cost
        FROM StockTransaction t JOIN StockTransactionItem i ON i.transactionId = t.id
        WHERE t.warungId = ${warungId} AND t.status = 'POSTED' AND t.type = 'WASTE'
          AND t.occurredAt >= ${start} AND t.occurredAt < ${end}
        GROUP BY i.wasteReason ORDER BY cost DESC, reason`,
      this.prisma.$queryRaw<(Row<'amount'> & { type: string })[]>`
        SELECT type, SUM(amount) AS amount FROM DebtRecord
        WHERE warungId = ${warungId} AND status = 'POSTED' AND occurredAt >= ${start} AND occurredAt < ${end}
        GROUP BY type`,
    ]);
    const sum = (type: string, field: 'count' | 'amount' | 'cost' | 'paid' | 'debt', date?: string) =>
      days.filter((row) => row.type === type && (!date || row.date === date)).reduce((total, row) => total + int(row[field]), 0);
    const debtOf = (type: string) => int(debts.find((row) => row.type === type)?.amount);

    const salesAmount = sum('SALE', 'amount');
    const cogs = sum('SALE', 'cost');
    const wasteCost = sum('WASTE', 'cost');
    // `|| 0` supaya tidak menjadi -0.
    const adjustmentCost = -sum('ADJUSTMENT', 'cost') || 0;
    const writeOffAmount = debtOf('WRITE_OFF');
    const cashSales = sum('SALE', 'paid');
    const debtCollected = debtOf('PAYMENT');
    const daily = [];
    for (let date = from; date <= to; date = shiftDate(date, 1)) {
      const amount = sum('SALE', 'amount', date);
      daily.push({ date, salesAmount: amount, grossProfit: amount - sum('SALE', 'cost', date), wasteCost: sum('WASTE', 'cost', date) });
    }
    return {
      from,
      to,
      salesAmount,
      salesCount: sum('SALE', 'count'),
      cogs,
      grossProfit: salesAmount - cogs,
      wasteCost,
      adjustmentCost,
      writeOffAmount,
      netAfterLoss: salesAmount - cogs - wasteCost - adjustmentCost - writeOffAmount,
      creditSales: sum('SALE', 'debt'),
      cashSales,
      debtCollected,
      cashIn: cashSales + debtCollected,
      purchaseAmount: sum('PURCHASE', 'amount'),
      wasteByReason: reasons.map((row) => ({ reason: row.reason, cost: int(row.cost) })),
      daily,
    };
  }

  async products({ warungId, user }: Session, { from, to, sort, cursor, limit }: ProductReportInput) {
    const { timezone } = user.warung;
    const offset = cursor ? decodeCursor(pageCursorSchema, cursor).offset : 0;
    const order = {
      amount: Prisma.sql`salesAmount DESC`,
      profit: Prisma.sql`grossProfit DESC`,
      qty: Prisma.sql`qtySold DESC`,
      waste: Prisma.sql`wasteCost DESC`,
    }[sort];
    type ReportRow = Row<'salesAmount' | 'grossProfit' | 'wasteCost'> & {
      qtySold: Prisma.Decimal;
      wasteQty: Prisma.Decimal;
      productId: string;
      productName: string;
      baseUnit: string;
    };
    // Dijumlahkan dulu menurut transaksi di rentang ini. Kalau urutannya diserahkan ke MySQL,
    // ia mulai dari semua barang dan membaca seluruh riwayatnya.
    const rows = await this.prisma.$queryRaw<ReportRow[]>`
      SELECT p.id AS productId, p.name AS productName, u.name AS baseUnit,
        r.qtySold, r.salesAmount, r.grossProfit, r.wasteQty, r.wasteCost
      FROM (
        SELECT i.productId,
          SUM(IF(t.type = 'SALE', i.qtyBase, 0)) AS qtySold,
          SUM(IF(t.type = 'SALE', i.subtotal, 0)) AS salesAmount,
          SUM(IF(t.type = 'SALE', i.subtotal - i.costTotal, 0)) AS grossProfit,
          SUM(IF(t.type = 'WASTE', i.qtyBase, 0)) AS wasteQty,
          SUM(IF(t.type = 'WASTE', i.costTotal, 0)) AS wasteCost
        FROM StockTransaction t
          STRAIGHT_JOIN StockTransactionItem i ON i.transactionId = t.id
        WHERE t.warungId = ${warungId} AND t.status = 'POSTED' AND t.type IN ('SALE', 'WASTE')
          AND t.occurredAt >= ${startOfDay(from, timezone)} AND t.occurredAt < ${startOfDay(to, timezone, 1)}
        GROUP BY i.productId
      ) r
        JOIN Product p ON p.id = r.productId
        JOIN ProductUnit u ON u.productId = p.id AND u.isBase = TRUE
      ORDER BY ${order}, p.name, p.id
      LIMIT ${limit + 1} OFFSET ${offset}`;
    const qty = (value: Prisma.Decimal) => new Prisma.Decimal(value).toFixed(3);
    return {
      data: rows.slice(0, limit).map((row) => ({
        productId: row.productId,
        productName: row.productName,
        baseUnit: row.baseUnit,
        qtySold: qty(row.qtySold),
        salesAmount: int(row.salesAmount),
        grossProfit: int(row.grossProfit),
        wasteQty: qty(row.wasteQty),
        wasteCost: int(row.wasteCost),
      })),
      meta: { nextCursor: rows.length > limit ? encodeCursor({ offset: String(offset + limit) }) : null },
    };
  }
}
