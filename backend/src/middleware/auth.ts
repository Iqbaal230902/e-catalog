import type { Request, RequestHandler, Response } from 'express';
import type { Role } from '../../generated/prisma/client.js';
import { AppError } from '../lib/errors.js';
import type { AuthService, Session } from '../modules/auth/service.js';

export function requireAuth(auth: AuthService): RequestHandler {
  return async (req, res, next) => {
    const token = /^Bearer (\S+)$/i.exec(req.get('Authorization') ?? '')?.[1];
    if (!token) throw new AppError('SESSION_EXPIRED', 401);
    const session = await auth.authenticate(token);
    res.locals.session = session;
    res.locals.userId = session.userId;
    res.locals.warungId = session.warungId;
    next();
  };
}

export function getSession(res: Response): Session {
  const session = (res.locals as { session?: Session }).session;
  if (!session) throw new Error('getSession dipakai tanpa requireAuth');
  return session;
}

export const byUser = (req: Request) => getSession(req.res as Response).userId;

/** Dipasang setelah /me dan /auth: selama PIN sementara, hanya kedua grup itu yang terbuka. */
export const requirePinChanged: RequestHandler = (_req, res, next) => {
  if (getSession(res).user.mustChangePin) throw new AppError('PIN_CHANGE_REQUIRED', 403);
  next();
};

export function requireRole(role: Role): RequestHandler {
  return (_req, res, next) => {
    if (getSession(res).role !== role) throw new AppError('FORBIDDEN', 403);
    next();
  };
}
