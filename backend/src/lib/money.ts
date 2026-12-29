import { Prisma } from '../../generated/prisma/client.js';

type Input = Prisma.Decimal | string;

/** Uang: Rupiah bulat, setengah ke atas. Lihat schema.md bagian 5.5. */
export function roundRupiah(value: Input): number {
  return new Prisma.Decimal(value).toDecimalPlaces(0, Prisma.Decimal.ROUND_HALF_UP).toNumber();
}

/** Modal per satuan dasar: 4 desimal, setengah ke atas. */
export function roundCost(value: Input): Prisma.Decimal {
  return new Prisma.Decimal(value).toDecimalPlaces(4, Prisma.Decimal.ROUND_HALF_UP);
}
