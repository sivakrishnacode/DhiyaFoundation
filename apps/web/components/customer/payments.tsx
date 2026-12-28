'use client';
import { useState } from 'react';
import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { HandCoins, Wallet } from 'lucide-react';
import { formatDateTime, formatMoney, modeLabel, type Customer, type LedgerEntry } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { Button, Empty, LoadError, Pager, RowsSkeleton, Stat } from '../ui';
import { EntryDetails } from './entry-details';
import { EntryForm } from './entry-form';

export function Payments({ customer: c }: { customer: Customer }) {
  const [page, setPage] = useState(0);
  const [adding, setAdding] = useState(false);
  const [open, setOpen] = useState<LedgerEntry | null>(null);
  const pending = Math.max(0, c.balance);
  const list = useQuery({ queryKey: ['entries', c.id, 'payments', page], queryFn: () => getApi().entries({ customerId: c.id, source: 'payment', page }), placeholderData: keepPreviousData });
  return (
    <>
      <div className="grid grid-cols-2 gap-3">
        <Stat label="Total received" value={c.total_received} tone="text-credit" />
        <Stat label="Pending amount" value={pending} tone={pending ? 'text-debit' : ''} />
      </div>
      <Button variant="credit" icon={HandCoins} onClick={() => setAdding(true)} className="my-4 w-full sm:w-auto">Record payment</Button>
      <section className="card overflow-hidden">
        <h2 className="px-4 pt-4 font-semibold">Payment history</h2>
        {list.isError ? <LoadError error={list.error} retry={list.refetch} /> : !list.data ? <RowsSkeleton /> : list.data.total === 0
          ? <Empty icon={Wallet} title="No payments yet" body="Payments you record here also reduce the ledger balance." /> : (
          <ul className="mt-2 divide-y divide-line">{list.data.rows.map((e) => (
            <li key={e.id}><button type="button" onClick={() => setOpen(e)} className="flex min-h-16 w-full items-center justify-between gap-4 px-4 py-3 text-left hover:bg-canvas">
              <span className="min-w-0"><span className="block font-medium">{modeLabel(e.payment_mode)}</span><span className="tnum block truncate text-sm text-muted">{formatDateTime(e.occurred_at)}{e.reference && ` · Ref ${e.reference}`}</span>{e.notes && <span className="block truncate text-sm text-muted">{e.notes}</span>}</span>
              <span className="tnum font-semibold text-credit">{formatMoney(e.amount)}</span>
            </button></li>
          ))}</ul>
        )}
        {list.data && <Pager page={page} total={list.data.total} onPage={setPage} />}
      </section>
      {adding && <EntryForm customerId={c.id} kind="payment" pending={pending} onClose={() => setAdding(false)} />}
      {open && <EntryDetails entry={open} onClose={() => setOpen(null)} />}
    </>
  );
}
