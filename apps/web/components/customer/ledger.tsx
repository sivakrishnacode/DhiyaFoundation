'use client';
import { useState } from 'react';
import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { ArrowDownLeft, ArrowUpRight, NotebookPen } from 'lucide-react';
import { balanceLabel, formatDate, formatMoney, formatTime, type Customer, type LedgerEntry } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { Button, Empty, LoadError, Pager, RowsSkeleton, Stat, balanceTone } from '../ui';
import { EntryDetails } from './entry-details';
import { EntryForm, type EntryKind } from './entry-form';

export const entryTitle = (e: LedgerEntry) => e.notes || (e.source === 'payment' ? 'Payment received' : e.type === 'credit' ? 'You got' : 'You gave');

export function Ledger({ customer: c }: { customer: Customer }) {
  const [page, setPage] = useState(0);
  const [form, setForm] = useState<EntryKind | null>(null);
  const [open, setOpen] = useState<LedgerEntry | null>(null);
  const list = useQuery({ queryKey: ['entries', c.id, 'ledger', page], queryFn: () => getApi().entries({ customerId: c.id, page }), placeholderData: keepPreviousData });
  return (
    <>
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
        <Stat label="Total debit" value={c.total_debit} tone="text-debit" />
        <Stat label="Total credit" value={c.total_credit} tone="text-credit" />
        <div className="col-span-2 sm:col-span-1"><Stat label={c.balance === 0 ? 'Current balance' : `Current balance: ${balanceLabel(c.balance).toLowerCase()}`} value={Math.abs(c.balance)} tone={balanceTone(c.balance)} /></div>
      </div>
      <div className="my-4 grid grid-cols-2 gap-3 sm:flex">
        <Button variant="debit" icon={ArrowUpRight} onClick={() => setForm('debit')}>You gave</Button>
        <Button variant="credit" icon={ArrowDownLeft} onClick={() => setForm('credit')}>You got</Button>
      </div>
      <div className="card overflow-hidden">
        {list.isError ? <LoadError error={list.error} retry={list.refetch} /> : !list.data ? <RowsSkeleton /> : list.data.total === 0
          ? <Empty icon={NotebookPen} title="No entries yet" body="Use “You gave” for goods or money given on credit, and “You got” when it comes back." /> : (
          <table className="w-full text-left">
            <thead className="border-b border-line text-sm text-muted"><tr><th className="px-4 py-3 font-medium">Entry</th><th className="px-2 text-right font-medium sm:px-4">Debit</th><th className="px-2 text-right font-medium sm:px-4">Credit</th><th className="hidden px-4 text-right font-medium sm:table-cell">Balance</th></tr></thead>
            <tbody className="divide-y divide-line">{list.data.rows.map((e) => (
              <tr key={e.id} onClick={() => setOpen(e)} className="cursor-pointer hover:bg-canvas">
                <td className="w-full max-w-0 px-4 py-3 sm:w-auto sm:max-w-sm"><button type="button" className="block w-full truncate text-left font-medium">{entryTitle(e)}</button><span className="tnum block text-sm text-muted">{formatDate(e.occurred_at)}<span className="hidden sm:inline">, {formatTime(e.occurred_at)}</span></span><span className="tnum block text-sm text-muted sm:hidden">Bal. {formatMoney(e.running_balance)}</span></td>
                <td className="tnum whitespace-nowrap px-2 text-right font-semibold text-debit sm:px-4">{e.type === 'debit' && formatMoney(e.amount)}</td>
                <td className="tnum whitespace-nowrap px-2 pr-4 text-right font-semibold text-credit sm:px-4">{e.type === 'credit' && formatMoney(e.amount)}</td>
                <td className="tnum hidden whitespace-nowrap px-4 text-right sm:table-cell">{formatMoney(e.running_balance)}</td>
              </tr>
            ))}</tbody>
          </table>
        )}
        {list.data && <Pager page={page} total={list.data.total} onPage={setPage} />}
      </div>
      {form && <EntryForm customerId={c.id} kind={form} onClose={() => setForm(null)} />}
      {open && <EntryDetails entry={open} onClose={() => setOpen(null)} />}
    </>
  );
}
