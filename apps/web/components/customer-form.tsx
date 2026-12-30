'use client';
import { useRouter } from 'next/navigation';
import { useRef, useState } from 'react';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { customerSchema, newCustomerSchema, newRequestId, toDateInput, toDateTimeInput, type Customer, type CustomerInput, type NewCustomerInput, type PickedFile } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useForm } from '@/lib/use-form';
import { FileField } from './files';
import { useToast } from './toast';
import { Button, Modal, TextArea, TextField } from './ui';

export function CustomerForm({ customer, onClose }: { customer?: Customer; onClose: () => void }) {
  return customer ? <EditCustomer customer={customer} onClose={onClose} /> : <AddCustomer onClose={onClose} />;
}

function Contact({ customer, errors }: { customer?: Customer; errors: Record<string, string> }) {
  return (
    <>
      <TextField label="Customer name" name="name" defaultValue={customer?.name} error={errors.name} maxLength={100} autoFocus autoComplete="off" />
      <TextField label="Mobile number" name="mobile" type="tel" inputMode="tel" defaultValue={customer?.mobile} error={errors.mobile} autoComplete="off" />
    </>
  );
}

const editSchema = customerSchema.omit({ is_active: true });
function EditCustomer({ customer, onClose }: { customer: Customer; onClose: () => void }) {
  const toast = useToast();
  const save = useMutation({
    mutationFn: (input: Omit<CustomerInput, 'is_active'>) => getApi().updateCustomer(customer.id, input),
    onSuccess: () => { toast('Customer updated'); onClose(); },
  });
  const { errors, onSubmit } = useForm(editSchema, (v) => save.mutate(v));
  return (
    <Modal title="Edit customer" onClose={onClose}>
      <form noValidate onSubmit={onSubmit} className="space-y-4">
        <Contact customer={customer} errors={errors} />
        <TextField label="Date added" name="added_on" type="date" max={toDateInput()} defaultValue={customer.added_on} error={errors.added_on} hint="The customer is listed under this month" />
        <TextArea label="Description (optional)" name="description" defaultValue={customer.description} error={errors.description} maxLength={500} />
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={onClose}>Cancel</Button>
          <Button type="submit" busy={save.isPending}>Save changes</Button>
        </div>
      </form>
    </Modal>
  );
}

/** A new customer with an optional first entry and files. */
function AddCustomer({ onClose }: { onClose: () => void }) {
  const router = useRouter();
  const toast = useToast();
  const client = useQueryClient();
  const [files, setFiles] = useState<PickedFile[]>([]);
  const [requestId] = useState(newRequestId);
  const [now] = useState(() => toDateTimeInput());
  // What an earlier attempt already saved, so saving again only finishes the rest.
  const saved = useRef<{ customer?: string; entry?: string }>({});
  const save = useMutation({
    mutationFn: async ({ amount, type, occurred_at, ...rest }: NewCustomerInput) => {
      const details = { ...rest, added_on: occurred_at.slice(0, 10) };
      const api = getApi();
      const s = saved.current;
      if (s.customer) await api.updateCustomer(s.customer, details);
      else s.customer = (await api.createCustomer({ ...details, is_active: true })).id;
      if (amount !== null) {
        const entry = { amount, type, occurred_at, notes: details.description };
        if (s.entry) await api.updateEntry(s.entry, entry);
        else s.entry = await api.createEntry(s.customer, entry, requestId);
      }
      for (const f of files) {
        await api.uploadAttachment(s.customer, f, s.entry);
        setFiles((all) => all.filter((o) => o.id !== f.id));
      }
      return s.customer;
    },
    onSuccess: (id) => { toast('Customer added'); onClose(); router.push(`/customers/${id}?tab=ledger`); },
    onError: () => client.invalidateQueries(),
  });
  const { errors, onSubmit } = useForm(newCustomerSchema, (v) => save.mutate(v));
  return (
    <Modal title="Add customer" onClose={onClose}>
      <form noValidate onSubmit={onSubmit} className="space-y-4">
        <Contact errors={errors} />
        <TextField label="Amount (₹, optional)" name="amount" inputMode="decimal" autoComplete="off" error={errors.amount} />
        <fieldset className="grid grid-cols-2 gap-1 rounded-[10px] border border-line p-1">
          <legend className="sr-only">Type</legend>
          {([['debit', 'You gave', 'has-[:checked]:bg-debit'], ['credit', 'You got', 'has-[:checked]:bg-credit']] as const).map(([value, label, tone]) => (
            <label key={value} className={`grid min-h-10 cursor-pointer place-items-center rounded-lg text-sm font-semibold text-muted transition has-[:checked]:text-white has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-brand ${tone}`}>
              <input type="radio" name="type" value={value} defaultChecked={value === 'debit'} className="sr-only" />{label}
            </label>
          ))}
        </fieldset>
        <TextField label="Date and time" name="occurred_at" type="datetime-local" defaultValue={now} error={errors.occurred_at} hint="The customer is listed under this month" />
        <FileField files={files} onChange={setFiles} disabled={save.isPending} />
        <TextArea label="Description (optional)" name="description" error={errors.description} maxLength={500} />
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={onClose}>Cancel</Button>
          <Button type="submit" busy={save.isPending}>Add customer</Button>
        </div>
      </form>
    </Modal>
  );
}
