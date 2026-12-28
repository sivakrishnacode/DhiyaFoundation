'use client';
import { createBrowserClient } from '@supabase/ssr';
import type { SupabaseClient } from '@supabase/supabase-js';
import { createApi, type Api } from '@dhiya/core';
import { supabaseEnv } from './env';

let db: SupabaseClient | undefined;
let api: Api | undefined;
export function getDb(): SupabaseClient {
  const { url, key } = supabaseEnv();
  return (db ??= createBrowserClient(url, key));
}
export const getApi = (): Api => (api ??= createApi(getDb()));
