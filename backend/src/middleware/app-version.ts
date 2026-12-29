import type { RequestHandler } from 'express';
import { AppError, invalidFields } from '../lib/errors.js';

export function requireAppVersion(minimum: string): RequestHandler {
  const min = parseVersion(minimum);
  if (!min) throw new Error(`Versi minimum tidak valid: ${minimum}`);

  return (req, _res, next) => {
    const version = parseVersion(req.get('X-App-Version') ?? '');
    if (!version) throw invalidFields({ 'X-App-Version': 'Harus berbentuk 1.2.3' });
    if (isOlder(version, min)) throw new AppError('APP_OUTDATED', 426, { minVersion: minimum });
    next();
  };
}

function parseVersion(value: string): number[] | null {
  return /^\d{1,6}\.\d{1,6}\.\d{1,6}$/.test(value) ? value.split('.').map(Number) : null;
}

function isOlder(version: number[], minimum: number[]): boolean {
  for (const [i, min] of minimum.entries()) {
    const part = version[i] ?? 0;
    if (part !== min) return part < min;
  }
  return false;
}
