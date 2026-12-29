import { describe, expect, it } from 'vitest';
import {
  customerSchema, endOfDay, entrySchema, fieldErrors, formatDate, formatMoney, friendlyError, fromDateTimeInput,
  isReplay, mimeTypeFor, monthlyTotals, newCustomerSchema, passwordSchema, startOfDay, toDateTimeInput, whatsappUrl,
} from './index';

describe('format', () => {
  it('uses Indian grouping and shows paise only when present', () => {
    expect(formatMoney(1234567)).toBe('₹12,34,567');
    expect(formatMoney(1234.5)).toBe('₹1,234.50');
    expect(formatMoney(0.05)).toBe('₹0.05');
    expect(formatMoney(-50)).toBe('-₹50');
    expect(formatMoney(0)).toBe('₹0');
  });
  it('works in IST regardless of the machine zone', () => {
    expect(formatDate('2026-03-31T19:00:00Z')).toContain('01');
    expect(startOfDay('2026-04-01')).toBe('2026-03-31T18:30:00.000Z');
    expect(endOfDay('2026-04-01')).toBe('2026-04-01T18:30:00.000Z');
    expect(toDateTimeInput(fromDateTimeInput('2026-04-01T09:15'))).toBe('2026-04-01T09:15');
  });
  it('adds the Indian country code for WhatsApp', () => {
    expect(whatsappUrl('9876543210', 'a & b')).toBe('https://wa.me/919876543210?text=a%20%26%20b');
    expect(whatsappUrl('+6591234567', 'x')).toContain('/6591234567?');
  });
});

describe('validation', () => {
  const entry = { type: 'debit', amount: '1,250.50', occurred_at: '2026-04-01T09:15', notes: '' };
  it('parses a valid entry', () => {
    expect(entrySchema.parse(entry)).toMatchObject({ amount: 1250.5, type: 'debit' });
  });
  it.each(['0', '-5', '1.234', 'abc', ''])('rejects amount %s', (amount) => {
    expect(entrySchema.safeParse({ ...entry, amount }).success).toBe(false);
  });
  it('normalises mobiles and explains a bad one', () => {
    const base = { name: 'A', mobile: '98765 43210', description: '', is_active: true };
    expect(customerSchema.parse(base)).toMatchObject({ mobile: '9876543210' });
    const bad = customerSchema.safeParse({ ...base, mobile: '12' });
    expect(bad.success ? {} : fieldErrors(bad.error)).toEqual({ mobile: 'Enter a valid mobile number' });
  });
  it('takes a new customer with or without a first amount', () => {
    const base = { name: 'A', mobile: '9876543210', description: '', type: 'debit', occurred_at: '2026-04-01T09:15' };
    expect(newCustomerSchema.parse({ ...base, amount: '' }).amount).toBeNull();
    expect(newCustomerSchema.parse({ ...base, amount: '1,500' }).amount).toBe(1500);
    const bad = newCustomerSchema.safeParse({ ...base, amount: 'abc' });
    expect(bad.success ? {} : fieldErrors(bad.error)).toEqual({ amount: 'Enter an amount with up to 2 decimals' });
  });
  it('checks a new password', () => {
    const bad = passwordSchema.safeParse({ current: 'x', password: 'long-enough', confirm: 'different' });
    expect(bad.success ? {} : fieldErrors(bad.error)).toEqual({ confirm: 'The passwords do not match' });
  });
  it('accepts only photos and PDFs', () => {
    expect([mimeTypeFor('Bill.JPG'), mimeTypeFor('a.b.pdf'), mimeTypeFor('x.exe')]).toEqual(['image/jpeg', 'application/pdf', undefined]);
  });
});

it('explains duplicate errors and treats a replay as success', () => {
  const dup = (c: string) => ({ code: '23505', message: `duplicate key value violates unique constraint "${c}"` });
  expect(friendlyError(dup('customers_owner_mobile_key'))).toMatch(/mobile/);
  expect(friendlyError(dup('transactions_reference_key'))).toMatch(/UTR/);
  expect(isReplay(dup('transactions_request_key'))).toBe(true);
});

it('totals months without float drift', () => {
  const e = (amount: number) => ({ type: 'debit' as const, amount, occurred_at: '2026-04-05T00:00:00Z' });
  expect(monthlyTotals([e(0.1), e(0.2)])[0]?.debit).toBe(0.3);
});
