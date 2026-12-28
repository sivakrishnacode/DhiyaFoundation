import type { PaymentMode } from './types';

/** Every date is shown and filtered in Indian time, whatever the server or device zone. */
export const TIME_ZONE = 'Asia/Kolkata';
const IST_OFFSET = '+05:30';

const money = new Intl.NumberFormat('en-IN', {
  style: 'currency', currency: 'INR', minimumFractionDigits: 0, maximumFractionDigits: 2,
});

/** ₹1,23,456 or ₹1,23,456.50: paise appear only when there are some. */
export function formatMoney(value: number): string {
  const paise = Math.round(Math.abs(value) * 100);
  const text = money.format(paise / 100);
  const fixed = paise % 100 === 0 ? text : `${text.split('.')[0]}.${String(paise % 100).padStart(2, '0')}`;
  return value < 0 && paise > 0 ? `-${fixed}` : fixed;
}

const dateFmt = new Intl.DateTimeFormat('en-IN', { timeZone: TIME_ZONE, day: '2-digit', month: 'short', year: 'numeric' });
const timeFmt = new Intl.DateTimeFormat('en-IN', { timeZone: TIME_ZONE, hour: 'numeric', minute: '2-digit', hour12: true });

export const formatDate = (iso: string | Date) => dateFmt.format(new Date(iso));
export const formatTime = (iso: string | Date) => timeFmt.format(new Date(iso)).toUpperCase();
export const formatDateTime = (iso: string | Date) => `${formatDate(iso)}, ${formatTime(iso)}`;

const istParts = (at: Date) => new Date(at.getTime() + 5.5 * 3_600_000).toISOString();

/** Value for <input type="date"> in IST. */
export const toDateInput = (at: Date | string = new Date()) => istParts(new Date(at)).slice(0, 10);
/** Value for <input type="datetime-local"> in IST. */
export const toDateTimeInput = (at: Date | string = new Date()) => istParts(new Date(at)).slice(0, 16);
export const fromDateTimeInput = (value: string) => new Date(`${value}:00${IST_OFFSET}`).toISOString();

export const startOfDay = (date: string) => new Date(`${date}T00:00:00${IST_OFFSET}`).toISOString();
/** Exclusive upper bound that includes the whole of `date`. */
export const endOfDay = (date: string) =>
  new Date(new Date(`${date}T00:00:00${IST_OFFSET}`).getTime() + 86_400_000).toISOString();

export const PAYMENT_MODES: { value: PaymentMode; label: string }[] = [
  { value: 'cash', label: 'Cash' },
  { value: 'upi', label: 'UPI' },
  { value: 'bank_transfer', label: 'Bank transfer' },
  { value: 'other', label: 'Other' },
];
export const modeLabel = (mode: PaymentMode | null) =>
  PAYMENT_MODES.find((m) => m.value === mode)?.label ?? '-';

export function balanceLabel(balance: number): string {
  if (balance > 0) return 'You will get';
  if (balance < 0) return 'Advance';
  return 'Settled';
}

/** wa.me needs a country code; ten digits without a + are taken as Indian. */
export function whatsappUrl(mobile: string, text: string): string {
  const digits = mobile.replace(/\D/g, '');
  const full = digits.length === 10 && !mobile.trim().startsWith('+') ? `91${digits}` : digits;
  return `https://wa.me/${full}?text=${encodeURIComponent(text)}`;
}

export function reminderMessage(r: {
  customerName: string; businessName: string; description: string; amount: number | null; dueAt: string;
}): string {
  const amount = r.amount ? ` of ${formatMoney(r.amount)}` : '';
  return `Hello ${r.customerName}, this is a reminder from ${r.businessName} about your payment${amount}, due ${formatDate(r.dueAt)}.\n${r.description}\nThank you.`;
}

/** crypto.randomUUID is missing on plain-http hosts such as LAN sslip.io addresses. */
export function newRequestId(): string {
  const b = crypto.getRandomValues(new Uint8Array(16));
  b[6] = (b[6]! & 0x0f) | 0x40;
  b[8] = (b[8]! & 0x3f) | 0x80;
  const h = Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
}
