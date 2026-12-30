import { Router } from 'express';
import { parse } from '../../lib/validation.js';
import { getSession, requireRole } from '../../middleware/auth.js';
import { productReportSchema, rangeSchema } from './schema.js';
import type { ReportService } from './service.js';

export function reportRoutes(reports: ReportService): Router {
  const router = Router();
  const owner = requireRole('OWNER');

  router.get('/dashboard', async (_req, res) => {
    res.json(await reports.dashboard(getSession(res)));
  });
  router.get('/expiring', async (_req, res) => {
    res.json({ data: await reports.expiring(getSession(res)) });
  });
  router.get('/restock-suggestions', async (_req, res) => {
    res.json({ data: await reports.restock(getSession(res)) });
  });
  router.get('/reports/summary', owner, async (req, res) => {
    res.json({ data: await reports.summary(getSession(res), parse(rangeSchema, req.query)) });
  });
  router.get('/reports/products', owner, async (req, res) => {
    res.json(await reports.products(getSession(res), parse(productReportSchema, req.query)));
  });
  return router;
}
