import { execFileSync } from 'node:child_process';
import { networkInterfaces } from 'node:os';
import { fileURLToPath } from 'node:url';

// The Supabase CLI finds the project from its working directory.
const root = fileURLToPath(new URL('..', import.meta.url));

/** Settings for the local Supabase stack, reached through `host`. */
export function localEnv(host = '127.0.0.1') {
  const out = execFileSync('supabase', ['status', '-o', 'env'], { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
  const key = out.match(/^PUBLISHABLE_KEY="?([^"\n]+)/m)?.[1];
  if (!key) throw new Error('Local Supabase is not running. Start it with: npm run db:start');
  const url = `http://${host}:54321`;
  return {
    NEXT_PUBLIC_SUPABASE_URL: url, NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY: key,
    SUPABASE_URL: url, SUPABASE_PUBLISHABLE_KEY: key, SUPABASE_SECRET_KEY: '',
    // Signing keys are fetched on this machine, so plain loopback http is fine.
    SUPABASE_JWKS_URL: 'http://127.0.0.1:54321/auth/v1/.well-known/jwks.json',
  };
}

/** e.g. 192-168-1-5.sslip.io, a free name that resolves to this machine. */
export function lanHost() {
  const virtual = /^(docker|br-|veth|virbr|tailscale|tun)/;
  for (const [name, list] of Object.entries(networkInterfaces())) {
    if (virtual.test(name)) continue;
    const ip = list?.find((a) => a.family === 'IPv4' && !a.internal)?.address;
    if (ip) return `${ip.replaceAll('.', '-')}.sslip.io`;
  }
  throw new Error('No network connection found.');
}
