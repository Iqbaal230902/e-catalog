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
