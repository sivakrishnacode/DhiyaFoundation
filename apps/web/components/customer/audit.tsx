import { formatDateTime, formatMoney, type AuditEntry } from '@dhiya/core';

const LABELS: Record<string, string> = {
  name: 'Name', mobile: 'Mobile', address: 'Address', email: 'Email', is_active: 'Active', added_on: 'Date added', amount: 'Amount', type: 'Type',
  occurred_at: 'Date', payment_mode: 'Mode', reference: 'Reference', registration_name_1: 'Registration name 1', registration_name_2: 'Registration name 2', notes: 'Notes', description: 'Description', due_at: 'Due', completed_at: 'Completed',
};
function show(key: string, v: unknown): string {
  if (v === null || v === '' || v === undefined) return 'empty';
  if (key === 'amount') return formatMoney(Number(v));
  if (key.endsWith('_at')) return formatDateTime(String(v));
  if (typeof v === 'boolean') return v ? 'yes' : 'no';
  return String(v).replace(/_/g, ' ');
}
function title(a: AuditEntry) {
  const d = a.new_data ?? {};
  const what = a.entity === 'transaction'
    ? `${d.source === 'payment' ? 'Payment' : d.type === 'credit' ? 'Credit' : 'Debit'} of ${formatMoney(Number(d.amount))}`
    : a.entity === 'reminder' ? 'Reminder' : 'Customer';
  return `${what} ${a.entity === 'customer' && a.action === 'created' ? 'added' : a.action}`;
}

export function AuditList({ items }: { items: AuditEntry[] }) {
  return (
    <ol className="divide-y divide-line">
      {items.map((a) => {
        const changes = a.action === 'updated' && a.old_data && a.new_data
          ? Object.keys(LABELS).filter((k) => JSON.stringify(a.old_data![k]) !== JSON.stringify(a.new_data![k])) : [];
        return (
          <li key={a.id} className="py-3 text-sm">
            <p className="font-medium">{title(a)}</p>
            {changes.map((k) => <p key={k} className="break-words text-muted">{LABELS[k]}: {show(k, a.old_data![k])} → {show(k, a.new_data![k])}</p>)}
            <p className="text-muted">{formatDateTime(a.created_at)}</p>
          </li>
        );
      })}
    </ol>
  );
}
