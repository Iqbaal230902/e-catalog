import type { Request, RequestHandler } from 'express';
import { ipKeyGenerator, rateLimit, type RateLimitInfo } from 'express-rate-limit';
import { AppError } from '../lib/errors.js';

const WINDOW_MS = 60_000;

/** Batas per menit, disimpan di memori proses. Cukup selama server hanya satu proses. */
export function limitPerMinute(limit: number, key: (req: Request) => string = byIp): RequestHandler {
  return rateLimit({
    windowMs: WINDOW_MS,
    limit,
    keyGenerator: key,
    standardHeaders: false,
    legacyHeaders: false,
    handler: (req, res, next) => {
      const info = (req as Request & { rateLimit?: RateLimitInfo }).rateLimit;
      const resetTime = info?.resetTime?.getTime() ?? Date.now() + WINDOW_MS;
      res.setHeader('Retry-After', Math.max(1, Math.ceil((resetTime - Date.now()) / 1000)));
      next(new AppError('RATE_LIMITED', 429));
    },
  });
}

export const byIp = (req: Request) => ipKeyGenerator(req.ip ?? 'unknown');
