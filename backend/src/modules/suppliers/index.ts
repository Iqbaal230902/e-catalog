import { Router, type RequestHandler } from 'express';
import { z } from 'zod';
import type { PrismaClient, Supplier } from '../../../generated/prisma/client.js';
import { AppError, notFound } from '../../lib/errors.js';
import { isUniqueViolation } from '../../lib/prisma.js';
import { idParam, name, note, parse } from '../../lib/validation.js';
import { getSession, requireRole } from '../../middleware/auth.js';
import { phoneSchema } from '../auth/phone-pin.js';

const supplierName = name(2, 100, 'Isi nama supplier');
const phone = z
  .string()
  .trim()
  .transform((value) => value || null)
  .pipe(phoneSchema.nullable())
  .nullable();

const createSchema = z.strictObject({ name: supplierName, phone: phone.default(null), note });
const updateSchema = z.strictObject({ name: supplierName, phone, note: note.unwrap(), archived: z.boolean() }).partial();

export class SupplierService {
  constructor(private readonly prisma: PrismaClient) {}

  async list(warungId: string) {
    return (await this.prisma.supplier.findMany({ where: { warungId }, orderBy: { name: 'asc' } })).map(present);
  }

  async create(warungId: string, input: z.output<typeof createSchema>) {
    return present(await this.prisma.supplier.create({ data: { warungId, ...input } }).catch(rethrowDuplicate));
  }

  async update(warungId: string, id: string, { archived, ...input }: z.output<typeof updateSchema>) {
    const supplier = await this.prisma.supplier.findFirst({ where: { id, warungId } });
    if (!supplier) throw notFound();
    const archivedAt = archived === undefined ? supplier.archivedAt : archived ? (supplier.archivedAt ?? new Date()) : null;
    return present(await this.prisma.supplier.update({ where: { id }, data: { ...input, archivedAt } }).catch(rethrowDuplicate));
  }
}

const present = ({ id, name: supplier, phone: number, note: text, archivedAt }: Supplier) => ({
  id,
  name: supplier,
  phone: number,
  note: text,
  archived: archivedAt !== null,
});

function rethrowDuplicate(error: unknown): never {
  if (isUniqueViolation(error)) throw new AppError('DUPLICATE_NAME', 409);
  throw error;
}

const canPurchase: RequestHandler = (_req, res, next) => {
  const { role, user } = getSession(res);
  if (role !== 'OWNER' && !user.warung.staffCanPurchase) throw new AppError('FORBIDDEN', 403);
  next();
};

export function supplierRoutes(suppliers: SupplierService): Router {
  const router = Router();
  const owner = requireRole('OWNER');

  router.get('/', canPurchase, async (_req, res) => {
    res.json({ data: await suppliers.list(getSession(res).warungId) });
  });

  router.post('/', owner, async (req, res) => {
    res.status(201).json({ data: await suppliers.create(getSession(res).warungId, parse(createSchema, req.body)) });
  });

  router.patch('/:id', owner, async (req, res) => {
    res.json({ data: await suppliers.update(getSession(res).warungId, idParam(req), parse(updateSchema, req.body)) });
  });

  return router;
}
