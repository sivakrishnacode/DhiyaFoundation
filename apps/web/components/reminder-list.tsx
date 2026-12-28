'use client';
import Link from 'next/link';
import { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { Check, MessageCircle, Pencil, Trash2, Undo2 } from 'lucide-react';
import { formatDateTime, formatMoney, reminderMessage, reminderSchema, toDateTimeInput, whatsappUrl, type Reminder, type ReminderInput } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useForm } from '@/lib/use-form';
import { useToast } from './toast';
import { Badge, Button, ConfirmDelete, IconButton, Modal, TextArea, TextField } from './ui';

export function ReminderForm({ customerId, reminder, pending, onClose }: { customerId: string; reminder?: Reminder; pending?: number; onClose: () => void }) {
  const toast = useToast();
  const [tomorrow] = useState(() => `${toDateTimeInput(new Date(Date.now() + 86_400_000)).slice(0, 10)}T10:00`);
  const save = useMutation({
    mutationFn: (v: ReminderInput) => reminder ? getApi().updateReminder(reminder.id, v) : getApi().createReminder(customerId, v),
    onSuccess: () => { toast(reminder ? 'Reminder updated' : 'Reminder set'); onClose(); },
  });
  const { errors, onSubmit } = useForm(reminderSchema, (v) => save.mutate(v));
  return (
    <Modal title={reminder ? 'Edit reminder' : 'New reminder'} onClose={onClose}>
      <form noValidate onSubmit={onSubmit} className="space-y-4">
        <TextArea label="Description" name="description" autoFocus maxLength={300} defaultValue={reminder?.description} error={errors.description} />
        <div className="grid gap-4 sm:grid-cols-2">
          <TextField label="Due" name="due_at" type="datetime-local" defaultValue={reminder ? toDateTimeInput(reminder.due_at) : tomorrow} error={errors.due_at} />
          <TextField label="Amount (₹, optional)" name="amount" inputMode="decimal" defaultValue={reminder ? reminder.amount ?? '' : pending || ''} error={errors.amount} />
        </div>
        <div className="flex justify-end gap-2 pt-2"><Button variant="secondary" onClick={onClose}>Cancel</Button><Button type="submit" busy={save.isPending}>{reminder ? 'Save changes' : 'Set reminder'}</Button></div>
      </form>
    </Modal>
  );
}

const TONE = { pending: ['warn', 'Pending'], overdue: ['debit', 'Overdue'], completed: ['credit', 'Completed'] } as const;

export function ReminderList({ items, showCustomer = false }: { items: Reminder[]; showCustomer?: boolean }) {
  const toast = useToast();
  const [editing, setEditing] = useState<Reminder | null>(null);
  const [deleting, setDeleting] = useState<Reminder | null>(null);
  const profile = useQuery({ queryKey: ['profile'], queryFn: () => getApi().profile() });
  const complete = useMutation({ mutationFn: (r: Reminder) => getApi().completeReminder(r.id, !r.completed_at), onSuccess: (_, r) => toast(r.completed_at ? 'Reminder reopened' : 'Reminder completed') });
  const remove = useMutation({ mutationFn: (id: string) => getApi().deleteReminder(id), onSuccess: () => { toast('Reminder deleted'); setDeleting(null); } });
  return (
    <>
      <ul className="divide-y divide-line">{items.map((r) => (
        <li key={r.id} className="flex flex-wrap items-center justify-between gap-x-4 gap-y-1 px-4 py-3">
          <div className="min-w-0 flex-1 basis-64">
            {showCustomer && <Link href={`/customers/${r.customer_id}?tab=reminders`} className="font-semibold hover:text-brand">{r.customer_name}</Link>}
            <p className={`break-words ${showCustomer ? '' : 'font-medium'} ${r.completed_at ? 'text-muted line-through' : ''}`}>{r.description}</p>
            <p className="tnum mt-1 flex flex-wrap items-center gap-2 text-sm text-muted"><Badge tone={TONE[r.status][0]}>{TONE[r.status][1]}</Badge>{formatDateTime(r.due_at)}{r.amount && ` · ${formatMoney(r.amount)}`}</p>
          </div>
          <div className="-mr-2 flex">
            <IconButton label={r.completed_at ? 'Reopen reminder' : 'Mark completed'} icon={r.completed_at ? Undo2 : Check} disabled={complete.isPending} onClick={() => complete.mutate(r)} />
            {!r.completed_at && <a aria-label="Send on WhatsApp" title="Send on WhatsApp" target="_blank" rel="noreferrer" className="grid size-11 place-items-center rounded-[10px] text-credit hover:bg-credit-soft"
              href={whatsappUrl(r.customer_mobile, reminderMessage({ customerName: r.customer_name, businessName: profile.data?.business_name ?? '', description: r.description, amount: r.amount, dueAt: r.due_at }))}><MessageCircle size={18} aria-hidden /></a>}
            <IconButton label="Edit reminder" icon={Pencil} onClick={() => setEditing(r)} />
            <IconButton label="Delete reminder" icon={Trash2} onClick={() => setDeleting(r)} />
          </div>
        </li>
      ))}</ul>
      {editing && <ReminderForm customerId={editing.customer_id} reminder={editing} onClose={() => setEditing(null)} />}
      {deleting && <ConfirmDelete title="Delete this reminder?" body={deleting.description} busy={remove.isPending} onConfirm={() => remove.mutate(deleting.id)} onClose={() => setDeleting(null)} />}
    </>
  );
}
