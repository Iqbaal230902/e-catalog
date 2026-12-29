import { describe, expect, it } from 'vitest';
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { parseDatabaseEnv, parseEnv } from '../src/env.js';
import { roundCost, roundRupiah } from '../src/lib/money.js';
import { roundQty } from '../src/lib/qty.js';
import { openAdminLog } from '../src/lib/admin-log.js';
import { name } from '../src/lib/validation.js';
import { createProductSchema } from '../src/modules/products/schema.js';
import { dateColumn, localDate } from '../src/lib/time.js';

describe('pembulatan', () => {
  it('qty 3 desimal, setengah ke atas', () => {
    expect(roundQty('0.0835').toFixed(3)).toBe('0.084');
    expect(roundQty('0.08333').toFixed(3)).toBe('0.083');
  });

  it('modal 4 desimal, uang Rupiah bulat', () => {
    expect(roundCost('46285.714285').toFixed(4)).toBe('46285.7143');
    expect(roundRupiah('3734.5')).toBe(3735);
  });
});

describe('waktu', () => {
  it('batas hari mengikuti zona waktu warung', () => {
    const instant = new Date('2026-12-28T15:30:00.000Z');
    expect(localDate(instant, 'Asia/Makassar')).toBe('2026-12-28');
    expect(localDate(instant, 'Asia/Jayapura')).toBe('2026-12-29');
  });

  it('menambah hari melewati akhir tahun', () => {
    expect(dateColumn('2026-12-30', 3).toISOString()).toBe('2027-01-02T00:00:00.000Z');
  });
});

describe('env', () => {
  it('menolak DATABASE_URL kosong', () => {
    expect(() => parseEnv({})).toThrow(/DATABASE_URL/);
  });

  it('NODE_ENV wajib diisi, juga untuk skrip dan seed', () => {
    expect(() => parseEnv({})).toThrow(/NODE_ENV/);
    expect(() => parseDatabaseEnv({ DATABASE_URL: 'mysql://localhost/x' })).toThrow(/NODE_ENV/);
  });
});

describe('nama', () => {
  const clean = (value: string) => name(1, 100, 'Isi nama').safeParse(value).data;

  it.each([
    ['  Cabai \n  Rawit ', 'Cabai Rawit'],
    ['Cabai\u0000\u200B Rawit\u202E', 'Cabai Rawit'],
    ['Teh \u200B Botol', 'Teh Botol'],
    ['Permen \u{1F468}\u200D\u{1F33E}', 'Permen \u{1F468}\u200D\u{1F33E}'],
    ['Ca\u200Dbai', 'Cabai'],
    ['\u200B\u3164\u2800', undefined],
    ['\u200D', undefined],
  ])('%j → %j', (input, expected) => {
    expect(clean(input)).toBe(expected);
  });
});

describe('kedaluwarsa stok awal', () => {
  const parseDate = (expiresOn: string) =>
    createProductSchema.safeParse({
      name: 'Mi',
      kind: 'PACKAGED',
      baseUnit: { name: 'pcs', sellPrice: 1 },
      opening: { qty: '1', totalCost: 1, expiresOn },
    }).success;

  it('menolak tahun yang tidak masuk akal', () => {
    expect(parseDate('0000-01-01')).toBe(false);
    expect(parseDate('9999-01-01')).toBe(false);
    expect(parseDate('2027-01-01')).toBe(true);
  });
});

describe('jejak audit admin', () => {
  it('menambah baris tanpa menghapus yang lama', () => {
    const path = join(mkdtempSync(join(tmpdir(), 'stokwarung-log-')), 'logs', 'admin.log');
    for (const userId of ['a', 'b']) {
      const log = openAdminLog(path);
      log.write({ event: 'admin_reset_pin', userId });
      log.close();
    }
    const entries = readFileSync(path, 'utf8').trim().split('\n').map((line) => JSON.parse(line) as { userId: string });
    expect(entries.map((entry) => entry.userId)).toEqual(['a', 'b']);
  });
});
