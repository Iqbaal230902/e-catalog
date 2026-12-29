import sharp from 'sharp';
import { AppError } from '../../lib/errors.js';

const MAX_SIDE = 800;
/** Mencegah gambar kecil di disk yang membengkak saat dibuka. Cukup untuk kamera 50 MP. */
const MAX_PIXELS = 60_000_000;

/** Memeriksa isi file (bukan ekstensi), memutar sesuai EXIF, mengecilkan, dan membuang metadata termasuk GPS. */
export async function toProductImage(input: Buffer): Promise<Buffer> {
  // Diperiksa sebelum sharp, supaya format lain yang ia kenal (misalnya SVG) tidak pernah diurai.
  if (!isSupported(input)) throw new AppError('UNSUPPORTED_FILE', 415);
  try {
    return await sharp(input, { limitInputPixels: MAX_PIXELS })
      .rotate()
      .resize({ width: MAX_SIDE, height: MAX_SIDE, fit: 'inside', withoutEnlargement: true })
      .webp({ quality: 80 })
      .toBuffer();
  } catch {
    throw new AppError('UNSUPPORTED_FILE', 415);
  }
}

function isSupported(data: Buffer): boolean {
  const jpeg = data.subarray(0, 3).equals(Buffer.from([0xff, 0xd8, 0xff]));
  const png = data.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]));
  const webp = data.toString('latin1', 0, 4) === 'RIFF' && data.toString('latin1', 8, 12) === 'WEBP';
  return jpeg || png || webp;
}
