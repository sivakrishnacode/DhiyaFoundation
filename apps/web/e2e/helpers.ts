import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { expect, test as base, type Page } from '@playwright/test';

const url = process.env.SUPABASE_URL!;
if (!/127\.0\.0\.1|localhost/.test(url ?? '')) throw new Error('Browser tests only run against local Supabase: npm run test:e2e');

export interface Account { email: string; password: string; db: SupabaseClient; token: string }
export async function newAccount(name: string): Promise<Account> {
  const db = createClient(url, process.env.SUPABASE_PUBLISHABLE_KEY!, { auth: { persistSession: false } });
  const email = `e2e-${Date.now()}-${Math.random().toString(36).slice(2, 8)}@example.com`;
  const password = 'correct-horse-9';
  const { data, error } = await db.auth.signUp({ email, password, options: { data: { business_name: name } } });
  if (error) throw error;
  return { email, password, db, token: data.session!.access_token };
}
export async function signIn(page: Page, a: Account) {
  await page.goto('/login');
  await page.getByLabel('Email').fill(a.email);
  await page.getByLabel('Password').fill(a.password);
  await page.getByRole('button', { name: 'Sign in' }).click();
  await expect(page.getByRole('heading', { level: 1 })).not.toHaveText('Sign in');
}
export async function seedCustomer(a: Account, name = 'Ravi Kumar', mobile = '9876543210') {
  const { data, error } = await a.db.from('customers').insert({ name, mobile }).select('id').single();
  if (error) throw error;
  return data.id as string;
}
export const test = base.extend<{ account: Account }>({
  account: async ({ page }, use) => { const a = await newAccount('Sri Stores'); await signIn(page, a); await use(a); },
});
export { expect };
