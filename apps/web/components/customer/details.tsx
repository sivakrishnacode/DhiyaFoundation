'use client';
import { useRouter } from 'next/navigation';
import { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { History, Pencil, Trash2 } from 'lucide-react';
import { formatDate, registrationSchema, type Customer, type RegistrationInput } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useForm } from '@/lib/use-form';
import { CustomerForm } from '../customer-form';
import { Attachments } from '../files';
import { useToast } from '../toast';
import { Button, ConfirmDelete, Empty, LoadError, RowsSkeleton, TextField } from '../ui';
import { AuditList } from './audit';

/** Two names and one photo. The names are saved with their own button; the photo is saved at once. */
function Registration({ customer: c }: { customer: Customer }) {
  const toast = useToast();
  const save = useMutation({ mutationFn: (v: RegistrationInput) => getApi().updateRegistration(c.id, v), onSuccess: () => toast('Registration names saved') });
  const { errors, onSubmit } = useForm(registrationSchema, (v) => save.mutate(v));
  return (
    <section className="border-t border-line py-4">
      <h3 className="mb-2 text-sm font-semibold">Registration</h3>
      <form noValidate onSubmit={onSubmit} className="mb-3 grid gap-3 sm:grid-cols-2">
        <TextField label="Name 1" name="registration_name_1" maxLength={100} defaultValue={c.registration_name_1} error={errors.registration_name_1} />
        <TextField label="Name 2" name="registration_name_2" maxLength={100} defaultValue={c.registration_name_2} error={errors.registration_name_2} />
        <Button type="submit" variant="secondary" busy={save.isPending} className="sm:col-span-2 sm:justify-self-start">Save names</Button>
      </form>
      <Attachments customerId={c.id} kind="registration" />
    </section>
  );
}

export function Details({ customer: c }: { customer: Customer }) {
  const router = useRouter();
  const toast = useToast();
  const [editing, setEditing] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const history = useQuery({ queryKey: ['audit', c.id], queryFn: () => getApi().audit({ customerId: c.id }) });
  const status = useMutation({
    mutationFn: () => getApi().updateCustomer(c.id, { is_active: !c.is_active }),
    onSuccess: () => toast(c.is_active ? 'Marked inactive' : 'Marked active'),
  });
  const remove = useMutation({
    mutationFn: () => getApi().deleteCustomer(c.id),
    onSuccess: () => { toast('Customer deleted'); router.replace('/customers'); },
  });
  const list = (rows: string[][]) => rows.map(([k, v]) => <div key={k} className="grid gap-1 py-3 sm:grid-cols-[160px_1fr]"><dt className="text-sm text-muted">{k}</dt><dd className="break-words font-medium">{v}</dd></div>);
  const contact = [
    ['Customer name', c.name], ['Mobile number', c.mobile],
    ['Description', c.description || 'Not added'],
  ];
  return (
    <div className="grid items-start gap-4 lg:grid-cols-[3fr_2fr]">
      <section className="card p-5">
        <div className="flex items-center justify-between"><h2 className="font-semibold">Personal details</h2><Button variant="secondary" icon={Pencil} onClick={() => setEditing(true)}>Edit</Button></div>
        <dl className="mt-3 divide-y divide-line">{list(contact)}</dl>
        <Registration customer={c} />
        <section className="border-t border-line py-4"><h3 className="mb-2 text-sm font-semibold">Register value</h3><Attachments customerId={c.id} kind="register_value" /></section>
        <dl className="divide-y divide-line border-t border-line">{list([['Customer ID', c.code], ['Date added', formatDate(c.added_on)]])}</dl>
        <div className="border-t border-line">
          <div className="flex items-center justify-between gap-4 py-3">
            <span id="active-label"><span className="block font-medium">Active customer</span><span className="text-sm text-muted">Inactive customers keep their history.</span></span>
            <button type="button" role="switch" aria-checked={c.is_active} aria-labelledby="active-label" disabled={status.isPending} onClick={() => status.mutate()}
              className={`relative h-7 w-12 shrink-0 rounded-full transition ${c.is_active ? 'bg-credit' : 'bg-muted/50'}`}><span className={`absolute left-1 top-1 size-5 rounded-full bg-white transition ${c.is_active ? 'translate-x-5' : ''}`} /></button>
          </div>
        </div>
        <Button variant="ghost" icon={Trash2} onClick={() => setDeleting(true)} className="-ml-4 mt-2 !text-debit">Delete customer</Button>
      </section>
      <div className="space-y-4">
      <section className="card p-5"><h2 className="mb-3 font-semibold">Photos and PDFs</h2><Attachments customerId={c.id} /></section>
      <section className="card overflow-hidden">
        <h2 className="px-5 pt-5 font-semibold">History</h2>
        {history.isError ? <LoadError error={history.error} retry={history.refetch} /> : !history.data ? <RowsSkeleton rows={4} /> : history.data.length === 0
          ? <Empty icon={History} title="No history yet" body="Changes to this customer appear here." />
          : <div className="max-h-[480px] overflow-y-auto px-5 pb-3"><AuditList items={history.data} /></div>}
      </section>
      </div>
      {editing && <CustomerForm customer={c} onClose={() => setEditing(false)} />}
      {deleting && <ConfirmDelete title={`Delete ${c.name}?`} body="Their ledger, payments and reminders will be removed from your totals. You cannot undo this." busy={remove.isPending} onConfirm={() => remove.mutate()} onClose={() => setDeleting(false)} />}
    </div>
  );
}
