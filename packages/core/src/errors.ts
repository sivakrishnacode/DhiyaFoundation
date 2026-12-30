interface DbError { code?: string; message?: string; details?: string | null }

const isDuplicate = (e: DbError, constraint: string) =>
  e.code === '23505' && `${e.message} ${e.details ?? ''}`.includes(constraint);

/** True when a file's details were saved by an earlier attempt. */
export const isSavedFile = (e: DbError) => isDuplicate(e, 'attachments_pkey');

/** A repeated request id means the first attempt was saved, so it counts as success. */
export const isReplay = (e: DbError) => isDuplicate(e, 'transactions_request_key');

export function friendlyError(error: unknown): string {
  const e = (error ?? {}) as DbError;
  if (isDuplicate(e, 'customers_owner_mobile_key')) return 'Another customer already uses this mobile number.';
  if (isDuplicate(e, 'transactions_reference_key')) return 'This reference / UTR number is already recorded.';
  if (isDuplicate(e, 'attachments_registration_key')) return 'This customer already has a registration photo. Delete it first.';
  if (e.code === '23514') return 'Some details are not valid. Check them and try again.';
  if (e.code === '42501' || e.code === 'PGRST301') return 'Your session has ended. Sign in again.';
  if (e.code === 'P0001' || e.code === 'P0002') return e.message ?? 'That could not be saved.';
  if (/fetch|network/i.test(e.message ?? '')) return 'No connection to the server. Check your internet and try again.';
  return e.message || 'Something went wrong. Try again.';
}
