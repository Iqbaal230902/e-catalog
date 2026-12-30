/**
 * Backup harian: npm run db:backup
 * Hasilnya `BACKUP_DIR/stokwarung-<waktu UTC>.sql.gz`. Yang lebih tua dari 14 hari dihapus.
 */
import { createWriteStream } from 'node:fs';
import { mkdir, readdir, rename, rm, stat } from 'node:fs/promises';
import { join } from 'node:path';
import { pipeline } from 'node:stream/promises';
import { createGzip } from 'node:zlib';
import { parseDatabaseEnv } from '../env.js';
import { mysqlCli } from '../lib/mysql-cli.js';

const KEEP_DAYS = 14;
const NAME = /^stokwarung-(\d{4}-\d{2}-\d{2})T\d{6}Z\.sql\.gz$/;

const env = parseDatabaseEnv(process.env);
const directory = process.env.BACKUP_DIR ?? 'backups';
await mkdir(directory, { recursive: true, mode: 0o700 });

const now = new Date();
const stamp = `${now.toISOString().slice(0, 19).replaceAll(':', '')}Z`;
const target = join(directory, `stokwarung-${stamp}.sql.gz`);
const unfinished = `${target}.part`;

try {
  // Satu transaksi, jadi warung tetap bisa berjualan selama backup.
  const { child, finished } = mysqlCli('mysqldump', env.DATABASE_URL, ['--single-transaction', '--no-tablespaces', '--set-gtid-purged=OFF']);
  await Promise.all([pipeline(child.stdout, createGzip(), createWriteStream(unfinished, { mode: 0o600 })), finished]);
  // Nama akhirnya baru dipakai kalau lengkap.
  await rename(unfinished, target);
} catch (error) {
  await rm(unfinished, { force: true });
  throw error;
}

for (const name of await readdir(directory)) {
  const day = NAME.exec(name)?.[1];
  if (day && now.getTime() - Date.parse(day) > (KEEP_DAYS + 1) * 86_400_000) await rm(join(directory, name));
}
console.log(`Backup selesai: ${target} (${Math.ceil((await stat(target)).size / 1024)} KB)`);
