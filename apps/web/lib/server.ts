import 'server-only';
import { cookies } from 'next/headers';
import { createServerClient } from '@supabase/ssr';
import { createContextClient, extractCredentials, verifyCredentials } from '@supabase/server/core';
import { supabaseEnv } from './env';

export async function cookieClient() {
  const { url, key } = supabaseEnv();
  const store = await cookies();
  return createServerClient(url, key, {
    cookies: {
      getAll: () => store.getAll(),
      setAll: (all) => {
        try { all.forEach((c) => store.set(c.name, c.value, c.options)); } catch { /* read-only in server components */ }
      },
    },
  });
}

/**
 * The mobile app sends a bearer token; the browser sends the session cookie.
 * Either way the token is verified and the client stays bound to that user's rows.
 */
export async function requestClient(request: Request) {
  const { url, key } = supabaseEnv();
  let { token } = extractCredentials(request);
  if (!token) {
    const { data } = await (await cookieClient()).auth.getSession();
    token = data.session?.access_token ?? null;
  }
  const env = { url, publishableKeys: { default: key } };
  const { data: auth, error } = await verifyCredentials({ token, apikey: null }, { auth: 'user', env });
  if (error || !auth.userClaims) return null;
  return { db: createContextClient({ auth: { token: auth.token }, env }), userId: auth.userClaims.id };
}
