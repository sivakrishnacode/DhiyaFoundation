import { createApi, isMonth } from '@dhiya/core';
import { renderBill } from '@/lib/bill-docx';
import { requestClient } from '@/lib/server';

const fail = (status: number, error: string) => Response.json({ error }, { status, headers: { 'Cache-Control': 'no-store' } });

/** Downloads the Word bill for the customers added in ?month=YYYY-MM. */
export async function GET(request: Request) {
  const session = await requestClient(request);
  if (!session) return fail(401, 'Sign in to continue.');
  const month = new URL(request.url).searchParams.get('month');
  if (!isMonth(month)) return fail(400, 'Choose a month.');
  try {
    const rows = await createApi(session.db).loanBill(month);
    if (rows.length === 0) return fail(404, 'No customer added in this month has a debit entry yet.');
    return new Response(new Uint8Array(renderBill(rows, month)), {
      headers: {
        'Content-Type': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'Content-Disposition': `attachment; filename="Bill-${month}.docx"`,
        'Cache-Control': 'private, no-store',
      },
    });
  } catch (e) {
    console.error('bill failed', e);
    return fail(500, 'The bill could not be created. Try again.');
  }
}
