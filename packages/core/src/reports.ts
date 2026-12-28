export const REPORTS = [
  { kind: 'ledger', title: 'Ledger statement', hint: 'Every entry with its running balance' },
  { kind: 'transactions', title: 'Transaction report', hint: 'Entries by date with mode and notes' },
  { kind: 'summary', title: 'Credit and debit summary', hint: 'Month by month totals' },
  { kind: 'payments', title: 'Payment history', hint: 'Payments received with references' },
  { kind: 'outstanding', title: 'Outstanding balance', hint: 'What is owed at the end of the period' },
] as const;
export type ReportKind = (typeof REPORTS)[number]['kind'];
export const isReportKind = (v: unknown): v is ReportKind => REPORTS.some((r) => r.kind === v);

export interface MonthTotal { month: string; debit: number; credit: number }

const monthFmt = new Intl.DateTimeFormat('en-IN', { timeZone: 'Asia/Kolkata', month: 'short', year: 'numeric' });

/** Sums in paise so long statements do not collect floating point error. */
export function monthlyTotals(entries: { type: 'credit' | 'debit'; amount: number; occurred_at: string }[]): MonthTotal[] {
  const months = new Map<string, MonthTotal>();
  for (const e of entries) {
    const month = monthFmt.format(new Date(e.occurred_at));
    const m = months.get(month) ?? { month, debit: 0, credit: 0 };
    m[e.type] = (Math.round(m[e.type] * 100) + Math.round(e.amount * 100)) / 100;
    months.set(month, m);
  }
  return [...months.values()];
}
