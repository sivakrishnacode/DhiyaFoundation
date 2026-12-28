import { z } from 'zod';

const mobile = z.string()
  .transform((v) => v.replace(/[\s()-]/g, ''))
  .pipe(z.string().regex(/^\+?[0-9]{8,15}$/, 'Enter a valid mobile number'));

const amount = z.string().trim()
  .transform((v) => v.replace(/,/g, ''))
  .pipe(z.string().regex(/^\d{1,12}(\.\d{1,2})?$/, 'Enter an amount with up to 2 decimals'))
  .transform(Number)
  .refine((n) => n > 0, 'Amount must be more than zero');

const optionalText = (max: number) =>
  z.string().trim().max(max, `Keep this under ${max} characters`).transform((v) => v || null);

const dateTime = z.string().regex(/^\d{4}-\d\d-\d\dT\d\d:\d\d$/, 'Choose a date and time');
const mode = z.enum(['cash', 'upi', 'bank_transfer', 'other']);

export const customerSchema = z.object({
  name: z.string().trim().min(1, 'Enter the customer name').max(100, 'Keep this under 100 characters'),
  mobile,
  address: z.string().trim().max(300, 'Keep this under 300 characters'),
  email: z.union([z.literal('').transform(() => null), z.string().trim().email('Enter a valid email')]),
  is_active: z.boolean(),
});
export type CustomerInput = z.output<typeof customerSchema>;

export const entrySchema = z.object({
  type: z.enum(['credit', 'debit']),
  amount,
  occurred_at: dateTime,
  payment_mode: z.union([z.literal('').transform(() => null), mode]),
  reference: optionalText(64),
  notes: z.string().trim().max(500, 'Keep this under 500 characters'),
});
export type EntryInput = z.output<typeof entrySchema>;

export const paymentSchema = entrySchema.extend({ type: z.literal('credit'), payment_mode: mode });

export const reminderSchema = z.object({
  description: z.string().trim().min(1, 'Describe the reminder').max(300, 'Keep this under 300 characters'),
  amount: z.union([z.literal('').transform(() => null), amount]),
  due_at: dateTime,
});
export type ReminderInput = z.output<typeof reminderSchema>;

export const profileSchema = z.object({
  business_name: z.string().trim().min(1, 'Enter your business name').max(80, 'Keep this under 80 characters'),
  phone: z.union([z.literal('').transform(() => null), mobile]),
});

export type FieldErrors = Record<string, string>;
export function fieldErrors(error: z.ZodError): FieldErrors {
  const out: FieldErrors = {};
  for (const issue of error.issues) {
    const key = String(issue.path[0] ?? 'form');
    // Unions report "Invalid input"; surface the message from the meaningful branch.
    const nested = issue.code === 'invalid_union' ? issue.errors.at(-1)?.[0]?.message : undefined;
    out[key] ??= nested ?? issue.message;
  }
  return out;
}
