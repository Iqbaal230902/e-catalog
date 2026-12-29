import { mkdir, rm, writeFile } from 'node:fs/promises';
import { join } from 'node:path';

/** Tempat menyimpan foto. MVP memakai disk lokal, nanti bisa diganti S3. */
export interface FileStorage {
  save(name: string, data: Buffer): Promise<void>;
  remove(name: string): Promise<void>;
}

export class LocalFileStorage implements FileStorage {
  constructor(private readonly dir: string) {}

  async save(name: string, data: Buffer): Promise<void> {
    await mkdir(this.dir, { recursive: true });
    await writeFile(join(this.dir, name), data, { flag: 'wx' });
  }

  async remove(name: string): Promise<void> {
    await rm(join(this.dir, name), { force: true });
  }
}
