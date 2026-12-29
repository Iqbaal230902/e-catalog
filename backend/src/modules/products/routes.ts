import { Router } from 'express';
import { idParam, parse } from '../../lib/validation.js';
import { getSession, requireRole } from '../../middleware/auth.js';
import { singleImage, uploadedFile } from '../../middleware/upload.js';
import {
  createProductSchema,
  createUnitSchema,
  listProductsSchema,
  movementsQuerySchema,
  updateProductSchema,
  updateUnitSchema,
} from './schema.js';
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

  router.post('/:id/archive', owner, async (req, res) => {
    res.json({ data: await products.archive(getSession(res), idParam(req)) });
  });

  router.post('/:id/restore', owner, async (req, res) => {
    res.json({ data: await products.restore(getSession(res), idParam(req)) });
  });

  router.put('/:id/image', owner, singleImage, async (req, res) => {
    res.json({ data: await products.setImage(getSession(res), idParam(req), uploadedFile(req)) });
  });

  router.delete('/:id/image', owner, async (req, res) => {
    res.json({ data: await products.removeImage(getSession(res), idParam(req)) });
  });

  router.post('/:id/units', owner, async (req, res) => {
    const input = parse(createUnitSchema, req.body);
    res.status(201).json({ data: await products.addUnit(getSession(res), idParam(req), input) });
  });

  router.patch('/:id/units/:unitId', owner, async (req, res) => {
    const input = parse(updateUnitSchema, req.body);
    res.json({ data: await products.updateUnit(getSession(res), idParam(req), idParam(req, 'unitId'), input) });
  });

  router.get('/:id/movements', owner, async (req, res) => {
    const query = parse(movementsQuerySchema, req.query);
    res.json(await products.movements(getSession(res), idParam(req), query));
  });

  return router;
}
