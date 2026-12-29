import type { Request, RequestHandler } from 'express';
import { ipKeyGenerator, rateLimit, type Options, type RateLimitInfo } from 'express-rate-limit';
import { AppError } from '../lib/errors.js';

const WINDOW_MS = 60_000;

/** Batas per menit, disimpan di memori proses. Cukup selama server hanya satu proses. */
export function limitPerMinute(
  limit: number,
  key: (req: Request) => string = byIp,
  options: Partial<Options> = {},
): RequestHandler {
  return rateLimit({
    ...options,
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

/** Hanya menghitung respons 401: sesi yang sah tidak terpengaruh, walaupun satu IP dipakai banyak orang. */
export function limitUnauthorizedPerMinute(limit: number): RequestHandler {
  return limitPerMinute(limit, byIp, {
    skipSuccessfulRequests: true,
    requestWasSuccessful: (_req, res) => res.statusCode !== 401,
  });
}

export const byIp = (req: Request) => ipKeyGenerator(req.ip ?? 'unknown');
