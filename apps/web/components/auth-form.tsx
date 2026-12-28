'use client';
import Link from 'next/link';
import { useState } from 'react';
import { friendlyError } from '@dhiya/core';
import { getDb } from '@/lib/client';
import { Button, TextField } from './ui';

type Mode = 'login' | 'signup' | 'forgot' | 'reset';
const COPY: Record<Mode, { title: string; action: string }> = {
  login: { title: 'Sign in', action: 'Sign in' },
  signup: { title: 'Create your account', action: 'Create account' },
  forgot: { title: 'Reset your password', action: 'Email me a link' },
  reset: { title: 'Choose a new password', action: 'Save password' },
};
/** Only same-site paths, so a crafted link cannot send people elsewhere after sign-in. */
const safeNext = (next?: string) => (next && /^\/(?![/\\])/.test(next) ? next : '/');

export function AuthForm({ mode, next, notice }: { mode: Mode; next?: string; notice?: string }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [sent, setSent] = useState('');

  async function submit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const f = Object.fromEntries(new FormData(e.currentTarget)) as Record<string, string>;
    const email = f.email?.trim() ?? '';
    const password = f.password ?? '';
    const auth = getDb().auth;
    setBusy(true); setError('');
    try {
      if (mode === 'forgot') {
        const { error } = await auth.resetPasswordForEmail(email, { redirectTo: `${location.origin}/auth/callback?next=/reset` });
        if (error) throw error;
        setSent('If that email has an account, a reset link is on its way.');
      } else if (mode === 'signup') {
        const { data, error } = await auth.signUp({
          email, password,
          options: { data: { business_name: f.business?.trim() }, emailRedirectTo: `${location.origin}/auth/callback` },
        });
        if (error) throw error;
        if (!data.session) setSent('Check your email and open the link to finish creating your account.');
        else return location.assign('/');
      } else {
        const { error } = mode === 'login'
          ? await auth.signInWithPassword({ email, password })
          : await auth.updateUser({ password });
        if (error) throw error;
        return location.assign(safeNext(next)); // full load, so cached data from another account is dropped
      }
    } catch (err) { setError(friendlyError(err)); }
    setBusy(false);
  }

  if (sent) return <><h1 className="text-2xl font-semibold">Check your email</h1><p className="mt-2 text-muted">{sent}</p><p className="mt-6"><Link className="font-semibold text-brand" href="/login">Back to sign in</Link></p></>;
  const { title, action } = COPY[mode];
  return (
    <form onSubmit={submit} className="space-y-4">
      <h1 className="text-2xl font-semibold">{title}</h1>
      {mode === 'signup' && <TextField label="Business name" name="business" required maxLength={80} autoComplete="organization" />}
      {mode !== 'reset' && <TextField label="Email" name="email" type="email" required autoComplete="email" />}
      {mode !== 'forgot' && (
        <TextField label={mode === 'reset' ? 'New password' : 'Password'} name="password" type="password" required
          minLength={mode === 'login' ? undefined : 8} hint={mode === 'login' ? undefined : 'At least 8 characters'}
          autoComplete={mode === 'login' ? 'current-password' : 'new-password'} />
      )}
      {(error || notice) && <p role="alert" className="text-sm text-debit">{error || notice}</p>}
      <Button type="submit" busy={busy} className="w-full">{action}</Button>
      {mode === 'login' && (
        <p className="flex justify-between text-sm">
          <Link className="font-semibold text-brand" href="/signup">Create an account</Link>
          <Link className="text-muted hover:text-ink" href="/forgot">Forgot password?</Link>
        </p>
      )}
      {(mode === 'signup' || mode === 'forgot') && <p className="text-sm text-muted">Already have an account? <Link className="font-semibold text-brand" href="/login">Sign in</Link></p>}
    </form>
  );
}
