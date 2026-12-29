'use client';
import { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { Pencil, Trash2 } from 'lucide-react';
import { formatDateTime, formatMoney, modeLabel, registrationSchema, type LedgerEntry, type RegistrationInput } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useForm } from '@/lib/use-form';
import { useToast } from '../toast';
import { Attachments } from '../files';
import { Button, ConfirmDelete, Modal, TextField } from '../ui';
import { AuditList } from './audit';
import { EntryForm } from './entry-form';

/** Two names and one photo. The names are saved with their own button; the photo is saved at once. */
function Registration({ entry: e }: { entry: LedgerEntry }) {
  const toast = useToast();
  const save = useMutation({ mutationFn: (v: RegistrationInput) => getApi().updateRegistration(e.id, v), onSuccess: () => toast('Registration names saved') });
  const { errors, onSubmit } = useForm(registrationSchema, (v) => save.mutate(v));
  return (
    <section className="border-t border-line py-4">
      <h3 className="mb-2 text-sm font-semibold">Registration</h3>
      <form noValidate onSubmit={onSubmit} className="mb-3 grid gap-3 sm:grid-cols-2">
        <TextField label="Name 1" name="registration_name_1" maxLength={100} defaultValue={e.registration_name_1} error={errors.registration_name_1} />
        <TextField label="Name 2" name="registration_name_2" maxLength={100} defaultValue={e.registration_name_2} error={errors.registration_name_2} />
        <Button type="submit" variant="secondary" busy={save.isPending} className="sm:col-span-2 sm:justify-self-start">Save names</Button>
      </form>
      <Attachments customerId={e.customer_id} entryId={e.id} kind="registration" />
    </section>
  );
}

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
    // Only credits recorded before these fields were removed show them. Loans have registration details instead.
    ...(e.type === 'credit' && e.payment_mode ? [['Payment mode', modeLabel(e.payment_mode)]] : []), ...(e.type === 'credit' && e.reference ? [['Reference / UTR', e.reference]] : []),
    ['Description', e.notes || '-'], ['Balance after', formatMoney(e.running_balance)],
  ];
  return (
    <Modal title={e.source === 'payment' ? 'Payment received' : e.type === 'credit' ? 'Credit entry' : 'Debit entry'} onClose={onClose}>
      <p className={`tnum text-3xl font-semibold ${e.type === 'credit' ? 'text-credit' : 'text-debit'}`}>{formatMoney(e.amount)}</p>
      <dl className="mt-3 divide-y divide-line">{rows.map(([k, v]) => <div key={k} className="flex justify-between gap-6 py-2.5"><dt className="shrink-0 text-sm text-muted">{k}</dt><dd className="tnum min-w-0 break-words text-right font-medium">{v}</dd></div>)}</dl>
      {e.type === 'debit' && <>
        <Registration entry={e} />
        <section className="border-t border-line py-4"><h3 className="mb-2 text-sm font-semibold">Register value</h3><Attachments customerId={e.customer_id} entryId={e.id} kind="register_value" /></section>
      </>}
      <section className="border-t border-line py-4"><h3 className="mb-2 text-sm font-semibold">Photos and PDFs</h3><Attachments customerId={e.customer_id} entryId={e.id} /></section>
      {audit.data && audit.data.length > 0 && <details className="mt-2 border-t border-line pt-3"><summary className="cursor-pointer text-sm font-semibold text-brand">Change history</summary><AuditList items={audit.data} /></details>}
      <div className="mt-6 flex justify-end gap-2">
        <Button variant="ghost" icon={Trash2} className="!text-debit" onClick={() => setView('delete')}>Delete</Button>
        <Button icon={Pencil} onClick={() => setView('edit')}>Edit</Button>
      </div>
    </Modal>
  );
}
