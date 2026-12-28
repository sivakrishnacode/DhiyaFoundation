'use client';
import { useMutation, useQuery } from '@tanstack/react-query';
import { LogOut } from 'lucide-react';
import { profileSchema, type Profile } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { useForm } from '@/lib/use-form';
import { signOut } from './shell';
import { useToast } from './toast';
import { Button, LoadError, Skeleton, TextField } from './ui';

function Form({ profile }: { profile: Profile }) {
  const toast = useToast();
  const save = useMutation({ mutationFn: (v: Omit<Profile, 'id'>) => getApi().updateProfile(profile.id, v), onSuccess: () => toast('Business details saved') });
  const { errors, onSubmit } = useForm(profileSchema, (v) => save.mutate(v));
  return (
    <form noValidate onSubmit={onSubmit} className="card space-y-4 p-5">
      <h2 className="font-semibold">Business details</h2>
      <TextField label="Business name" name="business_name" maxLength={80} defaultValue={profile.business_name} error={errors.business_name} hint="Shown on statements and reminders" />
      <TextField label="Business phone (optional)" name="phone" type="tel" defaultValue={profile.phone ?? ''} error={errors.phone} />
      <Button type="submit" busy={save.isPending}>Save</Button>
    </form>
  );
}
export function SettingsForm() {
  const profile = useQuery({ queryKey: ['profile'], queryFn: () => getApi().profile() });
  return (
    <div className="max-w-xl">
      <h1 className="mb-5 text-2xl font-semibold">Settings</h1>
      {profile.isError ? <div className="card"><LoadError error={profile.error} retry={profile.refetch} /></div> : profile.data ? <Form profile={profile.data} /> : <Skeleton className="h-64" />}
      <Button variant="secondary" icon={LogOut} onClick={signOut} className="mt-4">Sign out</Button>
    </div>
  );
}
