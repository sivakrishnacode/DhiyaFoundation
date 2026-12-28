import { NextResponse, type NextRequest } from 'next/server';
import { createServerClient } from '@supabase/ssr';
import { supabaseEnv } from '@/lib/env';

const GUEST_ONLY = ['/login', '/signup', '/forgot'];

export async function proxy(request: NextRequest) {
  const { url, key } = supabaseEnv();
  let response = NextResponse.next({ request });
  const db = createServerClient(url, key, {
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (all) => {
        all.forEach((c) => request.cookies.set(c.name, c.value));
        response = NextResponse.next({ request });
        all.forEach((c) => response.cookies.set(c.name, c.value, c.options));
      },
    },
  });
  const { data } = await db.auth.getClaims();
  const signedIn = Boolean(data?.claims);
  const path = request.nextUrl.pathname;
  const guest = GUEST_ONLY.includes(path);

  if (signedIn === guest) {
    const target = request.nextUrl.clone();
    target.search = '';
    target.pathname = signedIn ? '/' : '/login';
    if (!signedIn && path !== '/') target.searchParams.set('next', path + request.nextUrl.search);
    const redirect = NextResponse.redirect(target);
    response.cookies.getAll().forEach((c) => redirect.cookies.set(c));
    return redirect;
  }
  return response;
}

export const config = {
  // API routes answer 401 themselves; /auth and /reset handle their own session.
  matcher: ['/((?!api/|auth/|reset|_next/|favicon|icon|.*\\.(?:svg|png|ico|ttf)$).*)'],
};
