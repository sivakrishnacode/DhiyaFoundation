// Runs a command against the local Supabase stack instead of the project in .env.local.
// Usage: node scripts/local.mjs [--lan] <command> [args]
import { spawn } from 'node:child_process';
import { lanHost, localEnv } from './local-env.mjs';

const args = process.argv.slice(2);
const lan = args[0] === '--lan' && args.shift();
const host = lan ? lanHost() : '127.0.0.1';
const env = localEnv(host);
if (lan) {
  console.log(`\nWeb:     http://${host}:3000\nMobile:  cd apps/mobile && flutter run \\
  --dart-define=SUPABASE_URL=${env.SUPABASE_URL} \\
  --dart-define=SUPABASE_PUBLISHABLE_KEY=${env.SUPABASE_PUBLISHABLE_KEY} \\
  --dart-define=WEB_URL=http://${host}:3000\n`);
}
const child = spawn(args[0], args.slice(1), { stdio: 'inherit', env: { ...process.env, ...env } });
child.on('exit', (code) => process.exit(code ?? 1));
for (const s of ['SIGINT', 'SIGTERM']) process.on(s, () => child.kill(s));
