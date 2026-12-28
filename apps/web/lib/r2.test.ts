import { createServer, type IncomingMessage } from 'node:http';
import type { AddressInfo } from 'node:net';
import { afterEach, expect, it, vi } from 'vitest';

vi.mock('server-only', () => ({}));
afterEach(() => vi.unstubAllEnvs());

it('is off until every R2 setting is present', async () => {
  const { r2Enabled } = await import('./r2');
  vi.stubEnv('R2_BUCKET', 'statements');
  expect(r2Enabled()).toBe(false);
});

it('uploads the PDF and returns a signed link that expires in 7 days', async () => {
  const seen: { req: IncomingMessage; body: string }[] = [];
  const server = createServer((req, res) => {
    let body = '';
    req.on('data', (d) => (body += d)).on('end', () => { seen.push({ req, body }); res.setHeader('ETag', '"x"').end(); });
  }).listen(0, '127.0.0.1');
  await new Promise((r) => server.once('listening', r));
  const endpoint = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  for (const [k, v] of Object.entries({ R2_ENDPOINT: endpoint, R2_ACCESS_KEY_ID: 'id', R2_SECRET_ACCESS_KEY: 'secret', R2_BUCKET: 'statements' })) vi.stubEnv(k, v);
  try {
    const { sharePdf } = await import('./r2');
    const link = new URL(await sharePdf('user/customer/file.pdf', new TextEncoder().encode('%PDF-test'), 'CUS-0001-ledger.pdf'));
    expect(seen).toHaveLength(1);
    expect(seen[0]!.req.method).toBe('PUT');
    expect(seen[0]!.req.url).toMatch(/^\/statements\/user\/customer\/file\.pdf/);
    expect(seen[0]!.req.headers['content-type']).toBe('application/pdf');
    expect(seen[0]!.body).toContain('%PDF-test');
    expect(link.pathname).toBe('/statements/user/customer/file.pdf');
    expect(link.searchParams.get('X-Amz-Expires')).toBe('604800');
    expect(link.searchParams.get('X-Amz-Signature')).toMatch(/^[0-9a-f]{64}$/);
  } finally { server.close(); }
});
