import { AuthForm } from '@/components/auth-form';
export const metadata = { title: 'Sign in' };
export default async function Page({ searchParams }: { searchParams: Promise<{ next?: string; error?: string }> }) {
  const { next, error } = await searchParams;
  return <AuthForm mode="login" next={next} notice={error ? 'That link could not be used here. If you just confirmed your email, sign in. Otherwise request a new link.' : undefined} />;
}
