import type { Account } from './accounts.js';
import { buildApp, call } from './app.js';

export interface UnitBody {
  id: string;
  name: string;
  factor: string;
  isBase: boolean;
  sellPrice: number;
  barcode: string | null;
  archived: boolean;
}

export interface ProductBody {
  id: string;
  name: string;
  categoryId: string | null;
  minStock: string;
  stockQty: string;
  stockStatus: string;
  nearestExpiry: string | null;
  avgCost: string | null;
  imageUrl: string | null;
  archived: boolean;
  updatedAt: string;
  units: UnitBody[];
}

export const cabai = (name: string, extra: object = {}) => ({
  name,
  kind: 'FRESH',
  freshDays: 4,
  minStock: '1',
  baseUnit: { name: 'kg', sellPrice: 60000, barcode: null },
  units: [{ name: 'ons', factor: '0.1', sellPrice: 6500, barcode: null }],
  ...extra,
});

export const kemasan = (name: string, extra: object = {}) => ({
  name,
  kind: 'PACKAGED',
  baseUnit: { name: 'pcs', sellPrice: 3500 },
  ...extra,
});

export const productOf = (res: { body: unknown }) => (res.body as { data: ProductBody }).data;

export const createProduct = async (app: ReturnType<typeof buildApp>, account: Account, body: object) =>
  productOf(await call(app, 'post', '/products', account.token).send(body).expect(201));
