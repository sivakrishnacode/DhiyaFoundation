'use client';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { Fragment, useEffect, useState } from 'react';
import { keepPreviousData, useMutation, useQuery } from '@tanstack/react-query';
import { FileDown, Plus, Search, UserPlus, Users } from 'lucide-react';
import { balanceLabel, formatDate, formatMoney, monthName, monthOf, monthsSince, type CustomerQuery } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { CustomerForm } from './customer-form';
import { saveBlob } from './files';
import { Badge, Button, Empty, LoadError, Pager, RowsSkeleton, balanceTone } from './ui';

async function downloadBill(month: string) {
  const res = await fetch(`/api/bill?month=${month}`);
  if (!res.ok) {
    const body = await res.json().catch(() => null) as { error?: string } | null;
    throw new Error(body?.error ?? 'The bill could not be created. Try again.');
  }
  saveBlob(await res.blob(), `Bill-${month}.docx`);
}

/** Customers under the month they were added, newest first. Each month has its loan bill as a Word file. */
export function CustomerList() {
  const router = useRouter();
  const [adding, setAdding] = useState(false);
  const [text, setText] = useState('');
  const [q, setQ] = useState<CustomerQuery>({ search: '', month: '', page: 0 });
  useEffect(() => {
    const t = setTimeout(() => setQ((p) => (p.search === text ? p : { ...p, search: text, page: 0 })), 250);
    return () => clearTimeout(t);
  }, [text]);
  const list = useQuery({ queryKey: ['customers', q], queryFn: () => getApi().customers(q), placeholderData: keepPreviousData });
  const first = useQuery({ queryKey: ['customers', 'first'], queryFn: () => getApi().firstCustomerAt() });
  const bill = useMutation({ mutationFn: downloadBill });
  const rows = list.data?.rows ?? [];

  return (
    <>
      <header className="mb-5 flex items-center justify-between gap-3">
        <h1 className="text-2xl font-semibold">Customers</h1>
        <Button icon={Plus} onClick={() => setAdding(true)}>Add customer</Button>
      </header>
      <div className="mb-4 grid gap-2 sm:grid-cols-[1fr_auto]">
        <div className="relative">
          <Search size={18} aria-hidden className="absolute left-3 top-3.5 text-muted" />
          <input type="search" aria-label="Search by name or mobile number" placeholder="Search name or mobile" value={text} onChange={(e) => setText(e.target.value)} className="input !pl-10" />
        </div>
        <select aria-label="Month added" value={q.month} onChange={(e) => setQ((p) => ({ ...p, month: e.target.value, page: 0 }))} className="input">
          <option value="">All months</option>
          {monthsSince(first.data ?? new Date()).map((m) => <option key={m} value={m}>{monthName(m)}</option>)}
        </select>
      </div>
      <div className="card overflow-hidden" aria-busy={list.isFetching}>
        {list.isError ? <LoadError error={list.error} retry={list.refetch} /> : !list.data ? <RowsSkeleton rows={7} /> : rows.length === 0 ? (
          q.search || q.month
            ? <Empty icon={Users} title="No customers match" body="Try another name, number or month."><Button variant="secondary" onClick={() => { setText(''); setQ({ search: '', month: '', page: 0 }); }}>Show all customers</Button></Empty>
            : <Empty icon={UserPlus} title="Add your first customer" body="Then record what you gave and what you got."><Button icon={Plus} onClick={() => setAdding(true)}>Add customer</Button></Empty>
        ) : (
          <table className="w-full text-left">
            <thead className="hidden border-b border-line text-sm text-muted md:table-header-group">
              <tr><th className="px-4 py-3 font-medium">Customer</th><th className="px-4 font-medium">Mobile</th><th className="px-4 font-medium">Last entry</th><th className="px-4 font-medium">Status</th><th className="px-4 text-right font-medium">Balance</th></tr>
            </thead>
            <tbody className="divide-y divide-line">
              {rows.map((c, i) => {
                const month = monthOf(c.created_at);
                return (
                  <Fragment key={c.id}>
                    {(i === 0 || monthOf(rows[i - 1]!.created_at) !== month) && (
                      <tr className="bg-canvas"><th colSpan={5} scope="rowgroup" className="py-1.5 pl-4 pr-2">
                        <span className="flex items-center justify-between gap-3">
                          <span className="font-semibold">{monthName(month)}</span>
                          <Button variant="ghost" icon={FileDown} className="!text-brand" aria-label={`Download the ${monthName(month)} bill as a Word file`} busy={bill.isPending && bill.variables === month} disabled={bill.isPending} onClick={() => bill.mutate(month)}>Word bill</Button>
                        </span>
                      </th></tr>
                    )}
                    <tr onClick={() => router.push(`/customers/${c.id}`)} className="cursor-pointer transition hover:bg-canvas">
                      <td className="w-full max-w-0 px-4 py-3 md:w-auto md:max-w-xs">
                        <Link href={`/customers/${c.id}`} onClick={(e) => e.stopPropagation()} className="block truncate font-medium">{c.name}</Link>
                        <span className="tnum text-sm text-muted">{c.code}<span className="md:hidden"> · {c.mobile}</span></span>
                      </td>
                      <td className="tnum hidden px-4 md:table-cell">{c.mobile}</td>
                      <td className="hidden px-4 text-muted md:table-cell">{c.last_transaction_at ? formatDate(c.last_transaction_at) : 'None yet'}</td>
                      <td className="hidden px-4 md:table-cell"><Badge tone={c.is_active ? 'credit' : 'neutral'}>{c.is_active ? 'Active' : 'Inactive'}</Badge></td>
                      <td className="whitespace-nowrap px-4 text-right"><span className={`tnum font-semibold ${balanceTone(c.balance)}`}>{formatMoney(Math.abs(c.balance))}</span><span className="block text-sm text-muted">{balanceLabel(c.balance)}</span></td>
                    </tr>
                  </Fragment>
                );
              })}
            </tbody>
          </table>
        )}
        {list.data && <Pager page={q.page ?? 0} total={list.data.total} onPage={(page) => setQ((p) => ({ ...p, page }))} />}
      </div>
      {adding && <CustomerForm onClose={() => setAdding(false)} />}
    </>
  );
}
