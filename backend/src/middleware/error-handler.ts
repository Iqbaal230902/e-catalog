import type { ErrorRequestHandler, RequestHandler } from 'express';
import { Prisma } from '../../generated/prisma/client.js';
import { AppError, notFound } from '../lib/errors.js';

export const notFoundHandler: RequestHandler = () => {
  throw notFound();
};

export const errorHandler: ErrorRequestHandler = (err: unknown, req, res, next) => {
  if (res.headersSent) {
    next(err);
    return;
  }

  const error = toAppError(err);
  res.locals.errorCode = error.code;
  if (error.httpStatus >= 500) req.log.error({ err }, 'Error tak terduga');

  res.status(error.httpStatus).json({
    error: {
      code: error.code,
      message: error.message,
      details: error.details,
      requestId: req.id,
    },
  });
};

// Database tidak terjangkau, koneksi habis, atau transaksi tidak kebagian giliran.
const UNAVAILABLE_CODES = new Set(['P1000', 'P1001', 'P1002', 'P1008', 'P1017', 'P2024', 'P2028']);

function toAppError(err: unknown): AppError {
  if (err instanceof AppError) return err;
  if (
    err instanceof Prisma.PrismaClientInitializationError ||
    (err instanceof Prisma.PrismaClientKnownRequestError && UNAVAILABLE_CODES.has(err.code))
  ) {
    return new AppError('SERVICE_UNAVAILABLE', 503);
  }
  // Error 4xx dari Express, misalnya JSON rusak atau body terlalu besar.
  if (err instanceof Error && 'status' in err && typeof err.status === 'number' && err.status >= 400 && err.status < 500) {
    return new AppError('VALIDATION_ERROR', 400);
  }
  return new AppError('INTERNAL_ERROR', 500);
}
