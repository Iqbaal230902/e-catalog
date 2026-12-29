import type { ErrorRequestHandler, RequestHandler } from 'express';
import { AppError, notFound } from '../lib/errors.js';
import { isDatabaseUnavailable } from '../lib/prisma.js';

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

function toAppError(err: unknown): AppError {
  if (err instanceof AppError) return err;
  if (isDatabaseUnavailable(err)) return new AppError('SERVICE_UNAVAILABLE', 503);
  // Error 4xx dari Express, misalnya JSON rusak atau body terlalu besar.
  if (err instanceof Error && 'status' in err && typeof err.status === 'number' && err.status >= 400 && err.status < 500) {
    return new AppError('VALIDATION_ERROR', 400);
  }
  return new AppError('INTERNAL_ERROR', 500);
}
