'use client';
import { useRouter } from 'next/navigation';
import { useMutation } from '@tanstack/react-query';
import { customerSchema, type Customer, type CustomerInput } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useForm } from '@/lib/use-form';
import { useToast } from './toast';
import { Button, Modal, TextArea, TextField } from './ui';

const formSchema = customerSchema.omit({ is_active: true });

export function CustomerForm({ customer, onClose }: { customer?: Customer; onClose: () => void }) {
  const router = useRouter();
  const toast = useToast();
  const save = useMutation({
    mutationFn: async (input: Omit<CustomerInput, 'is_active'>) => {
      if (customer) { await getApi().updateCustomer(customer.id, input); return null; }
      return getApi().createCustomer({ ...input, is_active: true });
    },
    onSuccess: (created) => {
      toast(customer ? 'Customer updated' : 'Customer added');
      onClose();
      if (created) router.push(`/customers/${created.id}?tab=ledger`);
    },
  });
  const { errors, onSubmit } = useForm(formSchema, (v) => save.mutate(v));
  return (
    <Modal title={customer ? 'Edit customer' : 'Add customer'} onClose={onClose}>
      <form noValidate onSubmit={onSubmit} className="space-y-4">
        <TextField label="Customer name" name="name" defaultValue={customer?.name} error={errors.name} maxLength={100} autoFocus autoComplete="off" />
        <TextField label="Mobile number" name="mobile" type="tel" inputMode="tel" defaultValue={customer?.mobile} error={errors.mobile} autoComplete="off" />
        <TextArea label="Address" name="address" defaultValue={customer?.address} error={errors.address} maxLength={300} />
        <TextField label="Email (optional)" name="email" type="email" defaultValue={customer?.email ?? ''} error={errors.email} autoComplete="off" />
        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" onClick={onClose}>Cancel</Button>
          <Button type="submit" busy={save.isPending}>{customer ? 'Save changes' : 'Add customer'}</Button>
        </div>
      </form>
    </Modal>
  );
}
