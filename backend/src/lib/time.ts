const DAY_MS = 86_400_000;

/** Tanggal `YYYY-MM-DD` dari sebuah waktu, menurut zona waktu warung. */
export function localDate(instant: Date, timeZone: string): string {
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(instant);
  const get = (type: Intl.DateTimeFormatPartTypes) => parts.find((p) => p.type === type)?.value ?? '';
  return `${get('year')}-${get('month')}-${get('day')}`;
}

/** Tanggal lokal + sejumlah hari, sebagai tengah malam UTC untuk kolom `@db.Date`. */
export function dateColumn(date: string, addDays = 0): Date {
  return new Date(Date.parse(`${date}T00:00:00.000Z`) + addDays * DAY_MS);
}

const OFFSETS: Record<string, string> = { 'Asia/Jakarta': '+07:00', 'Asia/Makassar': '+08:00', 'Asia/Jayapura': '+09:00' };

/** Offset tetap, karena Indonesia tidak memakai DST dan tabel zona waktu MySQL sering kosong. */
export const offsetOf = (timeZone: string) => OFFSETS[timeZone] ?? '+07:00';

/** Awal hari lokal sebagai waktu UTC. */
export function startOfDay(date: string, timeZone: string, addDays = 0): Date {
  return new Date(Date.parse(`${date}T00:00:00.000${offsetOf(timeZone)}`) + addDays * DAY_MS);
}

/** Tanggal `YYYY-MM-DD` digeser sejumlah hari. */
export const shiftDate = (date: string, days: number) => dateColumn(date, days).toISOString().slice(0, 10);

export const isoDate = (value: Date) => value.toISOString().slice(0, 10);
