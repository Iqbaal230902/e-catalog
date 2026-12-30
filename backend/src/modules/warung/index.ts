import { Router } from 'express';
import { z } from 'zod';
import type { PrismaClient, User } from '../../../generated/prisma/client.js';
import { AppError, notFound } from '../../lib/errors.js';
import { inTransaction, isUniqueViolation, type Tx } from '../../lib/prisma.js';
import { idParam, name, parse } from '../../lib/validation.js';
import { getSession, requireRole } from '../../middleware/auth.js';
import { assertStrongPin, hashPin, phoneSchema, pinSchema } from '../auth/phone-pin.js';
import { presentWarung, type Session } from '../auth/service.js';

const updateWarungSchema = z
  .strictObject({
    name: name(2, 100, 'Isi nama warung'),
    address: z
      .string()
      .trim()
      .max(255, 'Alamat maksimal 255 karakter')
      .transform((value) => value || null)
      .nullable(),
    staffCanPurchase: z.boolean(),
    staffCanChangePrice: z.boolean(),
    staffCanGiveCredit: z.boolean(),
    expiryAlertDays: z.int('Isi 1–90 hari').min(1, 'Isi 1–90 hari').max(90, 'Isi 1–90 hari'),
  })
  .partial();

const staffName = name(2, 80, 'Isi nama');
const createStaffSchema = z.strictObject({ name: staffName, phone: phoneSchema, pin: pinSchema });
const updateStaffSchema = z.strictObject({ name: staffName, isActive: z.boolean() }).partial();
const resetPinSchema = z.strictObject({ pin: pinSchema });

export class WarungService {
  constructor(private readonly prisma: PrismaClient) {}

  async update({ warungId }: Session, input: z.output<typeof updateWarungSchema>) {
    return presentWarung(await this.prisma.warung.update({ where: { id: warungId }, data: input }));
  }

  async listStaff({ warungId }: Session) {
    const users = await this.prisma.user.findMany({ where: { warungId }, orderBy: [{ role: 'asc' }, { createdAt: 'asc' }] });
    return users.map(presentStaff);
  }

  /** PIN dari pemilik bersifat sementara: penjaga wajib menggantinya saat pertama masuk. */
  async createStaff({ warungId }: Session, { pin, ...input }: z.output<typeof createStaffSchema>) {
    assertStrongPin(pin, input.phone);
    try {
      const pinHash = await hashPin(pin);
      return presentStaff(await this.prisma.user.create({ data: { ...input, warungId, pinHash, role: 'STAFF', mustChangePin: true } }));
    } catch (error) {
      if (isUniqueViolation(error)) throw new AppError('PHONE_TAKEN', 409);
      throw error;
    }
  }

  async updateStaff({ warungId }: Session, id: string, input: z.output<typeof updateStaffSchema>) {
    return inTransaction(this.prisma, async (tx) => {
      const user = await lockStaff(tx, warungId, id);
      if (input.isActive === false && user.isActive) {
        if (user.role === 'OWNER') {
          const others = await tx.user.count({ where: { warungId, role: 'OWNER', isActive: true, id: { not: id } } });
          if (others === 0) throw new AppError('LAST_OWNER', 409);
        }
        await endSessions(tx, id);
      }
      return presentStaff(await tx.user.update({ where: { id }, data: input }));
    });
  }

  async resetPin({ warungId }: Session, id: string, pin: string): Promise<void> {
    const pinHash = await hashPin(pin);
    await inTransaction(this.prisma, async (tx) => {
      const user = await lockStaff(tx, warungId, id);
      // PIN pemilik diganti lewat /me/pin, yang meminta PIN lama.
      if (user.role === 'OWNER') throw new AppError('FORBIDDEN', 403);
      assertStrongPin(pin, user.phone);
      await tx.user.update({ where: { id }, data: { pinHash, mustChangePin: true, failedAttempts: 0, lockedUntil: null } });
      await endSessions(tx, id);
    });
  }
}

/** Mengunci warung dulu, supaya dua pemilik tidak saling menonaktifkan bersamaan. */
async function lockStaff(tx: Tx, warungId: string, id: string): Promise<User> {
  await tx.$queryRaw`SELECT id FROM Warung WHERE id = ${warungId} FOR UPDATE`;
  await tx.$queryRaw`SELECT id FROM \`User\` WHERE id = ${id} AND warungId = ${warungId} FOR UPDATE`;
  const user = await tx.user.findFirst({ where: { id, warungId } });
  if (!user) throw notFound();
  return user;
}

const endSessions = (tx: Tx, userId: string) =>
  tx.refreshToken.updateMany({ where: { userId, revokedAt: null }, data: { revokedAt: new Date() } });

const presentStaff = ({ id, name: person, phone, role, isActive }: User) => ({ id, name: person, phone, role, isActive });

export function warungRoutes(warung: WarungService): Router {
  const router = Router();
  router.get('/', (_req, res) => {
    res.json({ data: presentWarung(getSession(res).user.warung) });
  });
  router.patch('/', requireRole('OWNER'), async (req, res) => {
    res.json({ data: await warung.update(getSession(res), parse(updateWarungSchema, req.body)) });
  });
  return router;
}

export function staffRoutes(warung: WarungService): Router {
  const router = Router();
  router.use(requireRole('OWNER'));

  router.get('/', async (_req, res) => {
    res.json({ data: await warung.listStaff(getSession(res)) });
  });
  router.post('/', async (req, res) => {
    res.status(201).json({ data: await warung.createStaff(getSession(res), parse(createStaffSchema, req.body)) });
  });
  router.patch('/:id', async (req, res) => {
    res.json({ data: await warung.updateStaff(getSession(res), idParam(req), parse(updateStaffSchema, req.body)) });
  });
  router.post('/:id/reset-pin', async (req, res) => {
    await warung.resetPin(getSession(res), idParam(req), parse(resetPinSchema, req.body).pin);
    res.status(204).end();
  });
  return router;
}
