'use client';
import { useState } from 'react';
import { useMutation, useQuery } from '@tanstack/react-query';
import { LogOut } from 'lucide-react';
import { passwordSchema, profileSchema, type Profile } from '@dhiya/core';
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
function PasswordForm() {
  const toast = useToast();
  const [round, setRound] = useState(0); // a new key empties the fields after saving
  const save = useMutation({
    mutationFn: (v: { current: string; password: string }) => getApi().changePassword(v.current, v.password),
    onSuccess: () => { toast('Password changed'); setRound((n) => n + 1); },
  });
  const { errors, onSubmit } = useForm(passwordSchema, (v) => save.mutate(v));
  return (
    <form key={round} noValidate onSubmit={onSubmit} className="card mt-4 space-y-4 p-5">
      <h2 className="font-semibold">Change password</h2>
      <TextField label="Current password" name="current" type="password" autoComplete="current-password" error={errors.current} />
      <TextField label="New password" name="password" type="password" autoComplete="new-password" error={errors.password} hint="At least 8 characters" />
      <TextField label="Confirm new password" name="confirm" type="password" autoComplete="new-password" error={errors.confirm} />
      <Button type="submit" busy={save.isPending}>Change password</Button>
    </form>
  );
}
export function SettingsForm() {
  const profile = useQuery({ queryKey: ['profile'], queryFn: () => getApi().profile() });
  return (
    <div className="max-w-xl">
      <h1 className="mb-5 text-2xl font-semibold">Settings</h1>
      {profile.isError ? <div className="card"><LoadError error={profile.error} retry={profile.refetch} /></div> : profile.data ? <Form profile={profile.data} /> : <Skeleton className="h-64" />}
      <PasswordForm />
      <Button variant="secondary" icon={LogOut} onClick={signOut} className="mt-4">Sign out</Button>
    </div>
  );
}
