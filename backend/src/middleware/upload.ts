import type { Request, RequestHandler } from 'express';
import multer, { MulterError } from 'multer';
import { AppError, invalidFields } from '../lib/errors.js';

const MAX_FILE_BYTES = 2 * 1024 * 1024;

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: MAX_FILE_BYTES, files: 1, fields: 0 },
}).single('file');

/** Menerima satu foto di field `file`. */
export const singleImage: RequestHandler = (req, res, next) => {
  upload(req, res, (error: unknown) => {
    if (!error) next();
    else if (error instanceof MulterError && error.code === 'LIMIT_FILE_SIZE') next(new AppError('FILE_TOO_LARGE', 413));
    // Bentuk multipart salah: field asing, lebih dari satu file, atau kiriman terpotong.
    else next(missingFile());
  });
};

export function uploadedFile(req: Request): Buffer {
  if (!req.file) throw missingFile();
  return req.file.buffer;
}

const missingFile = () => invalidFields({ file: 'Pilih satu foto' });
