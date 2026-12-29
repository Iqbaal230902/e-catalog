import { defineConfig } from 'prisma/config';

try {
  process.loadEnvFile();
} catch {
  // Tanpa file .env (CI, production): pakai environment variable yang sudah ada.
}

export default defineConfig({
  schema: 'prisma/schema.prisma',
  migrations: {
    path: 'prisma/migrations',
    seed: 'tsx prisma/seed.ts',
  },
  datasource: {
    // Boleh kosong: `prisma generate` tidak membutuhkan database.
    url: process.env.DATABASE_URL ?? '',
  },
});
