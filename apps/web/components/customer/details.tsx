'use client';
import { useRouter } from 'next/navigation';
import { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { History, Pencil, Trash2 } from 'lucide-react';
import { formatDateTime, type Customer } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { CustomerForm } from '../customer-form';
import { Attachments } from '../files';
import { useToast } from '../toast';
import { Button, ConfirmDelete, Empty, LoadError, RowsSkeleton } from '../ui';
import { AuditList } from './audit';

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
  const rows = [
    ['Customer name', c.name], ['Mobile number', c.mobile],
    ['Description', c.description || 'Not added'], ['Customer ID', c.code], ['Created', formatDateTime(c.created_at)],
  ];
  return (
    <div className="grid items-start gap-4 lg:grid-cols-[3fr_2fr]">
      <section className="card p-5">
        <div className="flex items-center justify-between"><h2 className="font-semibold">Personal details</h2><Button variant="secondary" icon={Pencil} onClick={() => setEditing(true)}>Edit</Button></div>
        <dl className="mt-3 divide-y divide-line">
          {rows.map(([k, v]) => <div key={k} className="grid gap-1 py-3 sm:grid-cols-[160px_1fr]"><dt className="text-sm text-muted">{k}</dt><dd className="break-words font-medium">{v}</dd></div>)}
          <div className="flex items-center justify-between gap-4 py-3">
            <span id="active-label"><span className="block font-medium">Active customer</span><span className="text-sm text-muted">Inactive customers keep their history.</span></span>
            <button type="button" role="switch" aria-checked={c.is_active} aria-labelledby="active-label" disabled={status.isPending} onClick={() => status.mutate()}
              className={`relative h-7 w-12 shrink-0 rounded-full transition ${c.is_active ? 'bg-credit' : 'bg-muted/50'}`}><span className={`absolute left-1 top-1 size-5 rounded-full bg-white transition ${c.is_active ? 'translate-x-5' : ''}`} /></button>
          </div>
        </dl>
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
