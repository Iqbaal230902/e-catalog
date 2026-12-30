import { z } from 'zod';
import { shiftDate } from '../../lib/time.js';
import { localDay, pageQuery } from '../../lib/validation.js';

const range = { from: localDay, to: localDay };

const checkRange = ({ from, to }: { from: string; to: string }, ctx: z.RefinementCtx) => {
  if (to < from) ctx.addIssue({ code: 'custom', path: ['to'], message: 'Tanggal akhir sebelum tanggal awal' });
  else if (to > shiftDate(from, 91)) ctx.addIssue({ code: 'custom', path: ['to'], message: 'Rentang maksimal 92 hari' });
};

export const rangeSchema = z.strictObject(range).superRefine(checkRange);
export const productReportSchema = z
  .strictObject({ ...range, ...pageQuery, sort: z.enum(['amount', 'profit', 'qty', 'waste']).default('amount') })
  .superRefine(checkRange);
export const pageCursorSchema = z.object({ offset: z.string().regex(/^\d{1,9}$/).transform(Number) });

export type RangeInput = z.output<typeof rangeSchema>;
export type ProductReportInput = z.output<typeof productReportSchema>;
