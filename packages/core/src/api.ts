import type { SupabaseClient } from '@supabase/supabase-js';
import { fromDateTimeInput } from './format';
import { isReplay } from './errors';
import type { CustomerInput, EntryInput, ReminderInput } from './schemas';
import type {
  AuditEntry, Customer, DashboardSummary, LedgerEntry, Profile, Reminder, Statement, TxnSource, TxnType,
} from './types';

export const PAGE_SIZE = 20;

export type CustomerSort = 'recent' | 'name' | 'balance';
export interface CustomerQuery {
  search?: string;
  status?: 'all' | 'active' | 'inactive';
  balance?: 'all' | 'due' | 'advance' | 'settled';
  sort?: CustomerSort;
  page?: number;
}
export interface EntryQuery {
  customerId: string;
  type?: TxnType | 'all';
  source?: TxnSource;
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

  return {
    profile: async () => unwrap<Profile>(await db.from('profiles').select('id,business_name,phone').single()),
    updateProfile: async (id: string, input: Partial<Omit<Profile, 'id'>>) =>
      void unwrap(await db.from('profiles').update(input).eq('id', id)),

    dashboard: async () => unwrap<DashboardSummary>(await db.rpc('dashboard_summary')),

    async customers(q: CustomerQuery): Promise<Page<Customer>> {
      let query = db.from('customer_balances').select('*', { count: 'exact' });
      const search = q.search?.trim().toLowerCase();
      if (search) query = query.ilike('search_text', `%${escapeLike(search)}%`);
      if (q.status === 'active') query = query.eq('is_active', true);
      if (q.status === 'inactive') query = query.eq('is_active', false);
      if (q.balance === 'due') query = query.gt('balance', 0);
      if (q.balance === 'advance') query = query.lt('balance', 0);
      if (q.balance === 'settled') query = query.eq('balance', 0);
      if (q.sort === 'name') query = query.order('name');
      else if (q.sort === 'balance') query = query.order('balance', { ascending: false });
      else query = query.order('created_at', { ascending: false });
      const { data, error, count } = await query.order('id').range(...page(q.page));
      if (error) throw error;
      return { rows: data as Customer[], total: count ?? 0 };
    },
    customer: async (id: string) =>
      unwrap<Customer | null>(await db.from('customer_balances').select('*').eq('id', id).maybeSingle()),
    createCustomer: async (input: CustomerInput) =>
      unwrap<{ id: string }>(await db.from('customers').insert(input).select('id').single()),
    updateCustomer: async (id: string, input: Partial<CustomerInput>) =>
      void unwrap(await db.from('customers').update(input).eq('id', id).select('id').single()),
    deleteCustomer: async (id: string) => void unwrap(await db.rpc('delete_customer', { p_id: id })),

    async entries(q: EntryQuery): Promise<Page<LedgerEntry>> {
      let query = db.from('ledger_entries').select('*', { count: 'exact' }).eq('customer_id', q.customerId);
      if (q.type && q.type !== 'all') query = query.eq('type', q.type);
      if (q.source) query = query.eq('source', q.source);
      if (q.from) query = query.gte('occurred_at', q.from);
      if (q.to) query = query.lt('occurred_at', q.to);
      const ascending = q.ascending ?? false;
      const { data, error, count } = await query
        .order('occurred_at', { ascending }).order('created_at', { ascending }).order('id', { ascending })
        .range(...page(q.page));
      if (error) throw error;
      return { rows: data as LedgerEntry[], total: count ?? 0 };
    },
    async createEntry(customerId: string, source: TxnSource, input: EntryInput, requestId: string) {
      const { error } = await db.from('transactions').insert({
        ...input, occurred_at: fromDateTimeInput(input.occurred_at),
        customer_id: customerId, source, request_id: requestId,
      });
      if (error && !isReplay(error)) throw error;
    },
    updateEntry: async (id: string, input: EntryInput) =>
      void unwrap(await db.from('transactions')
        .update({ ...input, occurred_at: fromDateTimeInput(input.occurred_at) }).eq('id', id).select('id').single()),
    deleteEntry: async (id: string) => void unwrap(await db.rpc('delete_transaction', { p_id: id })),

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
