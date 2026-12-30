import { randomInt, randomUUID } from 'node:crypto';
import type { PrismaClient, RefreshToken, User, Warung } from '../../../generated/prisma/client.js';
import { AppError, invalidFields } from '../../lib/errors.js';
import { inTransaction, isUniqueViolation, type Tx } from '../../lib/prisma.js';
import { DEFAULT_CATEGORIES } from '../categories/default-categories.js';
import { assertStrongPin, hashPin, isWeakPin, verifyPin } from './phone-pin.js';
import type { ChangePinInput, LoginInput, RegisterInput } from './schema.js';
import { hashToken, newRefreshToken, REFRESH_TOKEN_MS, type AccessTokens } from './tokens.js';

const MAX_FAILED_ATTEMPTS = 5;
const LOCK_MS = 15 * 60 * 1000;
const ROTATION_GRACE_MS = 60 * 1000;

type UserWithWarung = User & { warung: Warung };

/** Pengguna yang sedang masuk, dibaca dari database pada setiap request. */
export interface Session {
  userId: string;
  familyId: string;
  warungId: string;
  role: User['role'];
  user: UserWithWarung;
}

export class AuthService {
  constructor(
    private readonly prisma: PrismaClient,
    private readonly tokens: AccessTokens,
  ) {}

  async register(input: RegisterInput) {
    assertStrongPin(input.pin, input.phone);
    const pinHash = await hashPin(input.pin);
    try {
      return await inTransaction(this.prisma, async (tx) => {
        const warung = await tx.warung.create({ data: { name: input.warungName, timezone: input.timezone } });
        const user = await tx.user.create({
          data: { warungId: warung.id, name: input.name, phone: input.phone, pinHash, role: 'OWNER' },
          include: { warung: true },
        });
        await tx.category.createMany({
          data: DEFAULT_CATEGORIES.map((name, sortOrder) => ({ warungId: warung.id, name, sortOrder })),
        });
        return this.openSession(tx, user);
      });
    } catch (error) {
      if (isUniqueViolation(error)) throw new AppError('PHONE_TAKEN', 409);
      throw error;
    }
  }

  async login({ phone, pin }: LoginInput) {
    const found = await this.prisma.user.findUnique({ where: { phone }, select: { id: true } });
    if (!found) {
      await verifyPin(pin, null);
      throw new AppError('INVALID_CREDENTIALS', 401);
    }
    // Error dikembalikan, bukan dilempar, supaya hitungan salah PIN tetap tersimpan.
    const result = await inTransaction(this.prisma, async (tx) => {
      const user = await lockUser(tx, found.id);
      const failure = await checkPin(tx, user, pin);
      if (failure) return failure;
      if (!user.isActive) return new AppError('ACCOUNT_INACTIVE', 403);
      return this.openSession(tx, user);
    });
    if (result instanceof AppError) throw result;
    return result;
  }

  async refresh(refreshToken: string) {
    const tokenHash = hashToken(refreshToken);
    const found = await this.prisma.refreshToken.findUnique({ where: { tokenHash }, select: { userId: true } });
    if (!found) throw new AppError('SESSION_EXPIRED', 401);

    const result = await inTransaction(this.prisma, async (tx) => {
      const user = await lockUser(tx, found.userId);
      const token = await tx.refreshToken.findUniqueOrThrow({ where: { tokenHash } });
      const now = Date.now();
      if (!user.isActive) return new AppError('ACCOUNT_INACTIVE', 403);
      if (token.revokedAt || (await successorUsed(tx, token, now))) {
        // Token yang sudah diganti dipakai lagi: anggap dicuri, akhiri seluruh sesi ini.
        await revokeFamily(tx, user.id, token.familyId);
        return new AppError('SESSION_EXPIRED', 401);
      }
      if (token.expiresAt.getTime() <= now) return new AppError('SESSION_EXPIRED', 401);
      if (!token.rotatedAt) {
        await tx.refreshToken.update({ where: { id: token.id }, data: { rotatedAt: new Date(now) } });
      } else if (now - token.rotatedAt.getTime() > ROTATION_GRACE_MS) {
        // Respons rotasi sebelumnya tidak pernah sampai ke HP. Pengganti yang hilang tidak boleh dipakai lagi.
        await tx.refreshToken.updateMany({ where: { ...successorsOf(token), revokedAt: null }, data: { revokedAt: new Date(now) } });
      }
      return this.issueTokens(tx, user.id, token.familyId);
    });
    if (result instanceof AppError) throw result;
    return result;
  }

  async logout(session: Session, refreshToken: string): Promise<void> {
    await inTransaction(this.prisma, async (tx) => {
      await lockUser(tx, session.userId);
      const token = await tx.refreshToken.findFirst({
        where: { tokenHash: hashToken(refreshToken), userId: session.userId },
      });
      await revokeFamily(tx, session.userId, session.familyId);
      if (token) await revokeFamily(tx, session.userId, token.familyId);
    });
  }

  /** Memeriksa access token, lalu membaca pengguna, peran, dan warung dari database. */
  async authenticate(accessToken: string): Promise<Session> {
    const { userId, familyId } = await this.tokens.verify(accessToken);
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      include: {
        warung: true,
        refreshTokens: { where: { familyId, revokedAt: null, expiresAt: { gt: new Date() } }, take: 1, select: { id: true } },
      },
    });
    if (!user) throw new AppError('SESSION_EXPIRED', 401);
    if (!user.isActive) throw new AppError('ACCOUNT_INACTIVE', 403);
    if (user.refreshTokens.length === 0) throw new AppError('SESSION_EXPIRED', 401);
    return { userId, familyId, warungId: user.warungId, role: user.role, user };
  }

  async changePin(session: Session, { currentPin, newPin }: ChangePinInput): Promise<void> {
    const failure = await inTransaction(this.prisma, async (tx) => {
      const user = await lockUser(tx, session.userId);
      const pinFailure = await checkPin(tx, user, currentPin);
      if (pinFailure) return pinFailure;
      if (newPin === currentPin) return invalidFields({ newPin: 'PIN baru harus berbeda dari PIN lama' });
      if (isWeakPin(newPin, user.phone)) return new AppError('WEAK_PIN', 400);

      await tx.user.update({ where: { id: user.id }, data: { pinHash: await hashPin(newPin), mustChangePin: false } });
      await tx.refreshToken.updateMany({
        where: { userId: user.id, familyId: { not: session.familyId }, revokedAt: null },
        data: { revokedAt: new Date() },
      });
      return null;
    });
    if (failure) throw failure;
  }

  private async openSession(tx: Tx, user: UserWithWarung) {
    const tokens = await this.issueTokens(tx, user.id, randomUUID());
    return { ...tokens, ...toAccount(user) };
  }

  private async issueTokens(tx: Tx, userId: string, familyId: string) {
    const refreshToken = newRefreshToken();
    // Jam yang sama dengan `rotatedAt`, karena keduanya dibandingkan saat token lama dikirim ulang.
    const createdAt = new Date();
    await tx.refreshToken.create({
      data: {
        userId,
        familyId,
        tokenHash: hashToken(refreshToken),
        createdAt,
        expiresAt: new Date(createdAt.getTime() + REFRESH_TOKEN_MS),
      },
    });
    return { accessToken: await this.tokens.sign(userId, familyId), refreshToken };
  }
}

/** Reset PIN pemilik oleh admin setelah verifikasi manual. PIN baru hanya dikembalikan sekali. */
export async function resetOwnerPin(prisma: PrismaClient, phone: string): Promise<{ userId: string; pin: string }> {
  let pin: string;
  do pin = String(randomInt(1_000_000)).padStart(6, '0');
  while (isWeakPin(pin, phone));
  const pinHash = await hashPin(pin);

  return inTransaction(prisma, async (tx) => {
    const found = await tx.user.findUnique({ where: { phone }, select: { id: true, role: true } });
    if (!found) throw new Error('Nomor HP tidak terdaftar.');
    if (found.role !== 'OWNER') throw new Error('Akun ini penjaga. PIN penjaga di-reset oleh pemilik warung.');
    await lockUser(tx, found.id);
    await tx.user.update({
      where: { id: found.id },
      data: { pinHash, mustChangePin: true, failedAttempts: 0, lockedUntil: null },
    });
    await tx.refreshToken.updateMany({ where: { userId: found.id, revokedAt: null }, data: { revokedAt: new Date() } });
    return { userId: found.id, pin };
  });
}

/** Mengunci baris pengguna: masuk, rotasi token, dan ganti PIN berjalan bergantian. */
async function lockUser(tx: Tx, id: string): Promise<UserWithWarung> {
  await tx.$queryRaw`SELECT id FROM \`User\` WHERE id = ${id} FOR UPDATE`;
  return tx.user.findUniqueOrThrow({ where: { id }, include: { warung: true } });
}

/** Mengembalikan error jika PIN salah atau akun terkunci, dan mencatat hitungannya. */
async function checkPin(tx: Tx, user: User, pin: string): Promise<AppError | null> {
  const now = Date.now();
  if (user.lockedUntil && user.lockedUntil.getTime() > now) return locked(user.lockedUntil, now);

  if (await verifyPin(pin, user.pinHash)) {
    if (user.failedAttempts > 0 || user.lockedUntil) {
      await tx.user.update({ where: { id: user.id }, data: { failedAttempts: 0, lockedUntil: null } });
    }
    return null;
  }

  // Masa kunci sebelumnya sudah habis: hitungan mulai dari awal.
  const failedAttempts = (user.lockedUntil ? 0 : user.failedAttempts) + 1;
  const lockedUntil = failedAttempts >= MAX_FAILED_ATTEMPTS ? new Date(now + LOCK_MS) : null;
  await tx.user.update({ where: { id: user.id }, data: { failedAttempts, lockedUntil } });
  return lockedUntil ? locked(lockedUntil, now) : new AppError('INVALID_CREDENTIALS', 401);
}

function locked(until: Date, now: number): AppError {
  return new AppError('ACCOUNT_LOCKED', 423, { retryAfterSeconds: Math.ceil((until.getTime() - now) / 1000) });
}

const successorsOf = (token: RefreshToken) => ({
  userId: token.userId,
  familyId: token.familyId,
  id: { not: token.id },
  createdAt: { gte: token.rotatedAt ?? new Date() },
});

/** Lewat masa toleransi, token lama hanya diterima selama belum ada penggantinya yang pernah dipakai. */
async function successorUsed(tx: Tx, token: RefreshToken, now: number): Promise<boolean> {
  if (!token.rotatedAt || now - token.rotatedAt.getTime() <= ROTATION_GRACE_MS) return false;
  return (await tx.refreshToken.count({ where: { ...successorsOf(token), rotatedAt: { not: null } } })) > 0;
}

async function revokeFamily(tx: Tx, userId: string, familyId: string): Promise<void> {
  await tx.refreshToken.updateMany({ where: { userId, familyId, revokedAt: null }, data: { revokedAt: new Date() } });
}

export function toAccount(user: UserWithWarung) {
  const { warung } = user;
  return {
    user: { id: user.id, name: user.name, phone: user.phone, role: user.role, mustChangePin: user.mustChangePin },
    warung: presentWarung(warung),
  };
}

export const presentWarung = (warung: Warung) => ({
  id: warung.id,
  name: warung.name,
  address: warung.address,
  timezone: warung.timezone,
  staffCanPurchase: warung.staffCanPurchase,
  staffCanChangePrice: warung.staffCanChangePrice,
  staffCanGiveCredit: warung.staffCanGiveCredit,
  expiryAlertDays: warung.expiryAlertDays,
});
