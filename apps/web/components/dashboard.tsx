'use client';
import Link from 'next/link';
import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { CalendarCheck, Plus } from 'lucide-react';
import { formatDateTime, formatMoney, sumAmounts } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { CustomerForm } from './customer-form';
import { Badge, Button, Empty, LoadError, RowsSkeleton, Skeleton, Stat, buttonClass } from './ui';

export function Dashboard() {
  const [adding, setAdding] = useState(false);
  const profile = useQuery({ queryKey: ['profile'], queryFn: () => getApi().profile() });
  const summary = useQuery({ queryKey: ['dashboard'], queryFn: () => getApi().dashboard() });
  const due = useQuery({ queryKey: ['reminders', 'next'], queryFn: () => getApi().reminders({ open: true, limit: 5 }) });
  const loans = useQuery({ queryKey: ['follow-ups'], queryFn: () => getApi().followUps() });
  const s = summary.data;

  return (
    <>
      <header className="mb-6 flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-semibold">{profile.data?.business_name ?? 'Dashboard'}</h1>
        <Button icon={Plus} onClick={() => setAdding(true)}>Add customer</Button>
      </header>
      {summary.isError ? <div className="card"><LoadError error={summary.error} retry={summary.refetch} /></div> : !s ? (
        <div role="status" aria-label="Loading" className="grid gap-4 lg:grid-cols-3"><Skeleton className="h-44" /><Skeleton className="h-44 lg:col-span-2" /></div>
      ) : (
        <div className="fade grid gap-4 lg:grid-cols-3">
          <section className="flex flex-col justify-between rounded-[14px] bg-brand p-5 text-white">
            <div>
              <h2 className="text-sm text-white/80">Total outstanding</h2>
              <p className="tnum mt-1 text-4xl font-semibold tracking-tight">{formatMoney(s.total_outstanding)}</p>
            </div>
            <p className="mt-6 text-sm text-white/80">
              {s.pending_customers === 0 ? 'No pending payments' : `Pending from ${s.pending_customers} ${s.pending_customers === 1 ? 'customer' : 'customers'}`}
              {s.total_advance > 0 && <><br />{formatMoney(s.total_advance)} held as advance</>}
            </p>
          </section>
          <section aria-label="Totals" className="grid grid-cols-2 gap-4 lg:col-span-2">
            <Stat label="Total debit" value={s.total_debit} tone="text-debit" hint="You gave" />
            <Stat label="Total credit" value={s.total_credit} tone="text-credit" hint="You got" />
            <Stat label="Customers" value={String(s.total_customers)} hint={`${s.active_customers} active`} />
            <Stat label="Follow-up loans" value={loans.data ? String(loans.data.length) : '-'} hint={loans.data?.length ? `${formatMoney(sumAmounts(loans.data.map((l) => l.loan_amount)))} in total` : undefined} />
          </section>
        </div>
      )}
      <div className="mt-6">
        <section className="card overflow-hidden">
          <div className="flex items-center justify-between px-4 pt-4"><h2 className="font-semibold">Next reminders</h2><Link href="/reminders" className="text-sm font-semibold text-brand">See all</Link></div>
          {due.isError ? <LoadError error={due.error} retry={due.refetch} /> : !due.data ? <RowsSkeleton rows={3} /> : due.data.length === 0 ? (
            <Empty icon={CalendarCheck} title="No reminders due" body="Open a customer to set one."><Link href="/customers" className={buttonClass('secondary')}>Go to customers</Link></Empty>
          ) : (
            <ul className="mt-2 divide-y divide-line">{due.data.map((r) => (
              <li key={r.id}><Link href={`/customers/${r.customer_id}?tab=reminders`} className="flex min-h-14 items-center justify-between gap-3 px-4 py-2 hover:bg-canvas">
                <span className="min-w-0"><span className="block truncate font-medium">{r.customer_name}</span><span className="block truncate text-sm text-muted">{formatDateTime(r.due_at)}</span></span>
                {r.status === 'overdue' ? <Badge tone="debit">Overdue</Badge> : r.amount && <span className="tnum font-semibold">{formatMoney(r.amount)}</span>}
              </Link></li>
            ))}</ul>
          )}
        </section>
      </div>
      {adding && <CustomerForm onClose={() => setAdding(false)} />}
    </>
  );
}
