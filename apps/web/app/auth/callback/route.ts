import { NextResponse } from 'next/server';
import { cookieClient } from '@/lib/server';

/** Finishes email confirmation and password reset links. */
export async function GET(request: Request) {
  const { searchParams, origin } = new URL(request.url);
  const code = searchParams.get('code');
  const next = searchParams.get('next') === '/reset' ? '/reset' : '/';
  if (code) {
    const { error } = await (await cookieClient()).auth.exchangeCodeForSession(code);
    if (!error) return NextResponse.redirect(origin + next);
  }
  return NextResponse.redirect(`${origin}/login?error=link`);
}
