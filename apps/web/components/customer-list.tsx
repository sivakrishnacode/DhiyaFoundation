'use client';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useEffect, useState } from 'react';
import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { Plus, Search, UserPlus, Users } from 'lucide-react';
import { balanceLabel, formatDate, formatMoney, type CustomerQuery } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { CustomerForm } from './customer-form';
import { Badge, Button, Empty, LoadError, Pager, RowsSkeleton, balanceTone } from './ui';

export function CustomerList({ initialBalance }: { initialBalance: 'all' | 'due' }) {
  const router = useRouter();
  const [adding, setAdding] = useState(false);
  const [text, setText] = useState('');
  const [q, setQ] = useState<CustomerQuery>({ search: '', status: 'all', balance: initialBalance, sort: 'recent', page: 0 });
  useEffect(() => {
    const t = setTimeout(() => setQ((p) => (p.search === text ? p : { ...p, search: text, page: 0 })), 250);
    return () => clearTimeout(t);
  }, [text]);
  const list = useQuery({ queryKey: ['customers', q], queryFn: () => getApi().customers(q), placeholderData: keepPreviousData });
  const filter = <K extends keyof CustomerQuery>(key: K) => (e: React.ChangeEvent<HTMLSelectElement>) =>
    setQ((p) => ({ ...p, [key]: e.target.value as CustomerQuery[K], page: 0 }));
  const filtered = Boolean(q.search) || q.status !== 'all' || q.balance !== 'all';

  return (
    <>
      <header className="mb-5 flex items-center justify-between gap-3">
        <h1 className="text-2xl font-semibold">Customers</h1>
        <Button icon={Plus} onClick={() => setAdding(true)}>Add customer</Button>
      </header>
      <div className="mb-4 grid grid-cols-3 gap-2 md:grid-cols-[1fr_auto_auto_auto]">
        <div className="relative col-span-3 md:col-span-1">
          <Search size={18} aria-hidden className="absolute left-3 top-3.5 text-muted" />
          <input type="search" aria-label="Search by name or mobile number" placeholder="Search name or mobile" value={text} onChange={(e) => setText(e.target.value)} className="input !pl-10" />
        </div>
        <select aria-label="Status" value={q.status} onChange={filter('status')} className="input"><option value="all">Status</option><option value="active">Active</option><option value="inactive">Inactive</option></select>
        <select aria-label="Balance" value={q.balance} onChange={filter('balance')} className="input"><option value="all">Balance</option><option value="due">Owes you</option><option value="advance">Advance</option><option value="settled">Settled</option></select>
        <select aria-label="Sort" value={q.sort} onChange={filter('sort')} className="input"><option value="recent">Newest</option><option value="name">Name</option><option value="balance">Highest due</option></select>
      </div>
      <div className="card overflow-hidden" aria-busy={list.isFetching}>
        {list.isError ? <LoadError error={list.error} retry={list.refetch} /> : !list.data ? <RowsSkeleton rows={7} /> : list.data.rows.length === 0 ? (
          filtered
            ? <Empty icon={Users} title="No customers match" body="Try another name or number, or clear the filters."><Button variant="secondary" onClick={() => { setText(''); setQ({ search: '', status: 'all', balance: 'all', sort: q.sort, page: 0 }); }}>Clear filters</Button></Empty>
            : <Empty icon={UserPlus} title="Add your first customer" body="Then record what you gave and what you got."><Button icon={Plus} onClick={() => setAdding(true)}>Add customer</Button></Empty>
        ) : (
          <table className="w-full text-left">
            <thead className="hidden border-b border-line text-sm text-muted md:table-header-group">
              <tr><th className="px-4 py-3 font-medium">Customer</th><th className="px-4 font-medium">Mobile</th><th className="px-4 font-medium">Last entry</th><th className="px-4 font-medium">Status</th><th className="px-4 text-right font-medium">Balance</th></tr>
            </thead>
            <tbody className="divide-y divide-line">
              {list.data.rows.map((c) => (
                <tr key={c.id} onClick={() => router.push(`/customers/${c.id}`)} className="cursor-pointer transition hover:bg-canvas">
                  <td className="w-full max-w-0 px-4 py-3 md:w-auto md:max-w-xs">
                    <Link href={`/customers/${c.id}`} onClick={(e) => e.stopPropagation()} className="block truncate font-medium">{c.name}</Link>
                    <span className="tnum text-sm text-muted">{c.code}<span className="md:hidden"> · {c.mobile}</span></span>
                  </td>
                  <td className="tnum hidden px-4 md:table-cell">{c.mobile}</td>
                  <td className="hidden px-4 text-muted md:table-cell">{c.last_transaction_at ? formatDate(c.last_transaction_at) : 'None yet'}</td>
                  <td className="hidden px-4 md:table-cell"><Badge tone={c.is_active ? 'credit' : 'neutral'}>{c.is_active ? 'Active' : 'Inactive'}</Badge></td>
                  <td className="whitespace-nowrap px-4 text-right"><span className={`tnum font-semibold ${balanceTone(c.balance)}`}>{formatMoney(Math.abs(c.balance))}</span><span className="block text-sm text-muted">{balanceLabel(c.balance)}</span></td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
        {list.data && <Pager page={q.page ?? 0} total={list.data.total} onPage={(page) => setQ((p) => ({ ...p, page }))} />}
      </div>
      {adding && <CustomerForm onClose={() => setAdding(false)} />}
    </>
  );
}
