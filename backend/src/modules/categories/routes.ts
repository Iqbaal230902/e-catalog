import { Router } from 'express';
import { idParam, parse } from '../../lib/validation.js';
import { getSession, requireRole } from '../../middleware/auth.js';
import { createCategorySchema, updateCategorySchema } from './schema.js';
import type { CategoryService } from './service.js';

export function categoryRoutes(categories: CategoryService): Router {
  const router = Router();
  const owner = requireRole('OWNER');

  router.get('/', async (_req, res) => {
    res.json({ data: await categories.list(getSession(res).warungId) });
  });

  router.post('/', owner, async (req, res) => {
    const input = parse(createCategorySchema, req.body);
    res.status(201).json({ data: await categories.create(getSession(res).warungId, input) });
  });

  router.patch('/:id', owner, async (req, res) => {
    const input = parse(updateCategorySchema, req.body);
    res.json({ data: await categories.update(getSession(res).warungId, idParam(req), input) });
  });

  router.delete('/:id', owner, async (req, res) => {
    await categories.remove(getSession(res).warungId, idParam(req));
    res.status(204).end();
  });

  return router;
}
