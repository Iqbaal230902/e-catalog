import { randomInt } from 'node:crypto';
import { hashPin } from '../../src/modules/auth/phone-pin.js';
import { buildApp, call, prisma } from './app.js';

export const PIN = '482913';
let staffPinHash: Promise<string> | undefined;

export const randomPhone = () => `+628${randomInt(1_000_000_000, 9_999_999_999)}`;

interface AuthBody {
  accessToken: string;
  refreshToken: string;
  user: { id: string; phone: string };
  warung: { id: string };
}

export interface Account {
  token: string;
  refreshToken: string;
  userId: string;
  warungId: string;
  phone: string;
}

type App = ReturnType<typeof buildApp>;

const toAccount = (body: unknown): Account => {
  const { data } = body as { data: AuthBody };
  return {
    token: data.accessToken,
    refreshToken: data.refreshToken,
    userId: data.user.id,
    warungId: data.warung.id,
    phone: data.user.phone,
  };
};

export async function registerOwner(app: App, timezone = 'Asia/Jakarta'): Promise<Account> {
  const res = await call(app, 'post', '/auth/register')
    .send({ warungName: 'Warung Tes', name: 'Pemilik', phone: randomPhone(), pin: PIN, timezone })
    .expect(201);
  return toAccount(res.body);
}

export async function login(app: App, phone: string, pin = PIN): Promise<Account> {
  const res = await call(app, 'post', '/auth/login').send({ phone, pin }).expect(200);
  return toAccount(res.body);
}

/** Endpoint /staff baru ada di Sprint 5, jadi penjaga dibuat langsung di database. */
export async function createStaff(app: App, warungId: string, mustChangePin = false): Promise<Account> {
  const phone = randomPhone();
  staffPinHash ??= hashPin(PIN);
  await prisma.user.create({
    data: { warungId, name: 'Penjaga', phone, pinHash: await staffPinHash, role: 'STAFF', mustChangePin },
  });
  return login(app, phone);
}

/** Bagian error dari respons. */
export const errorOf = (res: { body: unknown }) =>
  (res.body as { error: { code: string; details: Record<string, unknown> } }).error;
