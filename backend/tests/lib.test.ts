import { describe, expect, it } from 'vitest';
import { parseEnv } from '../src/env.js';
import { roundCost, roundRupiah } from '../src/lib/money.js';
import { roundQty } from '../src/lib/qty.js';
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
});
