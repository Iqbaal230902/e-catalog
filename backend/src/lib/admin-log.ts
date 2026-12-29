import { closeSync, fsyncSync, mkdirSync, openSync, writeSync } from 'node:fs';
import { dirname } from 'node:path';

export interface AdminLog {
  write(entry: Record<string, unknown>): void;
  close(): void;
}

/**
 * Jejak audit skrip admin: satu baris JSON per kejadian, hanya ditambah.
 * Buka sebelum melakukan perubahan, supaya file yang tidak bisa ditulis menggagalkan skrip lebih dulu.
 */
export function openAdminLog(path: string): AdminLog {
  mkdirSync(dirname(path), { recursive: true });
  const file = openSync(path, 'a', 0o600);
  return {
    write(entry) {
      writeSync(file, `${JSON.stringify({ time: new Date().toISOString(), ...entry })}\n`);
      fsyncSync(file);
    },
    close: () => closeSync(file),
  };
}
