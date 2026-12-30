import { Router, type Response } from 'express';
import { idParam, parse, voidSchema } from '../../lib/validation.js';
import { getSession } from '../../middleware/auth.js';
import { listTransactionsSchema, purchaseSchema, saleSchema, wasteSchema } from './schema.js';
import type { TransactionService } from './service.js';

export function transactionRoutes(transactions: TransactionService): Router {
  const router = Router();

  router.get('/', async (req, res) => {
    res.json(await transactions.list(getSession(res), parse(listTransactionsSchema, req.query)));
  });

  router.get('/:id', async (req, res) => {
    res.json({ data: await transactions.get(getSession(res), idParam(req)) });
  });

  // `parse` lebih dulu: setelah lolos, isi asli pasti punya bentuk yang diharapkan.
  router.post('/sales', async (req, res) => {
    const input = parse(saleSchema, req.body);
    sendPosted(res, await transactions.sale(getSession(res), input, req.body as never));
  });

  router.post('/purchases', async (req, res) => {
    const input = parse(purchaseSchema, req.body);
    sendPosted(res, await transactions.purchase(getSession(res), input, req.body as never));
  });

  router.post('/wastes', async (req, res) => {
    const input = parse(wasteSchema, req.body);
    sendPosted(res, await transactions.waste(getSession(res), input, req.body as never));
  });

  router.post('/:id/void', async (req, res) => {
    const { reason } = parse(voidSchema, req.body);
    res.json(await transactions.void(getSession(res), idParam(req), reason));
  });

  return router;
}

/** Catatan baru `201`, kiriman ulang `200`. */
export function sendPosted(res: Response, result: { meta: { replayed: boolean } }): void {
  res.status(result.meta.replayed ? 200 : 201).json(result);
}
