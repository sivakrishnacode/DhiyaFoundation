import { readFile } from 'node:fs/promises';
import { expect, newAccount, seedCustomer, test } from './helpers';

test('sign up, then add, edit, search, deactivate and delete a customer', async ({ page }) => {
  await page.goto('/customers');
  await expect(page).toHaveURL(/\/login\?next=%2Fcustomers/);
  await page.getByRole('link', { name: 'Create an account' }).click();
  await page.getByLabel('Business name').fill('Anbu Traders');
  await page.getByLabel('Email').fill(`signup-${Date.now()}@example.com`);
  await page.getByLabel('Password').fill('correct-horse-9');
  await page.getByRole('button', { name: 'Create account' }).click();
  await expect(page.getByRole('heading', { name: 'Anbu Traders' })).toBeVisible();

  await page.getByRole('button', { name: 'Add customer' }).click();
  const dialog = page.getByRole('dialog');
  await dialog.getByRole('button', { name: 'Add customer' }).click();
  await expect(dialog.getByText('Enter the customer name')).toBeVisible();
  await dialog.getByLabel('Customer name').fill('Meena');
  await dialog.getByLabel('Mobile number').fill('98765 43210');
  await dialog.getByLabel(/Amount/).fill('250');
  await dialog.getByLabel('PDF', { exact: true }).setInputFiles({ name: 'bill.pdf', mimeType: 'application/pdf', buffer: Buffer.from('%PDF-1.4') });
  await dialog.getByLabel('Description (optional)').fill('Rice shop');
  await dialog.getByRole('button', { name: 'Add customer' }).click();
  await expect(page.getByRole('heading', { name: 'Meena' })).toBeVisible();
  await expect(page.getByText('CUS-0001 · 9876543210')).toBeVisible();
  await expect(page.getByTestId('balance')).toHaveText('₹250');

  await page.getByRole('tab', { name: 'Personal details' }).click();
  await expect(page.getByRole('button', { name: 'Download bill.pdf' })).toBeVisible();
  await page.getByRole('button', { name: 'Edit' }).click();
  await dialog.getByLabel('Description (optional)').fill('Rice mill');
  await dialog.getByRole('button', { name: 'Save changes' }).click();
  await expect(page.getByText('Description: Rice shop → Rice mill')).toBeVisible();
  await page.getByRole('switch', { name: /Active customer/ }).click();
  await expect(page.getByText('Inactive', { exact: true })).toBeVisible();

  await page.getByRole('link', { name: 'Customers' }).first().click();
  await page.getByRole('searchbox').fill('43210');
  await expect(page.getByRole('link', { name: 'Meena' })).toBeVisible();
  await page.getByLabel('Status').selectOption('active');
  await expect(page.getByText('No customers match')).toBeVisible();
  await page.getByRole('button', { name: 'Clear filters' }).click();
  await page.getByRole('link', { name: 'Meena' }).click();
  await page.getByRole('button', { name: 'Delete customer' }).click();
  await dialog.getByRole('button', { name: 'Delete' }).click();
  await expect(page.getByText('Add your first customer')).toBeVisible();
});

test('ledger and transactions stay in step', async ({ page, account }) => {
  const id = await seedCustomer(account);
  await page.goto(`/customers/${id}?tab=ledger`);
  const dialog = page.getByRole('dialog');
  await page.getByRole('button', { name: 'You gave' }).click();
  await dialog.getByLabel('Amount (₹)').fill('0');
  await dialog.getByRole('button', { name: 'Save entry' }).click();
  await expect(dialog.getByText('Amount must be more than zero')).toBeVisible();
  await dialog.getByLabel('Amount (₹)').fill('1,500.50');
  await dialog.getByLabel('Description (optional)').fill('Rice bags');
  await dialog.getByRole('button', { name: 'Save entry' }).dblclick();
  await expect(dialog).toBeHidden();
  await expect(page.getByTestId('balance')).toHaveText('₹1,500.50');

  await page.getByRole('button', { name: 'You got' }).click();
  await dialog.getByLabel('Amount (₹)').fill('200');
  await dialog.getByRole('button', { name: 'Save entry' }).click();
  await expect(page.getByTestId('balance')).toHaveText('₹1,300.50');

  await expect(page.getByRole('tab', { name: 'Payments' })).toHaveCount(0);

  await page.getByRole('tab', { name: 'Transactions' }).click();
  const panel = page.getByRole('tabpanel', { name: 'Transactions' });
  await expect(panel.locator('tbody tr')).toHaveCount(2);
  await panel.getByLabel('Type').selectOption('debit');
  await expect(panel.locator('tbody tr')).toHaveCount(1);
  // the filter survives switching sections
  await page.getByRole('tab', { name: 'Ledger' }).click();
  await page.getByRole('tab', { name: 'Transactions' }).click();
  await expect(panel.locator('tbody tr')).toHaveCount(1);
  await panel.locator('tbody tr').click();
  await dialog.getByRole('button', { name: 'Edit' }).click();
  await dialog.getByLabel('Amount (₹)').fill('2000');
  await dialog.getByRole('button', { name: 'Save changes' }).click();
  await expect(page.getByTestId('balance')).toHaveText('₹1,800');
  await panel.locator('tbody tr').click();
  await dialog.getByText('Change history').click();
  await expect(dialog.getByText('Amount: ₹1,500.50 → ₹2,000')).toBeVisible();
  await dialog.getByRole('button', { name: 'Delete' }).click();
  await dialog.getByRole('button', { name: 'Delete' }).click();
  await expect(page.getByTestId('balance')).toHaveText('₹200');
  await expect(page.getByText('Advance', { exact: true }).first()).toBeVisible();
});

test('change password', async ({ page, account }) => {
  await page.goto('/settings');
  const fill = async (current: string) => {
    await page.getByLabel('Current password').fill(current);
    await page.getByLabel('New password', { exact: true }).fill('new-horse-battery');
    await page.getByLabel('Confirm new password').fill('new-horse-battery');
    await page.getByRole('button', { name: 'Change password' }).click();
  };
  await fill('wrong-password');
  await expect(page.getByText('Your current password is not correct.')).toBeVisible();
  await fill(account.password);
  await expect(page.getByText('Password changed')).toBeVisible();
});

test('reminders: create, share, complete, edit and delete', async ({ page, account }) => {
  const id = await seedCustomer(account);
  await account.db.from('reminders').insert({ customer_id: id, description: 'Old due', due_at: '2026-01-01T00:00:00Z' });
  await page.goto(`/customers/${id}?tab=reminders`);
  await expect(page.getByText('Overdue', { exact: true })).toBeVisible();
  const dialog = page.getByRole('dialog');
  await page.getByRole('button', { name: 'New reminder' }).click();
  await dialog.getByLabel('Description').fill('Second instalment');
  await dialog.getByLabel(/Amount/).fill('750');
  await dialog.getByRole('button', { name: 'Set reminder' }).click();
  const row = page.getByRole('listitem').filter({ hasText: 'Second instalment' });
  await expect(row.getByText('Pending')).toBeVisible();
  await expect(row.getByRole('link', { name: 'Send on WhatsApp' })).toHaveAttribute('href', /wa\.me\/919876543210\?text=.*Sri%20Stores.*750/);
  await row.getByRole('button', { name: 'Mark completed' }).click();
  await expect(row.getByText('Completed')).toBeVisible();
  await row.getByRole('button', { name: 'Edit reminder' }).click();
  await dialog.getByLabel('Description').fill('Final instalment');
  await dialog.getByRole('button', { name: 'Save changes' }).click();
  const edited = page.getByRole('listitem').filter({ hasText: 'Final instalment' });
  await edited.getByRole('button', { name: 'Delete reminder' }).click();
  await dialog.getByRole('button', { name: 'Delete' }).click();
  await expect(edited).toBeHidden();
});

test('reports preview, export and API protection', async ({ page, account, request }) => {
  const id = await seedCustomer(account);
  await account.db.from('transactions').insert({ customer_id: id, type: 'debit', amount: 900, request_id: crypto.randomUUID() });
  await page.goto(`/customers/${id}?tab=reports`);
  await expect(page.getByText('Closing balance')).toBeVisible();
  for (const name of ['Ledger statement', 'Transaction report', 'Credit and debit summary', 'Payment history', 'Outstanding balance']) {
    await page.getByText(name, { exact: true }).click();
    const download = page.waitForEvent('download');
    await page.getByRole('button', { name: 'Export PDF' }).click();
    const file = await readFile(await (await download).path());
    expect(file.subarray(0, 5).toString()).toBe('%PDF-');
  }
  const path = `/api/customers/${id}/statement`;
  const bearer = (token: string) => ({ headers: { Authorization: `Bearer ${token}` } });
  expect((await request.get(path)).status()).toBe(401);
  expect((await request.get(path, bearer('not-a-token'))).status()).toBe(401);
  expect((await request.get(path, bearer(account.token))).status()).toBe(200);
  expect((await request.get(`${path}?from=2026-02-01&to=2026-01-01`, bearer(account.token))).status()).toBe(400);
  const other = await newAccount('Other');
  expect((await request.get(path, bearer(other.token))).status()).toBe(404);
});

test('a change from another device appears without a reload', async ({ page, account }) => {
  const id = await seedCustomer(account);
  await page.goto(`/customers/${id}?tab=ledger`);
  await expect(page.getByTestId('balance')).toHaveText('₹0');
  await page.waitForTimeout(2500); // let the live connection open
  await account.db.from('transactions').insert({ customer_id: id, type: 'debit', amount: 77, request_id: crypto.randomUUID() });
  await expect(page.getByTestId('balance')).toHaveText('₹77', { timeout: 8000 });
});

test('pagination and dashboard totals', async ({ page, account }) => {
  const { data } = await account.db.from('customers')
    .insert(Array.from({ length: 25 }, (_, i) => ({ name: `Customer ${String(i).padStart(2, '0')}`, mobile: `98765000${String(i).padStart(2, '0')}` }))).select('id');
  await account.db.from('transactions').insert([
    { customer_id: data![0]!.id, type: 'debit', amount: 100000, request_id: crypto.randomUUID() },
    { customer_id: data![1]!.id, type: 'credit', amount: 50, request_id: crypto.randomUUID() },
  ]);
  await page.goto('/customers');
  await expect(page.getByText('1 to 20 of 25')).toBeVisible();
  await page.getByRole('button', { name: 'Next page' }).click();
  await expect(page.getByText('21 to 25 of 25')).toBeVisible();
  await expect(page.locator('tbody tr')).toHaveCount(5);
  await page.goto('/');
  await expect(page.getByText('₹1,00,000').first()).toBeVisible();
  await expect(page.getByText('Pending from 1 customer')).toBeVisible();
  await expect(page.getByText('₹50 held as advance')).toBeVisible();
});
