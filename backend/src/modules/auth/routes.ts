import { Router, type RequestHandler } from 'express';
import { parse } from '../../lib/validation.js';
import { getSession } from '../../middleware/auth.js';
import { changePinSchema, loginSchema, refreshSchema, registerSchema } from './schema.js';
import { toAccount, type AuthService } from './service.js';

interface Guards {
  authLimit: RequestHandler;
  publicLimit: RequestHandler;
  signedIn: RequestHandler[];
}

export function authRoutes(auth: AuthService, { authLimit, publicLimit, signedIn }: Guards): Router {
  const router = Router();

  router.post('/register', authLimit, async (req, res) => {
    res.status(201).json({ data: await auth.register(parse(registerSchema, req.body)) });
  });

  router.post('/login', authLimit, async (req, res) => {
    res.json({ data: await auth.login(parse(loginSchema, req.body)) });
  });

  router.post('/refresh', publicLimit, async (req, res) => {
    res.json({ data: await auth.refresh(parse(refreshSchema, req.body).refreshToken) });
  });

  router.post('/logout', ...signedIn, async (req, res) => {
    await auth.logout(getSession(res), parse(refreshSchema, req.body).refreshToken);
    res.status(204).end();
  });

  return router;
}

export function meRoutes(auth: AuthService): Router {
  const router = Router();

  router.get('/', (_req, res) => {
    res.json({ data: toAccount(getSession(res).user) });
  });

  router.post('/pin', async (req, res) => {
    await auth.changePin(getSession(res), parse(changePinSchema, req.body));
    res.status(204).end();
  });

  return router;
}
