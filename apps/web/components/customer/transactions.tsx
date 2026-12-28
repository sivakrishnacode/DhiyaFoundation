'use client';
import { useState } from 'react';
import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { ReceiptText } from 'lucide-react';
import { endOfDay, formatDateTime, formatMoney, modeLabel, startOfDay, type Customer, type LedgerEntry, type TxnType } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { Badge, Button, Empty, LoadError, Pager, RowsSkeleton, TextField, SelectField } from '../ui';
import { EntryDetails } from './entry-details';

const BLANK = { type: 'all' as TxnType | 'all', from: '', to: '', page: 0 };

export function Transactions({ customer: c }: { customer: Customer }) {
  const [f, setF] = useState(BLANK);
  const [open, setOpen] = useState<LedgerEntry | null>(null);
  const list = useQuery({
    queryKey: ['entries', c.id, 'transactions', f], placeholderData: keepPreviousData,
    queryFn: () => getApi().entries({ customerId: c.id, type: f.type, page: f.page, from: f.from ? startOfDay(f.from) : undefined, to: f.to ? endOfDay(f.to) : undefined }),
  });
  const filtered = f.type !== 'all' || Boolean(f.from || f.to);
  return (
    <>
      <div className="mb-4 grid grid-cols-2 items-end gap-3 sm:flex">
        <TextField label="From" type="date" value={f.from} max={f.to || undefined} onChange={(e) => setF({ ...f, from: e.target.value, page: 0 })} />
        <TextField label="To" type="date" value={f.to} min={f.from || undefined} onChange={(e) => setF({ ...f, to: e.target.value, page: 0 })} />
        <SelectField label="Type" value={f.type} onChange={(e) => setF({ ...f, type: e.target.value as TxnType | 'all', page: 0 })}><option value="all">All types</option><option value="credit">Credit</option><option value="debit">Debit</option></SelectField>
        {filtered && <Button variant="ghost" onClick={() => setF(BLANK)}>Clear</Button>}
      </div>
      <div className="card overflow-hidden">
        {list.isError ? <LoadError error={list.error} retry={list.refetch} /> : !list.data ? <RowsSkeleton /> : list.data.total === 0
          ? <Empty icon={ReceiptText} title={filtered ? 'Nothing in this range' : 'No transactions yet'} body={filtered ? 'Choose other dates or clear the filters.' : 'Entries and payments for this customer appear here.'} /> : (
          <table className="w-full text-left">
            <thead className="hidden border-b border-line text-sm text-muted sm:table-header-group"><tr><th className="px-4 py-3 font-medium">Date and time</th><th className="px-4 font-medium">Type</th><th className="px-4 font-medium">Mode</th><th className="px-4 font-medium">Notes</th><th className="px-4 text-right font-medium">Amount</th></tr></thead>
            <tbody className="divide-y divide-line">{list.data.rows.map((e) => (
              <tr key={e.id} onClick={() => setOpen(e)} className="cursor-pointer hover:bg-canvas">
                <td className="px-4 py-3"><button type="button" className="tnum text-left font-medium">{formatDateTime(e.occurred_at)}</button><span className="block text-sm text-muted sm:hidden">{e.type === 'credit' ? 'Credit' : 'Debit'}{e.payment_mode && ` · ${modeLabel(e.payment_mode)}`}</span></td>
                <td className="hidden px-4 sm:table-cell"><Badge tone={e.type}>{e.type === 'credit' ? 'Credit' : 'Debit'}</Badge></td>
                <td className="hidden px-4 sm:table-cell">{modeLabel(e.payment_mode)}</td>
                <td className="hidden max-w-0 truncate px-4 text-muted sm:table-cell lg:w-1/3">{e.notes || '-'}</td>
                <td className={`tnum whitespace-nowrap px-4 text-right font-semibold ${e.type === 'credit' ? 'text-credit' : 'text-debit'}`}>{formatMoney(e.amount)}</td>
              </tr>
            ))}</tbody>
          </table>
        )}
        {list.data && <Pager page={f.page} total={list.data.total} onPage={(page) => setF({ ...f, page })} />}
      </div>
      {open && <EntryDetails entry={open} onClose={() => setOpen(null)} />}
    </>
  );
}
