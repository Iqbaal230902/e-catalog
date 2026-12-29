import { Router } from 'express';
import { idParam, parse } from '../../lib/validation.js';
import { getSession, requireRole } from '../../middleware/auth.js';
import { createProductSchema, listProductsSchema, updateProductSchema } from './schema.js';
import type { ProductService } from './service.js';

export function productRoutes(products: ProductService): Router {
  const router = Router();
  const owner = requireRole('OWNER');

  router.get('/', async (req, res) => {
    res.json(await products.list(getSession(res), parse(listProductsSchema, req.query)));
  });

  router.get('/:id', async (req, res) => {
    res.json({ data: await products.get(getSession(res), idParam(req)) });
  });

  router.post('/', owner, async (req, res) => {
    res.status(201).json({ data: await products.create(getSession(res), parse(createProductSchema, req.body)) });
  });

  router.patch('/:id', owner, async (req, res) => {
    const input = parse(updateProductSchema, req.body);
    res.json({ data: await products.update(getSession(res), idParam(req), input) });
  });

  return router;
}
