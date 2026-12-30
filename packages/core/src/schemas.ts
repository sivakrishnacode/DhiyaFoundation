import { z } from 'zod';

const mobile = z.string()
  .transform((v) => v.replace(/[\s()-]/g, ''))
  .pipe(z.string().regex(/^\+?[0-9]{8,15}$/, 'Enter a valid mobile number'));

const amount = z.string().trim()
  .transform((v) => v.replace(/,/g, ''))
  .pipe(z.string().regex(/^\d{1,12}(\.\d{1,2})?$/, 'Enter an amount with up to 2 decimals'))
  .transform(Number)
  .refine((n) => n > 0, 'Amount must be more than zero');

const dateTime = z.string().regex(/^\d{4}-\d\d-\d\dT\d\d:\d\d$/, 'Choose a date and time');
const date = z.string().regex(/^\d{4}-\d\d-\d\d$/, 'Choose a date');
const type = z.enum(['credit', 'debit']);
const longText = z.string().trim().max(500, 'Keep this under 500 characters');

export const customerSchema = z.object({
  name: z.string().trim().min(1, 'Enter the customer name').max(100, 'Keep this under 100 characters'),
  mobile,
  description: longText,
  added_on: date,
  is_active: z.boolean(),
});
export type CustomerInput = z.output<typeof customerSchema>;

/** The add form also takes the first entry. No amount means no entry. Its date is also the customer's date. */
export const newCustomerSchema = customerSchema.omit({ is_active: true, added_on: true }).extend({
  amount: z.union([z.literal('').transform(() => null), amount]),
  type,
  occurred_at: dateTime,
});
export type NewCustomerInput = z.output<typeof newCustomerSchema>;

export const entrySchema = z.object({
  type,
  amount,
  occurred_at: dateTime,
  notes: longText,
});
export type EntryInput = z.output<typeof entrySchema>;

const shortText = (max: number) => z.string().trim().max(max, `Keep this under ${max} characters`);
export const registrationSchema = z.object({ registration_name_1: shortText(100), registration_name_2: shortText(100) });
export type RegistrationInput = z.output<typeof registrationSchema>;

export const followUpSchema = z.object({
  customer_name: shortText(100).min(1, 'Enter the customer name'),
  project_name: shortText(150),
  loan_amount: amount,
  bank: shortText(100),
});
export type FollowUpInput = z.output<typeof followUpSchema>;

export const sanctionSchema = z.object({
  sanctioned_on: date,
  reference: shortText(100),
  applicant: shortText(100).min(1, 'Enter the applicant name'),
  co_applicant: shortText(100),
  registration_name: shortText(100),
  flat: shortText(100),
  sanction_amount: amount,
  disbursement_amount: z.union([z.literal('').transform(() => null), amount]),
});
export type SanctionInput = z.output<typeof sanctionSchema>;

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

export const passwordSchema = z.object({
  current: z.string().min(1, 'Enter your current password'),
  password: z.string().min(8, 'Use at least 8 characters'),
  confirm: z.string(),
}).refine((v) => v.password === v.confirm, { path: ['confirm'], message: 'The passwords do not match' });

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
