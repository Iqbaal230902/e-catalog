import { Prisma } from '../../generated/prisma/client.js';

type Input = Prisma.Decimal | string;

/** Qty: 3 desimal, setengah ke atas. Lihat schema.md bagian 5.5. */
export function roundQty(value: Input): Prisma.Decimal {
  return new Prisma.Decimal(value).toDecimalPlaces(3, Prisma.Decimal.ROUND_HALF_UP);
}
