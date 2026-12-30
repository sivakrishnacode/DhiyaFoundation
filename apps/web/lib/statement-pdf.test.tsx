import { execFileSync } from 'node:child_process';
import { expect, it } from 'vitest';
import { REPORTS, type LedgerEntry, type ReportKind, type Statement } from '@dhiya/core';
import { renderStatement } from './statement-pdf';

const entry = (i: number): LedgerEntry => ({
  id: String(i), customer_id: 'c', type: i % 3 ? 'debit' : 'credit', source: i % 3 ? 'entry' : 'payment', amount: 100 + i,
  occurred_at: new Date(Date.UTC(2026, 3, 1 + i)).toISOString(), payment_mode: i % 3 ? null : 'upi', reference: i % 3 ? null : `UTR${i}`,
  notes: i === 1 ? 'அரிசி மூட்டை' : '', created_at: '', updated_at: '', running_balance: i,
});
const data: Statement = {
  customer: { id: 'c', code: 'CUS-0001', name: 'மீனா Meena', mobile: '9876543210', description: '', is_active: true, added_on: '2026-04-01', registration_name_1: '', registration_name_2: '', created_at: '', updated_at: '', total_credit: 0, total_debit: 0, total_received: 0, balance: 0, last_transaction_at: null },
  business: { name: 'Sri Stores', phone: null }, from: null, to: null,
  opening_balance: 0, total_debit: 123456.5, total_credit: 100, total_received: 100, closing_balance: 123356.5,
  entries: Array.from({ length: 80 }, (_, i) => entry(i)),
};
const EXPECTED: Record<ReportKind, string[]> = {
  ledger: ['Ledger statement', 'UTR3', 'Closing balance', 'Balance due', 'Page 1 of'],
  transactions: ['Transaction report', 'Credit', 'Debit', 'UPI'],
  summary: ['Apr 2026', 'May 2026', 'Jun 2026', 'Net'],
  payments: ['Payment history', 'Pending amount', 'UTR3'],
  outstanding: ['owes Sri Stores', 'as of 28 Dec 2026'],
};
// pdftotext (poppler) reads back what a person would see. Skipped where it is not installed.
const hasPoppler = (() => { try { execFileSync('pdftotext', ['-v'], { stdio: 'ignore' }); return true; } catch { return false; } })();

it.each(REPORTS.map((r) => r.kind))('renders the %s report', async (kind) => {
  const pdf = await renderStatement(data, kind, new Date('2026-12-28T00:00:00Z'));
  expect(pdf.subarray(0, 5).toString()).toBe('%PDF-');
  if (process.env.PDF_OUT) (await import('node:fs')).writeFileSync(`${process.env.PDF_OUT}/${kind}.pdf`, pdf);
  if (!hasPoppler) return;
  const text = execFileSync('pdftotext', ['-layout', '-', '-'], { input: pdf, encoding: 'utf8' });
  for (const part of EXPECTED[kind]) expect(text).toContain(part);
  // The amount owed is the point of every report: once in the totals, and again in the box or closing line.
  expect(text.split('1,23,356.50').length - 1).toBeGreaterThanOrEqual(kind === 'payments' ? 1 : 2);
});
