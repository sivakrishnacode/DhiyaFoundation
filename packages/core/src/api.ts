import type { SupabaseClient } from '@supabase/supabase-js';
import { fromDateTimeInput } from './format';
import { isReplay, isSavedFile } from './errors';
import type { PickedFile } from './files';
import { monthDays, monthRange } from './loans';
import type { CustomerInput, EntryInput, FollowUpInput, RegistrationInput, ReminderInput, SanctionInput } from './schemas';
import type {
  Attachment, AttachmentKind, AuditEntry, BillRow, Customer, DashboardSummary, FollowUpLoan, LedgerEntry, Profile, Reminder, Sanction, Statement, TxnType,
} from './types';

export const PAGE_SIZE = 20;

export interface CustomerQuery {
  search?: string;
  /** YYYY-MM: only customers added in this month. */
  month?: string;
  page?: number;
}
export interface EntryQuery {
  customerId: string;
  type?: TxnType | 'all';
  /** ISO, inclusive */ from?: string;
  /** ISO, exclusive */ to?: string;
  ascending?: boolean;
  page?: number;
}
export interface Page<T> { rows: T[]; total: number }

const escapeLike = (s: string) => s.replace(/[\\%_]/g, (c) => `\\${c}`);

type Res<T> = { data: T | null; error: unknown };
function unwrap<T>({ data, error }: Res<unknown>): T {
  if (error) throw error;
  return data as T;
}

export function createApi(db: SupabaseClient) {
  const page = (n = 0): [number, number] => [n * PAGE_SIZE, (n + 1) * PAGE_SIZE - 1];

  const files = () => db.storage.from('attachments');
  async function filePath(customerId: string, id: string) {
    const { data } = await db.auth.getSession();
    return `${data.session?.user.id}/${customerId}/${id}`;
  }

  return {
    async changePassword(current: string, password: string) {
      const { data } = await db.auth.getSession();
      const { error } = await db.auth.signInWithPassword({ email: data.session?.user.email ?? '', password: current });
      if (error) throw error.code === 'invalid_credentials' ? new Error('Your current password is not correct.') : error;
      unwrap(await db.auth.updateUser({ password }));
    },

    profile: async () => unwrap<Profile>(await db.from('profiles').select('id,business_name,phone').single()),
    updateProfile: async (id: string, input: Partial<Omit<Profile, 'id'>>) =>
      void unwrap(await db.from('profiles').update(input).eq('id', id)),

    dashboard: async () => unwrap<DashboardSummary>(await db.rpc('dashboard_summary')),

    async customers(q: CustomerQuery): Promise<Page<Customer>> {
      let query = db.from('customer_balances').select('*', { count: 'exact' });
      const search = q.search?.trim().toLowerCase();
      if (search) query = query.ilike('search_text', `%${escapeLike(search)}%`);
      if (q.month) {
        const { from, to } = monthDays(q.month);
        query = query.gte('added_on', from).lt('added_on', to);
      }
      const { data, error, count } = await query
        .order('added_on', { ascending: false }).order('created_at', { ascending: false }).order('id').range(...page(q.page));
      if (error) throw error;
      return { rows: data as Customer[], total: count ?? 0 };
    },
    /** The date of the first customer, or null when there are none. */
    firstCustomerOn: async () =>
      unwrap<{ added_on: string }[]>(await db.from('customer_balances').select('added_on').order('added_on').limit(1))[0]?.added_on ?? null,
    loanBill: async (month: string) => {
      const { from, to } = monthRange(month);
      return unwrap<BillRow[]>(await db.rpc('loan_bill', { p_from: from, p_to: to }));
    },

    followUps: async () =>
      unwrap<FollowUpLoan[]>(await db.from('follow_up_loans').select('*').order('created_at', { ascending: false }).order('id')),
    createFollowUp: async (input: FollowUpInput) => void unwrap(await db.from('follow_up_loans').insert(input)),
    updateFollowUp: async (id: string, input: FollowUpInput) =>
      void unwrap(await db.from('follow_up_loans').update(input).eq('id', id).select('id').single()),
    deleteFollowUp: async (id: string) => void unwrap(await db.from('follow_up_loans').delete().eq('id', id)),

    sanctions: async () =>
      unwrap<Sanction[]>(await db.from('sanctions').select('*')
        .order('sanctioned_on', { ascending: false }).order('created_at', { ascending: false }).order('id')),
    createSanction: async (input: SanctionInput) => void unwrap(await db.from('sanctions').insert(input)),
    updateSanction: async (id: string, input: SanctionInput) =>
      void unwrap(await db.from('sanctions').update(input).eq('id', id).select('id').single()),
    deleteSanction: async (id: string) => void unwrap(await db.from('sanctions').delete().eq('id', id)),

    customer: async (id: string) =>
      unwrap<Customer | null>(await db.from('customer_balances').select('*').eq('id', id).maybeSingle()),
    createCustomer: async (input: CustomerInput) =>
      unwrap<{ id: string }>(await db.from('customers').insert(input).select('id').single()),
    updateCustomer: async (id: string, input: Partial<CustomerInput>) =>
      void unwrap(await db.from('customers').update(input).eq('id', id).select('id').single()),
    updateRegistration: async (id: string, input: RegistrationInput) =>
      void unwrap(await db.from('customers').update(input).eq('id', id).select('id').single()),
    deleteCustomer: async (id: string) => void unwrap(await db.rpc('delete_customer', { p_id: id })),

    async entries(q: EntryQuery): Promise<Page<LedgerEntry>> {
      let query = db.from('ledger_entries').select('*', { count: 'exact' }).eq('customer_id', q.customerId);
      if (q.type && q.type !== 'all') query = query.eq('type', q.type);
      if (q.from) query = query.gte('occurred_at', q.from);
      if (q.to) query = query.lt('occurred_at', q.to);
      const ascending = q.ascending ?? false;
      const { data, error, count } = await query
        .order('occurred_at', { ascending }).order('created_at', { ascending }).order('id', { ascending })
        .range(...page(q.page));
      if (error) throw error;
      return { rows: data as LedgerEntry[], total: count ?? 0 };
    },
    /** Returns the entry's id, also when an earlier attempt with this request id already saved it. */
    async createEntry(customerId: string, input: EntryInput, requestId: string): Promise<string> {
      const { data, error } = await db.from('transactions').insert({
        ...input, occurred_at: fromDateTimeInput(input.occurred_at),
        customer_id: customerId, source: 'entry', request_id: requestId,
      }).select('id').single();
      if (!error) return data.id;
      if (!isReplay(error)) throw error;
      return unwrap<{ id: string }>(await db.from('transactions').select('id').eq('request_id', requestId).single()).id;
    },
    updateEntry: async (id: string, input: EntryInput) =>
      void unwrap(await db.from('transactions')
        .update({ ...input, occurred_at: fromDateTimeInput(input.occurred_at) }).eq('id', id).select('id').single()),
    deleteEntry: async (id: string) => void unwrap(await db.rpc('delete_transaction', { p_id: id })),

    /** Files of one kind: all those of a customer, or only those of one entry. */
    async attachments(customerId: string, entryId?: string, kind: AttachmentKind = 'file'): Promise<Attachment[]> {
      let query = db.from('attachments').select('id,customer_id,transaction_id,kind,name,mime_type,created_at').eq('customer_id', customerId).eq('kind', kind);
      if (entryId) query = query.eq('transaction_id', entryId);
      return unwrap<Attachment[]>(await query.order('created_at', { ascending: false }));
    },
    /** Safe to repeat: a file or row that an earlier attempt saved counts as success. */
    async uploadAttachment(customerId: string, f: PickedFile, entryId?: string, kind: AttachmentKind = 'file') {
      const stored = await files().upload(await filePath(customerId, f.id), f.body, { contentType: f.mimeType });
      if (stored.error && (stored.error as { statusCode?: string }).statusCode !== '409') throw stored.error;
      const { error } = await db.from('attachments').insert({
        id: f.id, customer_id: customerId, transaction_id: entryId ?? null, kind, name: f.name, mime_type: f.mimeType, size_bytes: f.body.size,
      });
      if (error && !isSavedFile(error)) throw error;
    },
    downloadAttachment: async (a: Attachment) => unwrap<Blob>(await files().download(await filePath(a.customer_id, a.id))),
    /** Works for 10 minutes. */
    attachmentUrl: async (a: Attachment) =>
      unwrap<{ signedUrl: string }>(await files().createSignedUrl(await filePath(a.customer_id, a.id), 600)).signedUrl,
    async deleteAttachment(a: Attachment) {
      unwrap(await files().remove([await filePath(a.customer_id, a.id)]));
      unwrap(await db.from('attachments').delete().eq('id', a.id));
    },

    async reminders(q: { customerId?: string; open?: boolean; limit?: number }): Promise<Reminder[]> {
      let query = db.from('reminder_items').select('*');
      if (q.customerId) query = query.eq('customer_id', q.customerId);
      if (q.open) query = query.is('completed_at', null);
      return unwrap<Reminder[]>(await query.order('due_at').order('id').limit(q.limit ?? 200));
    },
    createReminder: async (customerId: string, input: ReminderInput) =>
      void unwrap(await db.from('reminders')
        .insert({ ...input, due_at: fromDateTimeInput(input.due_at), customer_id: customerId })),
    updateReminder: async (id: string, input: ReminderInput) =>
      void unwrap(await db.from('reminders')
        .update({ ...input, due_at: fromDateTimeInput(input.due_at) }).eq('id', id).select('id').single()),
    completeReminder: async (id: string, done: boolean) =>
      void unwrap(await db.from('reminders')
        .update({ completed_at: done ? new Date().toISOString() : null }).eq('id', id).select('id').single()),
    deleteReminder: async (id: string) => void unwrap(await db.rpc('delete_reminder', { p_id: id })),

    statement: async (customerId: string, from?: string | null, to?: string | null) =>
      unwrap<Statement>(await db.rpc('customer_statement', {
        p_customer_id: customerId, p_from: from ?? null, p_to: to ?? null,
      })),
    async audit(q: { customerId?: string; entityId?: string }): Promise<AuditEntry[]> {
      let query = db.from('audit_log').select('id,entity,entity_id,action,old_data,new_data,created_at');
      if (q.customerId) query = query.eq('customer_id', q.customerId);
      if (q.entityId) query = query.eq('entity_id', q.entityId);
      return unwrap<AuditEntry[]>(await query.order('id', { ascending: false }).limit(100));
    },
  };
}
export type Api = ReturnType<typeof createApi>;
