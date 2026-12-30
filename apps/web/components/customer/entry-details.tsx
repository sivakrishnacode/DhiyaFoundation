'use client';
import { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { Pencil, Trash2 } from 'lucide-react';
import { formatDateTime, formatMoney, modeLabel, type LedgerEntry } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useToast } from '../toast';
import { Attachments } from '../files';
import { Button, ConfirmDelete, Modal } from '../ui';
import { AuditList } from './audit';
import { EntryForm } from './entry-form';

/** Full details of one entry, with edit, delete and its change history. */
export function EntryDetails({ entry: e, onClose }: { entry: LedgerEntry; onClose: () => void }) {
  const toast = useToast();
  const [view, setView] = useState<'details' | 'edit' | 'delete'>('details');
  const audit = useQuery({ queryKey: ['audit', 'entry', e.id], queryFn: () => getApi().audit({ entityId: e.id }) });
  const remove = useMutation({ mutationFn: () => getApi().deleteEntry(e.id), onSuccess: () => { toast('Entry deleted'); onClose(); } });
  if (view === 'edit') return <EntryForm customerId={e.customer_id} type={e.type} entry={e} onClose={onClose} />;
  if (view === 'delete') return <ConfirmDelete title="Delete this entry?" body={`${formatMoney(e.amount)} on ${formatDateTime(e.occurred_at)} will be removed and the balance recalculated.`} busy={remove.isPending} onConfirm={() => remove.mutate()} onClose={() => setView('details')} />;
  const rows = [
    ['Date and time', formatDateTime(e.occurred_at)],
    // Only credits recorded before these fields were removed show them.
    ...(e.type === 'credit' && e.payment_mode ? [['Payment mode', modeLabel(e.payment_mode)]] : []), ...(e.type === 'credit' && e.reference ? [['Reference / UTR', e.reference]] : []),
    ['Description', e.notes || '-'], ['Balance after', formatMoney(e.running_balance)],
  ];
  return (
    <Modal title={e.source === 'payment' ? 'Payment received' : e.type === 'credit' ? 'Credit entry' : 'Debit entry'} onClose={onClose}>
      <p className={`tnum text-3xl font-semibold ${e.type === 'credit' ? 'text-credit' : 'text-debit'}`}>{formatMoney(e.amount)}</p>
      <dl className="mt-3 divide-y divide-line">{rows.map(([k, v]) => <div key={k} className="flex justify-between gap-6 py-2.5"><dt className="shrink-0 text-sm text-muted">{k}</dt><dd className="tnum min-w-0 break-words text-right font-medium">{v}</dd></div>)}</dl>
      <section className="border-t border-line py-4"><h3 className="mb-2 text-sm font-semibold">Photos and PDFs</h3><Attachments customerId={e.customer_id} entryId={e.id} /></section>
      {audit.data && audit.data.length > 0 && <details className="mt-2 border-t border-line pt-3"><summary className="cursor-pointer text-sm font-semibold text-brand">Change history</summary><AuditList items={audit.data} /></details>}
      <div className="mt-6 flex justify-end gap-2">
        <Button variant="ghost" icon={Trash2} className="!text-debit" onClick={() => setView('delete')}>Delete</Button>
        <Button icon={Pencil} onClick={() => setView('edit')}>Edit</Button>
      </div>
    </Modal>
  );
}
