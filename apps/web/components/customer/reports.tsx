'use client';
import { useState } from 'react';
import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { Download, Share2 } from 'lucide-react';
import { REPORTS, balanceLabel, endOfDay, formatDate, formatDateTime, formatMoney, modeLabel, monthlyTotals, startOfDay, toDateInput, whatsappUrl, type Customer, type ReportKind, type Statement } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useToast } from '../toast';
import { Button, LoadError, RowsSkeleton, Stat, TextField, balanceTone } from '../ui';
import { entryTitle } from './ledger';

const monthStart = () => `${toDateInput().slice(0, 7)}-01`;
/** Indian financial year, starting 1 April. */
const yearStart = () => { const [y, m] = toDateInput().split('-').map(Number) as [number, number]; return `${m >= 4 ? y : y - 1}-04-01`; };

function Preview({ kind, data }: { kind: ReportKind; data: Statement }) {
  if (kind === 'outstanding') return (
    <div className="px-4 py-10 text-center"><p className="text-muted">{balanceLabel(data.closing_balance)}</p><p className={`tnum mt-1 text-4xl font-semibold ${balanceTone(data.closing_balance)}`}>{formatMoney(Math.abs(data.closing_balance))}</p></div>
  );
  const rows = kind === 'summary'
    ? monthlyTotals(data.entries).map((m) => ({ id: m.month, cells: [m.month, formatMoney(m.debit), formatMoney(m.credit), formatMoney(m.debit - m.credit)] }))
    : data.entries.filter((e) => kind !== 'payments' || e.source === 'payment').map((e) => ({
        id: e.id,
        cells: kind === 'ledger' ? [`${formatDate(e.occurred_at)}\n${entryTitle(e)}`, e.type === 'debit' ? formatMoney(e.amount) : '', e.type === 'credit' ? formatMoney(e.amount) : '', formatMoney(e.running_balance)]
          : kind === 'payments' ? [formatDateTime(e.occurred_at), modeLabel(e.payment_mode), e.reference ?? '-', formatMoney(e.amount)]
          : [`${formatDateTime(e.occurred_at)}\n${entryTitle(e)}`, e.type === 'credit' ? 'Credit' : 'Debit', modeLabel(e.payment_mode), formatMoney(e.amount)],
      }));
  const heads = { ledger: ['Entry', 'Debit', 'Credit', 'Balance'], transactions: ['Entry', 'Type', 'Mode', 'Amount'], summary: ['Month', 'Debit', 'Credit', 'Net'], payments: ['Date', 'Mode', 'Reference', 'Amount'] }[kind];
  if (rows.length === 0) return <p className="px-4 py-10 text-center text-muted">Nothing recorded in this period.</p>;
  return (
    <div className="max-h-[480px] overflow-auto"><table className="w-full text-left text-sm">
      <thead className="sticky top-0 bg-surface text-muted shadow-[0_1px_0_var(--color-line)]"><tr>{heads.map((h, i) => <th key={h} className={`px-4 py-3 font-medium ${i ? 'text-right' : ''}`}>{h}</th>)}</tr></thead>
      <tbody className="divide-y divide-line">{rows.map((r) => <tr key={r.id}>{r.cells.map((v, i) => <td key={i} className={`tnum px-4 py-2.5 ${i ? 'whitespace-nowrap text-right' : 'min-w-36 whitespace-pre-line'}`}>{v}</td>)}</tr>)}</tbody>
    </table></div>
  );
}

export function Reports({ customer: c }: { customer: Customer }) {
  const toast = useToast();
  const [kind, setKind] = useState<ReportKind>('ledger');
  const [range, setRange] = useState({ from: '', to: '' });
  const [busy, setBusy] = useState<'download' | 'share' | null>(null);
  const bad = Boolean(range.from && range.to && range.from > range.to);
  const statement = useQuery({
    queryKey: ['statement', c.id, range], enabled: !bad, placeholderData: keepPreviousData,
    queryFn: () => getApi().statement(c.id, range.from ? startOfDay(range.from) : null, range.to ? endOfDay(range.to) : null),
  });
  const url = `/api/customers/${c.id}/statement?${new URLSearchParams({ kind, ...(range.from && { from: range.from }), ...(range.to && { to: range.to }) })}`;
  const problem = async (r: Response) => new Error((await r.json().catch(() => null))?.error ?? 'The report could not be created. Try again.');

  const file = async () => {
    const r = await fetch(url);
    if (!r.ok) throw await problem(r);
    return new File([await r.blob()], `${c.code}-${kind}.pdf`, { type: 'application/pdf' });
  };
  const save = (f: File) => {
    const a = Object.assign(document.createElement('a'), { href: URL.createObjectURL(f), download: f.name });
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 10_000);
  };
  const run = (name: 'download' | 'share', work: () => Promise<void>) => async () => {
    setBusy(name);
    try { await work(); } catch (e) { if ((e as Error).name !== 'AbortError') toast((e as Error).message, 'error'); }
    setBusy(null);
  };
  const download = run('download', async () => save(await file()));
  // Prefer a link through R2, then the system share sheet, then a plain download.
  const share = run('share', async () => {
    const r = await fetch(url, { method: 'POST' });
    if (r.ok) {
      const { url: link, expiresInDays } = await r.json();
      const text = `Hello ${c.name}, here is your account statement: ${link}\nThis link works for ${expiresInDays} days.`;
      if (!window.open(whatsappUrl(c.mobile, text), '_blank', 'noopener')) toast('WhatsApp opened in a new tab');
      return;
    }
    if (r.status !== 501) throw await problem(r);
    const f = await file();
    if (navigator.canShare?.({ files: [f] })) await navigator.share({ files: [f], title: `Statement for ${c.name}` });
    else { save(f); toast('PDF downloaded. Attach it to your message.'); }
  });
  const today = toDateInput();
  const presets: [string, { from: string; to: string }][] = [['All time', { from: '', to: '' }], ['This month', { from: monthStart(), to: today }], ['Financial year', { from: yearStart(), to: today }]];
  const d = statement.data;
  return (
    <div className="grid items-start gap-4 lg:grid-cols-[280px_1fr]">
      <fieldset className="card p-2"><legend className="sr-only">Report</legend>
        {REPORTS.map((r) => (
          <label key={r.kind} className={`block cursor-pointer rounded-[10px] px-3 py-2.5 transition has-focus-visible:outline-2 has-focus-visible:outline-brand ${kind === r.kind ? 'bg-brand-soft' : 'hover:bg-canvas'}`}>
            <input type="radio" name="report" value={r.kind} checked={kind === r.kind} onChange={() => setKind(r.kind)} className="sr-only" />
            <span className={`block font-semibold ${kind === r.kind ? 'text-brand' : ''}`}>{r.title}</span><span className="text-sm text-muted">{r.hint}</span>
          </label>
        ))}
      </fieldset>
      <div className="min-w-0">
        <div className="flex flex-wrap gap-2">{presets.map(([label, r]) => <button key={label} type="button" aria-pressed={r.from === range.from && r.to === range.to} onClick={() => setRange(r)} className={`min-h-11 rounded-full px-4 text-sm font-semibold ${r.from === range.from && r.to === range.to ? 'bg-brand text-white' : 'bg-surface text-muted hover:text-ink'}`}>{label}</button>)}</div>
        <div className="mt-3 grid grid-cols-2 gap-3 sm:flex sm:items-start">
          <TextField label="From" type="date" value={range.from} onChange={(e) => setRange({ ...range, from: e.target.value })} />
          <TextField label="To" type="date" value={range.to} error={bad ? 'Must be after From' : undefined} onChange={(e) => setRange({ ...range, to: e.target.value })} />
          <Button icon={Download} busy={busy === 'download'} disabled={bad || busy !== null} onClick={download} className="sm:mt-[26px]">Export PDF</Button>
          <Button variant="secondary" icon={Share2} busy={busy === 'share'} disabled={bad || busy !== null} onClick={share} className="sm:mt-[26px]">Share</Button>
        </div>
        <div className="mt-4">
          {statement.isError ? <div className="card"><LoadError error={statement.error} retry={statement.refetch} /></div> : !d ? <div className="card"><RowsSkeleton /></div> : <>
            <div className="mb-4 grid grid-cols-2 gap-3 xl:grid-cols-4">
              {kind === 'payments' ? <><Stat label="Total received" value={d.total_received} tone="text-credit" /><Stat label="Pending amount" value={Math.max(0, d.closing_balance)} /></>
                : <><Stat label="Opening balance" value={d.opening_balance} /><Stat label="Total debit" value={d.total_debit} tone="text-debit" /><Stat label="Total credit" value={d.total_credit} tone="text-credit" /><Stat label="Closing balance" value={d.closing_balance} /></>}
            </div>
            <div className="card overflow-hidden"><Preview kind={kind} data={d} /></div>
          </>}
        </div>
      </div>
    </div>
  );
}
