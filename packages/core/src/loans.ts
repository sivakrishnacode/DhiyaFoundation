import { startOfDay, toDateInput } from './format';

export interface LoanDetails { branch: string; account: string; rlms: string }

const NEXT_LABEL = String.raw`(?=\s*(?:(?:\b(?:loan|cbs|sb)\b\s*)?\ba\s*[\\/.]?\s*c\b|\bloan\b|\brlms\b|\blos\b|\binsurance\b|[,;\n]|$))`;
const BRANCH = new RegExp(String.raw`\bbranch(?:\s*name)?\s*[-–:]+\s*(.+?)${NEXT_LABEL}`, 'i');
const ACCOUNT = /\ba\s*[\\/.]?\s*c\s*(?:no|number)?[\s.:–-]*(\d{6,})/i;
const RLMS = /\b(?:rlms|los)\b(?:\s*(?:id)?\s*\/\s*rlms)?\s*(?:id|no|number)?[\s.:–-]*(\d{6,})/i;

/** Reads "Branch - SPL PBB Loan A\c No- 123456 RLMS ID -987654". A part that is not written stays empty. */
export function loanDetails(text: string): LoanDetails {
  const find = (r: RegExp) => r.exec(text)?.[1]?.trim() ?? '';
  return { branch: find(BRANCH), account: find(ACCOUNT), rlms: find(RLMS) };
}

/** A month is written YYYY-MM and always means Indian time. */
export const monthOf = (at: string | Date = new Date()) => toDateInput(at).slice(0, 7);
export const isMonth = (v: unknown): v is string => typeof v === 'string' && /^20\d\d-(0[1-9]|1[0-2])$/.test(v);
export function nextMonth(month: string): string {
  const [y, m] = month.split('-').map(Number) as [number, number];
  return m === 12 ? `${y + 1}-01` : `${y}-${String(m + 1).padStart(2, '0')}`;
}
/** First day of a month and of the next one, for date columns. */
export const monthDays = (month: string) => ({ from: `${month}-01`, to: `${nextMonth(month)}-01` });
/** ISO start (inclusive) and end (exclusive) of a month. */
export const monthRange = (month: string) => ({ from: startOfDay(`${month}-01`), to: startOfDay(`${nextMonth(month)}-01`) });
const nameFmt = new Intl.DateTimeFormat('en-IN', { timeZone: 'Asia/Kolkata', month: 'long', year: 'numeric' });
export const monthName = (month: string) => nameFmt.format(new Date(`${month}-15T00:00:00Z`));
/** Newest first, from the month of `first` to the current one. */
export function monthsSince(first: string | Date, now: string | Date = new Date()): string[] {
  const out: string[] = [];
  for (let m = monthOf(first); m <= monthOf(now); m = nextMonth(m)) out.unshift(m);
  return out;
}

/** 12-11-2026, as written on the bill. */
export const billDate = (iso: string | null) => (iso ? toDateInput(iso).split('-').reverse().join('-') : '');

/** Adds in paise, so a long list does not collect floating point error. */
export const sumAmounts = (amounts: number[]) => amounts.reduce((sum, n) => sum + Math.round(n * 100), 0) / 100;
