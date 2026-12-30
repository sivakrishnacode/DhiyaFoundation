'use client';
import { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { BadgeCheck, Pencil, Plus, Trash2 } from 'lucide-react';
import { formatDate, formatMoney, sanctionSchema, sumAmounts, toDateInput, type Sanction, type SanctionInput } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useForm } from '@/lib/use-form';
import { ShareTable } from './share-table';
import { useToast } from './toast';
import { Button, ConfirmDelete, Empty, IconButton, LoadError, Modal, RowsSkeleton, TextField } from './ui';

function SanctionForm({ sanction: s, onClose }: { sanction?: Sanction; onClose: () => void }) {
  const toast = useToast();
  const save = useMutation({
    mutationFn: (v: SanctionInput) => (s ? getApi().updateSanction(s.id, v) : getApi().createSanction(v)),
    onSuccess: () => { toast(s ? 'Changes saved' : 'Sanction added'); onClose(); },
  });
  const { errors, onSubmit } = useForm(sanctionSchema, (v) => save.mutate(v));
  const text = (label: string, name: 'reference' | 'applicant' | 'co_applicant' | 'registration_name' | 'flat') => (
    <TextField label={label} name={name} autoComplete="off" maxLength={100} defaultValue={s?.[name]} error={errors[name]} />
  );
  return (
    <Modal title={s ? 'Edit sanction' : 'Add sanction'} onClose={onClose}>
      <form noValidate onSubmit={onSubmit} className="space-y-4">
        <TextField label="Date" name="sanctioned_on" type="date" defaultValue={s?.sanctioned_on ?? toDateInput()} error={errors.sanctioned_on} />
        {text('Reference / HLC (optional)', 'reference')}
        {text('Applicant', 'applicant')}
        {text('Co-applicant (optional)', 'co_applicant')}
        {text('Flat registration name (optional)', 'registration_name')}
        {text('Flat (optional)', 'flat')}
        <TextField label="Sanction amount (₹)" name="sanction_amount" inputMode="decimal" autoComplete="off" defaultValue={s?.sanction_amount} error={errors.sanction_amount} />
        <TextField label="Disbursement (₹, optional)" name="disbursement_amount" inputMode="decimal" autoComplete="off" defaultValue={s?.disbursement_amount ?? ''} error={errors.disbursement_amount} />
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={onClose}>Cancel</Button>
          <Button type="submit" busy={save.isPending}>{s ? 'Save changes' : 'Add sanction'}</Button>
        </div>
      </form>
    </Modal>
  );
}

/** Sanctioned loans. They are not linked to customers or the ledger. */
export function Sanctions() {
  const toast = useToast();
  const [form, setForm] = useState<{ sanction?: Sanction } | null>(null);
  const [deleting, setDeleting] = useState<Sanction | null>(null);
  const list = useQuery({ queryKey: ['sanctions'], queryFn: () => getApi().sanctions() });
  const remove = useMutation({
    mutationFn: (id: string) => getApi().deleteSanction(id),
    onSuccess: () => { toast('Sanction deleted'); setDeleting(null); },
  });
  const rows = list.data ?? [];
  const sanctioned = formatMoney(sumAmounts(rows.map((s) => s.sanction_amount)));
  const disbursed = formatMoney(sumAmounts(rows.map((s) => s.disbursement_amount ?? 0)));
  const add = <Button icon={Plus} onClick={() => setForm({})}>Add sanction</Button>;
  return (
    <>
      <header className="mb-5 flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-semibold">Sanctions</h1>
          {rows.length > 0 && <p className="tnum text-sm text-muted">{sanctioned} sanctioned, {disbursed} disbursed</p>}
        </div>
        <div className="flex gap-2">
          {rows.length > 0 && <ShareTable title="Sanctions" file="sanctions"
            columns={[{ label: 'No.' }, { label: 'Date' }, { label: 'Reference / HLC' }, { label: 'Applicant' }, { label: 'Co-applicant' }, { label: 'Flat registration' }, { label: 'Flat' }, { label: 'Sanction amount', right: true }, { label: 'Disbursement', right: true }]}
            rows={rows.map((s, i) => [String(i + 1), formatDate(s.sanctioned_on), s.reference, s.applicant, s.co_applicant, s.registration_name, s.flat, formatMoney(s.sanction_amount), s.disbursement_amount === null ? '' : formatMoney(s.disbursement_amount)])}
            total={['', 'Total', '', '', '', '', '', sanctioned, disbursed]} />}
          {add}
        </div>
      </header>
      <div className="card overflow-hidden" aria-busy={list.isFetching}>
        {list.isError ? <LoadError error={list.error} retry={list.refetch} /> : !list.data ? <RowsSkeleton /> : rows.length === 0 ? (
          <Empty icon={BadgeCheck} title="No sanctions yet" body="Add a loan once the bank sanctions it.">{add}</Empty>
        ) : (
          <ul className="divide-y divide-line">{rows.map((s) => (
            <li key={s.id} className="flex items-start gap-1 py-3 pl-4 pr-1">
              <div className="min-w-0 flex-1 text-sm">
                <p className="break-words text-muted">{[formatDate(s.sanctioned_on), s.reference, s.flat].filter(Boolean).join(' · ')}</p>
                <p className="mt-0.5 break-words text-base font-medium">{s.applicant}</p>
                {s.co_applicant && <p className="break-words text-muted">Co-applicant: {s.co_applicant}</p>}
                {s.registration_name && <p className="break-words text-muted">Flat registration: {s.registration_name}</p>}
                <p className="tnum mt-1.5 flex flex-wrap gap-x-6 gap-y-1">
                  <span><span className="text-muted">Sanction </span><span className="font-semibold">{formatMoney(s.sanction_amount)}</span></span>
                  <span><span className="text-muted">Disbursement </span><span className="font-semibold">{s.disbursement_amount === null ? '-' : formatMoney(s.disbursement_amount)}</span></span>
                </p>
              </div>
              <IconButton label={`Edit ${s.applicant}`} icon={Pencil} onClick={() => setForm({ sanction: s })} />
              <IconButton label={`Delete ${s.applicant}`} icon={Trash2} onClick={() => setDeleting(s)} />
            </li>
          ))}</ul>
        )}
      </div>
      {form && <SanctionForm sanction={form.sanction} onClose={() => setForm(null)} />}
      {deleting && <ConfirmDelete title="Delete this sanction?" body={`${deleting.applicant}, ${formatMoney(deleting.sanction_amount)} will be deleted. You cannot undo this.`} busy={remove.isPending} onConfirm={() => remove.mutate(deleting.id)} onClose={() => setDeleting(null)} />}
    </>
  );
}
