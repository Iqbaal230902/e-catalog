import { defineConfig } from 'vitest/config';

try {
  process.loadEnvFile();
} catch {
  // Tanpa .env: pakai environment variable yang sudah ada.
}

export default defineConfig({
  test: {
    include: ['tests/**/*.test.ts'],
    globalSetup: 'tests/support/global-setup.ts',
    env: {
      NODE_ENV: 'test',
      LOG_LEVEL: 'silent',
      TEST_DATABASE_URL:
        process.env.TEST_DATABASE_URL ??
        'mysql://stokwarung:stokwarung@127.0.0.1:3307/stokwarung_test?allowPublicKeyRetrieval=true',
    },
  },
});
