'use client';
import Link from 'next/link';
import { useEffect, useRef, useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { ArrowLeft, UserX } from 'lucide-react';
import { balanceLabel, formatMoney } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { Badge, Empty, LoadError, Skeleton, balanceTone, buttonClass } from '../ui';
import { Details } from './details';
import { Ledger } from './ledger';
import { Payments } from './payments';
import { Reminders } from './reminders';
import { Reports } from './reports';
import { TABS, type Tab } from './tabs';
import { Transactions } from './transactions';

const PANELS = { details: Details, ledger: Ledger, transactions: Transactions, payments: Payments, reminders: Reminders, reports: Reports };

export function CustomerProfile({ id, initialTab }: { id: string; initialTab: Tab }) {
  const [tab, setTab] = useState(initialTab);
  // Opened sections stay mounted, so filters, pages and scroll survive switching.
  const [opened, setOpened] = useState<Tab[]>([initialTab]);
  const bar = useRef<HTMLDivElement>(null);
  const customer = useQuery({ queryKey: ['customer', id], queryFn: () => getApi().customer(id) });

  const select = (next: Tab) => {
    setTab(next);
    setOpened((o) => (o.includes(next) ? o : [...o, next]));
    window.history.replaceState(null, '', `?tab=${next}`);
  };
  useEffect(() => {
    const el = bar.current?.querySelector<HTMLElement>('[aria-selected="true"]');
    if (el && bar.current) bar.current.scrollTo({ left: el.offsetLeft - 24, behavior: 'smooth' });
  }, [tab, customer.data]);
  const onKey = (e: React.KeyboardEvent) => {
    const step = { ArrowRight: 1, ArrowLeft: -1 }[e.key];
    if (!step) return;
    const keys = TABS.map(([k]) => k);
    const next = keys[(keys.indexOf(tab) + step + keys.length) % keys.length]!;
    select(next);
    document.getElementById(`tab-${next}`)?.focus();
  };

  const back = <Link href="/customers" className="mb-3 inline-flex min-h-11 items-center gap-1.5 text-sm font-medium text-muted hover:text-ink"><ArrowLeft size={17} aria-hidden />Customers</Link>;
  if (customer.isError) return <>{back}<div className="card"><LoadError error={customer.error} retry={customer.refetch} /></div></>;
  if (customer.isPending) return <>{back}<Skeleton className="h-20" /><Skeleton className="mt-4 h-72" /></>;
  const c = customer.data;
  if (!c) return <>{back}<div className="card"><Empty icon={UserX} title="Customer not found" body="This customer may have been deleted."><Link href="/customers" className={buttonClass('secondary')}>Back to customers</Link></Empty></div></>;

  return (
    <>
      {back}
      <header className="flex flex-wrap items-end justify-between gap-x-6 gap-y-3">
        <div className="min-w-0">
          <h1 className="flex items-center gap-3 text-2xl font-semibold"><span className="break-words">{c.name}</span>{!c.is_active && <Badge tone="neutral">Inactive</Badge>}</h1>
          <p className="tnum mt-1 text-muted">{c.code} · {c.mobile}</p>
        </div>
        <p className="sm:text-right"><span className="block text-sm text-muted">{balanceLabel(c.balance)}</span><span data-testid="balance" className={`tnum text-3xl font-semibold tracking-tight ${balanceTone(c.balance)}`}>{formatMoney(Math.abs(c.balance))}</span></p>
      </header>
      <div ref={bar} role="tablist" aria-label="Customer sections" onKeyDown={onKey} className="relative -mx-4 mb-5 mt-5 flex overflow-x-auto border-b border-line px-4 [scrollbar-width:none] md:mx-0 md:px-0">
        {TABS.map(([key, label]) => (
          <button key={key} type="button" role="tab" id={`tab-${key}`} aria-controls={`panel-${key}`} aria-selected={tab === key} tabIndex={tab === key ? 0 : -1} onClick={() => select(key)}
            className={`min-h-12 whitespace-nowrap border-b-2 px-4 text-sm font-semibold transition ${tab === key ? 'border-brand text-brand' : 'border-transparent text-muted hover:text-ink'}`}>{label}</button>
        ))}
      </div>
      {opened.map((key) => {
        const Panel = PANELS[key];
        return <div key={key} role="tabpanel" id={`panel-${key}`} aria-labelledby={`tab-${key}`} hidden={tab !== key} className="fade"><Panel customer={c} /></div>;
      })}
    </>
  );
}
