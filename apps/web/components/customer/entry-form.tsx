'use client';
import { useRef, useState } from 'react';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { entrySchema, newRequestId, toDateTimeInput, type EntryInput, type LedgerEntry, type PickedFile, type TxnType } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useForm } from '@/lib/use-form';
import { FileField } from '../files';
import { useToast } from '../toast';
import { Button, Modal, SelectField, TextArea, TextField } from '../ui';

export function EntryForm({ customerId, type, entry, onClose }: {
  customerId: string; type: TxnType; entry?: LedgerEntry; onClose: () => void;
}) {
  const toast = useToast();
  const client = useQueryClient();
  // One id per open form: a double click or retry cannot create a second entry.
  const [requestId] = useState(newRequestId);
  const [now] = useState(() => toDateTimeInput());
  const [files, setFiles] = useState<PickedFile[]>([]);
  // Set once the entry is saved, so a retry after a failed upload edits it instead.
  const savedId = useRef(entry?.id);
  const save = useMutation({
    mutationFn: async (input: EntryInput) => {
      const api = getApi();
      if (savedId.current) await api.updateEntry(savedId.current, input);
      else savedId.current = await api.createEntry(customerId, input, requestId);
      for (const f of files) {
        await api.uploadAttachment(customerId, f, savedId.current);
        setFiles((all) => all.filter((o) => o.id !== f.id));
      }
    },
    onSuccess: () => { toast(entry ? 'Changes saved' : 'Entry saved'); onClose(); },
    onError: () => client.invalidateQueries(),
  });
  const { errors, onSubmit } = useForm(entrySchema, (v) => save.mutate(v));
  return (
    <Modal title={entry ? 'Edit entry' : type === 'debit' ? 'You gave' : 'You got'} onClose={onClose}>
      <form noValidate onSubmit={onSubmit} className="space-y-4">
        {/* Payments recorded earlier always stay a credit. */}
        {entry && entry.source !== 'payment'
          ? <SelectField label="Type" name="type" defaultValue={entry.type}><option value="debit">Debit (you gave)</option><option value="credit">Credit (you got)</option></SelectField>
          : <input type="hidden" name="type" value={type} />}
        <TextField label="Amount (₹)" name="amount" inputMode="decimal" autoFocus autoComplete="off" defaultValue={entry?.amount} error={errors.amount} />
        <TextField label="Date and time" name="occurred_at" type="datetime-local" defaultValue={entry ? toDateTimeInput(entry.occurred_at) : now} error={errors.occurred_at} />
        <FileField files={files} onChange={setFiles} disabled={save.isPending} />
        <TextArea label="Description (optional)" name="notes" maxLength={500} defaultValue={entry?.notes} error={errors.notes} />
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={onClose}>Cancel</Button>
          <Button type="submit" busy={save.isPending} variant={entry ? 'primary' : type}>{entry ? 'Save changes' : 'Save entry'}</Button>
        </div>
      </form>
    </Modal>
  );
}
