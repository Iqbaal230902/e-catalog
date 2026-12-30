import { Router } from 'express';
import { idParam, parse, voidSchema } from '../../lib/validation.js';
import { getSession, requireRole } from '../../middleware/auth.js';
import type { DebtService } from '../debts/service.js';
import { listProductsSchema } from '../products/schema.js';
import { sendPosted } from '../transactions/routes.js';
import {
  adjustmentSchema,
  createCustomerSchema,
  entriesSchema,
  listDebtRecordsSchema,
  paymentSchema,
  updateCustomerSchema,
} from './schema.js';
import type { CustomerService } from './service.js';

/** Waktu asli dari HP, sebelum dikoreksi server. Bentuknya sudah diperiksa skema. */
const rawTime = (body: unknown) => (body as { occurredAt: string }).occurredAt;

export function customerRoutes(customers: CustomerService, debts: DebtService): Router {
  const router = Router();
  const owner = requireRole('OWNER');

  router.get('/', async (req, res) => {
    res.json(await customers.list(getSession(res), parse(listProductsSchema, req.query)));
  });

  router.get('/:id', async (req, res) => {
    res.json({ data: await customers.get(getSession(res), idParam(req)) });
  });

  router.post('/', async (req, res) => {
    const { isNew, data } = await customers.create(getSession(res), parse(createCustomerSchema, req.body));
    res.status(isNew ? 201 : 200).json({ data });
  });

  router.patch('/:id', owner, async (req, res) => {
    const input = parse(updateCustomerSchema, req.body);
    res.json({ data: await customers.update(getSession(res), idParam(req), input) });
  });

  router.get('/:id/entries', async (req, res) => {
    res.json(await customers.entries(getSession(res), idParam(req), parse(entriesSchema, req.query)));
  });

  router.post('/:id/payments', async (req, res) => {
    const input = parse(paymentSchema, req.body);
    sendPosted(res, await debts.pay(getSession(res), idParam(req), input, rawTime(req.body)));
  });

  router.post('/:id/adjustments', owner, async (req, res) => {
    const input = parse(adjustmentSchema, req.body);
    sendPosted(res, await debts.adjust(getSession(res), idParam(req), input, rawTime(req.body)));
  });

  return router;
}

export function debtRecordRoutes(debts: DebtService): Router {
  const router = Router();

  router.get('/', async (req, res) => {
    res.json(await debts.list(getSession(res), parse(listDebtRecordsSchema, req.query)));
  });

  router.post('/:id/void', async (req, res) => {
    const { reason } = parse(voidSchema, req.body);
    res.json(await debts.void(getSession(res), idParam(req), reason));
  });

  return router;
}
