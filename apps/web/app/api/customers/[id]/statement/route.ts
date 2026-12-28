import { randomUUID } from 'node:crypto';
import { createApi, endOfDay, isReportKind, startOfDay } from '@dhiya/core';
import { SHARE_DAYS, r2Enabled, sharePdf } from '@/lib/r2';
import { requestClient } from '@/lib/server';
import { renderStatement } from '@/lib/statement-pdf';

export const maxDuration = 60;
const fail = (status: number, error: string) => Response.json({ error }, { status, headers: { 'Cache-Control': 'no-store' } });
const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

function day(value: string | null): string | null | undefined {
  if (!value) return null;
  return /^\d{4}-\d\d-\d\d$/.test(value) && !Number.isNaN(Date.parse(value)) ? value : undefined;
}

async function build(request: Request, id: string) {
  const session = await requestClient(request);
  if (!session) return { error: fail(401, 'Sign in to continue.') };
  const q = new URL(request.url).searchParams;
  const kind = q.get('kind') ?? 'ledger';
  const from = day(q.get('from'));
  const to = day(q.get('to'));
  if (!UUID.test(id) || !isReportKind(kind) || from === undefined || to === undefined || (from && to && from > to)) {
    return { error: fail(400, 'Check the report type and dates.') };
  }
  try {
    const data = await createApi(session.db).statement(id, from && startOfDay(from), to && endOfDay(to));
    const pdf = await renderStatement(data, kind);
    return { pdf: new Uint8Array(pdf), fileName: `${data.customer.code}-${kind}.pdf`, userId: session.userId };
  } catch (e) {
    if ((e as { code?: string }).code === 'P0002') return { error: fail(404, 'Customer not found.') };
    console.error('statement failed', e);
    return { error: fail(500, 'The report could not be created. Try again.') };
  }
}

type Ctx = { params: Promise<{ id: string }> };

/** Downloads the PDF. */
export async function GET(request: Request, { params }: Ctx) {
  const r = await build(request, (await params).id);
  if (r.error) return r.error;
  return new Response(r.pdf, {
    headers: {
      'Content-Type': 'application/pdf',
      'Content-Disposition': `attachment; filename="${r.fileName}"`,
      'Cache-Control': 'private, no-store',
    },
  });
}

/** Stores the PDF in R2 and returns an expiring link to send to the customer. */
export async function POST(request: Request, { params }: Ctx) {
  if (!r2Enabled()) return fail(501, 'Share links are not set up. Download the PDF and send the file.');
  const { id } = await params;
  const r = await build(request, id);
  if (r.error) return r.error;
  try {
    const url = await sharePdf(`${r.userId}/${id}/${randomUUID()}.pdf`, r.pdf, r.fileName);
    return Response.json({ url, expiresInDays: SHARE_DAYS }, { headers: { 'Cache-Control': 'no-store' } });
  } catch (e) {
    console.error('share failed', e);
    return fail(502, 'The share link could not be created. Try again.');
  }
}
