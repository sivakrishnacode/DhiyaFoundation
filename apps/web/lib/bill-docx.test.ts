import { writeFileSync } from 'node:fs';
import { strFromU8, unzipSync } from 'fflate';
import { expect, it } from 'vitest';
import { renderBill } from './bill-docx';

const rows = [
  { customer_name: 'Mr.Test Customer', details: 'Branch - Main Road Loan A\\c No- 10000000001 RLMS ID -500000000000001', loan_amount: 2500000, sanctioned_at: '2026-11-11T19:00:00Z', disbursed_at: '2026-11-12T05:00:00Z' },
  { customer_name: 'Anbu & Sons <Traders>', details: 'Branch - Test Branch Loan A\\c No- 10000000002 RLMS ID -500000000000002 Insurance - SBI General', loan_amount: 1500000, sanctioned_at: '2026-11-12T05:00:00Z', disbursed_at: null },
];

it('fills the bill and leaves only the form fields open', () => {
  const file = renderBill(rows, '2026-11');
  if (process.env.BILL_OUT) writeFileSync(process.env.BILL_OUT, file);
  const files = unzipSync(file);
  const xml = strFromU8(files['word/document.xml']!);
  for (const text of ['500000000000001', '10000000001', 'Main Road', 'Rs.25,00,000/-', '12-11-2026', 'Rs.40,00,000/-', 'Anbu &amp; Sons &lt;Traders&gt;', 'November 2026']) expect(xml).toContain(text);
  expect(strFromU8(files['word/settings.xml']!)).toContain('w:edit="forms" w:enforcement="1"');
  const names = [...xml.matchAll(/<w:ffData><w:name w:val="(\w+)"\/><w:enabled\/>/g)].map((m) => m[1]);
  expect(names).toEqual(['BillMonth', 'BillDate', 'NameOfMA', 'AccountNumber', 'BuilderName', 'SubmittedThrough', 'Sourcing1', 'Rem1', 'Sourcing2', 'Rem2']);
});
