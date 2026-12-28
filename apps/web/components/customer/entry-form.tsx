'use client';
import { useState } from 'react';
import { useMutation } from '@tanstack/react-query';
import { PAYMENT_MODES, entrySchema, formatMoney, newRequestId, paymentSchema, toDateTimeInput, type EntryInput, type LedgerEntry } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useForm } from '@/lib/use-form';
import { useToast } from '../toast';
import { Button, Modal, SelectField, TextArea, TextField } from '../ui';

export type EntryKind = 'debit' | 'credit' | 'payment';
const TITLES = { debit: 'You gave', credit: 'You got', payment: 'Record payment' };

export function EntryForm({ customerId, kind, entry, pending, onClose }: {
  customerId: string; kind: EntryKind; entry?: LedgerEntry; pending?: number; onClose: () => void;
}) {
  const toast = useToast();
  // One id per open form: a double click or retry cannot create a second entry.
  const [requestId] = useState(newRequestId);
  const [now] = useState(() => toDateTimeInput());
  const payment = kind === 'payment';
  const save = useMutation({
    mutationFn: (input: EntryInput) => entry
      ? getApi().updateEntry(entry.id, input)
      : getApi().createEntry(customerId, payment ? 'payment' : 'entry', input, requestId),
    onSuccess: () => { toast(entry ? 'Changes saved' : payment ? 'Payment recorded' : 'Entry saved'); onClose(); },
  });
  const { errors, onSubmit } = useForm(payment ? paymentSchema : entrySchema, (v) => save.mutate(v));
  return (
    <Modal title={entry ? `Edit ${payment ? 'payment' : 'entry'}` : TITLES[kind]} onClose={onClose}>
      <form noValidate onSubmit={onSubmit} className="space-y-4">
        {entry && !payment
          ? <SelectField label="Type" name="type" defaultValue={entry.type}><option value="debit">Debit (you gave)</option><option value="credit">Credit (you got)</option></SelectField>
          : <input type="hidden" name="type" value={kind === 'debit' ? 'debit' : 'credit'} />}
        <TextField label="Amount (₹)" name="amount" inputMode="decimal" autoFocus autoComplete="off" defaultValue={entry?.amount} error={errors.amount}
          hint={payment && !entry && pending && pending > 0 ? `${formatMoney(pending)} is pending` : undefined} />
        <div className="grid gap-4 sm:grid-cols-2">
          <TextField label="Date and time" name="occurred_at" type="datetime-local" defaultValue={entry ? toDateTimeInput(entry.occurred_at) : now} error={errors.occurred_at} />
          <SelectField label={payment ? 'Payment mode' : 'Payment mode (optional)'} name="payment_mode" defaultValue={entry?.payment_mode ?? (payment ? 'cash' : '')} error={errors.payment_mode}>
            {!payment && <option value="">Not set</option>}
            {PAYMENT_MODES.map((m) => <option key={m.value} value={m.value}>{m.label}</option>)}
          </SelectField>
        </div>
        {payment || entry?.reference
          ? <TextField label="Reference / UTR number (optional)" name="reference" maxLength={64} autoComplete="off" defaultValue={entry?.reference ?? ''} error={errors.reference} />
          : <input type="hidden" name="reference" value="" />}
        <TextArea label={payment ? 'Payment notes (optional)' : 'Description (optional)'} name="notes" maxLength={500} defaultValue={entry?.notes} error={errors.notes} />
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={onClose}>Cancel</Button>
          <Button type="submit" busy={save.isPending} variant={entry ? 'primary' : kind === 'debit' ? 'debit' : 'credit'}>{entry ? 'Save changes' : payment ? 'Record payment' : 'Save entry'}</Button>
        </div>
      </form>
    </Modal>
  );
}
