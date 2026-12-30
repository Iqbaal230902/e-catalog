import { Router } from 'express';
import { z } from 'zod';
import { decimal, idParam, instant, note, pageQuery, parse } from '../../lib/validation.js';
import { getSession, requireRole } from '../../middleware/auth.js';
import type { OpnameService } from './service.js';

const startSchema = z.strictObject({ note });
const listSchema = z.strictObject(pageQuery);
const countSchema = z.strictObject({ countedQty: decimal(3, '99999999', 'Jumlah belum benar', true), countedAt: instant });

export function opnameRoutes(opnames: OpnameService): Router {
  const router = Router();
  router.use(requireRole('OWNER'));

  router.get('/', async (req, res) => {
    res.json(await opnames.list(getSession(res), parse(listSchema, req.query)));
  });
  router.post('/', async (req, res) => {
    res.status(201).json({ data: await opnames.start(getSession(res), parse(startSchema, req.body).note) });
  });
  router.get('/:id', async (req, res) => {
    res.json({ data: await opnames.get(getSession(res), idParam(req)) });
  });
  router.put('/:id/items/:productId', async (req, res) => {
    const input = parse(countSchema, req.body);
    res.json({ data: await opnames.count(getSession(res), idParam(req), idParam(req, 'productId'), input) });
  });
  router.delete('/:id/items/:productId', async (req, res) => {
    await opnames.removeItem(getSession(res), idParam(req), idParam(req, 'productId'));
    res.status(204).end();
  });
  router.post('/:id/complete', async (req, res) => {
    res.json(await opnames.complete(getSession(res), idParam(req)));
  });
  router.post('/:id/cancel', async (req, res) => {
    res.json({ data: await opnames.cancel(getSession(res), idParam(req)) });
  });
  return router;
}
