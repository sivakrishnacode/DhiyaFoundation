'use client';
import { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { HandCoins, Pencil, Plus, Trash2 } from 'lucide-react';
import { followUpSchema, formatDate, formatMoney, sumAmounts, type FollowUpInput, type FollowUpLoan } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useForm } from '@/lib/use-form';
import { ShareTable } from './share-table';
import { useToast } from './toast';
import { Button, ConfirmDelete, Empty, IconButton, LoadError, Modal, RowsSkeleton, TextField } from './ui';

function FollowUpForm({ loan, onClose }: { loan?: FollowUpLoan; onClose: () => void }) {
  const toast = useToast();
  const save = useMutation({
    mutationFn: (v: FollowUpInput) => (loan ? getApi().updateFollowUp(loan.id, v) : getApi().createFollowUp(v)),
    onSuccess: () => { toast(loan ? 'Changes saved' : 'Follow-up loan added'); onClose(); },
  });
  const { errors, onSubmit } = useForm(followUpSchema, (v) => save.mutate(v));
  return (
    <Modal title={loan ? 'Edit follow-up loan' : 'Add follow-up loan'} onClose={onClose}>
      <form noValidate onSubmit={onSubmit} className="space-y-4">
        <TextField label="Customer name" name="customer_name" autoFocus autoComplete="off" maxLength={100} defaultValue={loan?.customer_name} error={errors.customer_name} />
        <TextField label="Project name (optional)" name="project_name" autoComplete="off" maxLength={150} defaultValue={loan?.project_name} error={errors.project_name} />
        <TextField label="Loan amount (₹)" name="loan_amount" inputMode="decimal" autoComplete="off" defaultValue={loan?.loan_amount} error={errors.loan_amount} />
        <TextField label="Bank (optional)" name="bank" autoComplete="off" maxLength={100} defaultValue={loan?.bank} error={errors.bank} />
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={onClose}>Cancel</Button>
          <Button type="submit" busy={save.isPending}>{loan ? 'Save changes' : 'Add loan'}</Button>
        </div>
      </form>
    </Modal>
  );
}

/** Loans still being worked on. They are not linked to customers or the ledger. */
export function FollowUps() {
  const toast = useToast();
  const [form, setForm] = useState<{ loan?: FollowUpLoan } | null>(null);
  const [deleting, setDeleting] = useState<FollowUpLoan | null>(null);
  const list = useQuery({ queryKey: ['follow-ups'], queryFn: () => getApi().followUps() });
  const remove = useMutation({
    mutationFn: (id: string) => getApi().deleteFollowUp(id),
    onSuccess: () => { toast('Follow-up loan deleted'); setDeleting(null); },
  });
  const add = <Button icon={Plus} onClick={() => setForm({})}>Add loan</Button>;
  return (
    <>
      <header className="mb-5 flex items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-semibold">Follow-up loans</h1>
          {list.data && list.data.length > 0 && <p className="tnum text-sm text-muted">{list.data.length} {list.data.length === 1 ? 'loan' : 'loans'}, {formatMoney(sumAmounts(list.data.map((l) => l.loan_amount)))} in total</p>}
        </div>
        <div className="flex gap-2">
          {list.data && list.data.length > 0 && <ShareTable title="Follow-up loans" file="follow-up-loans"
            columns={[{ label: 'No.' }, { label: 'Customer name' }, { label: 'Project name' }, { label: 'Bank' }, { label: 'Date' }, { label: 'Loan amount', right: true }]}
            rows={list.data.map((l, i) => [String(i + 1), l.customer_name, l.project_name, l.bank, formatDate(l.created_at), formatMoney(l.loan_amount)])}
            total={['', 'Total', '', '', '', formatMoney(sumAmounts(list.data.map((l) => l.loan_amount)))]} />}
          {add}
        </div>
      </header>
      <div className="card overflow-hidden" aria-busy={list.isFetching}>
        {list.isError ? <LoadError error={list.error} retry={list.refetch} /> : !list.data ? <RowsSkeleton /> : list.data.length === 0 ? (
          <Empty icon={HandCoins} title="No follow-up loans" body="Add the loans you are still working on.">{add}</Empty>
        ) : (
          <ul className="divide-y divide-line">{list.data.map((l) => (
            <li key={l.id} className="flex items-center gap-1 py-2 pl-4 pr-1">
              <div className="min-w-0 flex-1">
                <p className="truncate font-medium">{l.customer_name}</p>
                <p className="break-words text-sm text-muted">{[l.project_name, l.bank, formatDate(l.created_at)].filter(Boolean).join(' · ')}</p>
              </div>
              <span className="tnum whitespace-nowrap font-semibold">{formatMoney(l.loan_amount)}</span>
              <IconButton label={`Edit ${l.customer_name}`} icon={Pencil} onClick={() => setForm({ loan: l })} />
              <IconButton label={`Delete ${l.customer_name}`} icon={Trash2} onClick={() => setDeleting(l)} />
            </li>
          ))}</ul>
        )}
      </div>
      {form && <FollowUpForm loan={form.loan} onClose={() => setForm(null)} />}
      {deleting && <ConfirmDelete title="Delete this follow-up loan?" body={`${deleting.customer_name}, ${formatMoney(deleting.loan_amount)} will be deleted. You cannot undo this.`} busy={remove.isPending} onConfirm={() => remove.mutate(deleting.id)} onClose={() => setDeleting(null)} />}
    </>
  );
}
