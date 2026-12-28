import { redirect } from 'next/navigation';
import { AuthForm } from '@/components/auth-form';
import { cookieClient } from '@/lib/server';
export const metadata = { title: 'New password' };
export default async function Page() {
  const { data } = await (await cookieClient()).auth.getUser();
  if (!data.user) redirect('/login?error=link');
  return <main className="mx-auto max-w-sm px-5 py-16"><AuthForm mode="reset" /></main>;
}
