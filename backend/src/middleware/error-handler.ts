import type { ErrorRequestHandler, RequestHandler } from 'express';
import { AppError } from '../lib/errors.js';

export const notFoundHandler: RequestHandler = () => {
  throw new AppError('NOT_FOUND', 404, {}, 'Data tidak ditemukan');
};

export const errorHandler: ErrorRequestHandler = (err: unknown, req, res, next) => {
  if (res.headersSent) {
    next(err);
    return;
  }

  const error = toAppError(err);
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
  // Error 4xx dari Express, misalnya JSON rusak atau body terlalu besar.
  if (err instanceof Error && 'status' in err && typeof err.status === 'number' && err.status >= 400 && err.status < 500) {
    return new AppError('VALIDATION_ERROR', 400, {}, 'Data yang dikirim tidak bisa dibaca');
  }
  return new AppError('INTERNAL_ERROR', 500, {}, 'Ada gangguan di server');
}
