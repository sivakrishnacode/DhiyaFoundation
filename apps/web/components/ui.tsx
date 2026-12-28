'use client';
import { useEffect, useId, useRef } from 'react';
import { ChevronLeft, ChevronRight, LoaderCircle, X, type LucideIcon } from 'lucide-react';
import { PAGE_SIZE, formatMoney, friendlyError } from '@dhiya/core';

const VARIANTS = {
  primary: 'bg-brand text-white hover:bg-brand-deep',
  secondary: 'border border-line bg-surface text-ink hover:bg-canvas',
  ghost: 'text-muted hover:bg-canvas hover:text-ink',
  credit: 'bg-credit text-white hover:brightness-90',
  debit: 'bg-debit text-white hover:brightness-90',
};
type ButtonProps = React.ComponentProps<'button'> & { variant?: keyof typeof VARIANTS; busy?: boolean; icon?: LucideIcon };
export const buttonClass = (variant: keyof typeof VARIANTS = 'primary') =>
  `inline-flex min-h-11 items-center justify-center gap-2 whitespace-nowrap rounded-[10px] px-4 text-sm font-semibold transition disabled:opacity-60 ${VARIANTS[variant]}`;

export function Button({ variant, busy, icon: Icon, className = '', children, disabled, type = 'button', ...rest }: ButtonProps) {
  return (
    <button type={type} disabled={disabled || busy} aria-busy={busy || undefined} className={`${buttonClass(variant)} ${className}`} {...rest}>
      {busy ? <LoaderCircle size={18} className="animate-spin" /> : Icon && <Icon size={18} aria-hidden />}
      {children}
    </button>
  );
}

export function IconButton({ label, icon: Icon, className = '', ...rest }: React.ComponentProps<'button'> & { label: string; icon: LucideIcon }) {
  return (
    <button type="button" aria-label={label} title={label}
      className={`grid size-11 shrink-0 place-items-center rounded-[10px] text-muted transition hover:bg-canvas hover:text-ink ${className}`} {...rest}>
      <Icon size={18} aria-hidden />
    </button>
  );
}

type FieldProps = { label: string; error?: string; hint?: string; className?: string };
function Field({ label, error, hint, className = '', id, children }: FieldProps & { id: string; children: React.ReactNode }) {
  return (
    <div className={className}>
      <label htmlFor={id} className="mb-1.5 block text-sm font-medium">{label}</label>
      {children}
      {(error || hint) && (
        <p id={`${id}-note`} className={`mt-1 text-sm ${error ? 'text-debit' : 'text-muted'}`}>{error ?? hint}</p>
      )}
    </div>
  );
}
const aria = (id: string, p: FieldProps) => ({
  id, 'aria-invalid': Boolean(p.error), 'aria-describedby': p.error || p.hint ? `${id}-note` : undefined,
});
export function TextField({ label, error, hint, className, ...rest }: FieldProps & React.ComponentProps<'input'>) {
  const id = useId();
  return <Field {...{ label, error, hint, className, id }}><input className="input" {...aria(id, { label, error, hint })} {...rest} /></Field>;
}
export function TextArea({ label, error, hint, className, ...rest }: FieldProps & React.ComponentProps<'textarea'>) {
  const id = useId();
  return <Field {...{ label, error, hint, className, id }}><textarea rows={2} className="input py-2.5" {...aria(id, { label, error, hint })} {...rest} /></Field>;
}
export function SelectField({ label, error, hint, className, children, ...rest }: FieldProps & React.ComponentProps<'select'>) {
  const id = useId();
  return <Field {...{ label, error, hint, className, id }}><select className="input" {...aria(id, { label, error, hint })} {...rest}>{children}</select></Field>;
}

export function Modal({ title, onClose, children }: { title: string; onClose: () => void; children: React.ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null);
  const id = useId();
  useEffect(() => { if (!ref.current?.open) ref.current?.showModal(); }, []);
  return (
    <dialog ref={ref} aria-labelledby={id} onClose={onClose}
      onMouseDown={(e) => { if (e.target === e.currentTarget) e.currentTarget.close(); }}
      className="m-auto mb-0 max-h-[92dvh] w-full max-w-full overflow-y-auto rounded-t-2xl bg-surface p-0 text-ink shadow-2xl sm:mb-auto sm:max-w-lg sm:rounded-2xl">
      <div className="p-5 sm:p-6">
        <div className="mb-4 flex items-center justify-between gap-4">
          <h2 id={id} className="text-lg font-semibold">{title}</h2>
          <IconButton label="Close" icon={X} onClick={() => ref.current?.close()} className="-mr-2" />
        </div>
        {children}
      </div>
    </dialog>
  );
}

export function ConfirmDelete({ title, body, busy, onConfirm, onClose }: {
  title: string; body: string; busy: boolean; onConfirm: () => void; onClose: () => void;
}) {
  return (
    <Modal title={title} onClose={onClose}>
      <p className="text-muted">{body}</p>
      <div className="mt-6 flex justify-end gap-2">
        <Button variant="secondary" onClick={onClose}>Cancel</Button>
        <Button variant="debit" busy={busy} onClick={onConfirm}>Delete</Button>
      </div>
    </Modal>
  );
}

export const Skeleton = ({ className = '' }: { className?: string }) => (
  <div aria-hidden className={`animate-pulse rounded-lg bg-line/70 ${className}`} />
);
export const RowsSkeleton = ({ rows = 5 }: { rows?: number }) => (
  <div role="status" aria-label="Loading" className="space-y-3 p-4">
    {Array.from({ length: rows }, (_, i) => <Skeleton key={i} className="h-12" />)}
  </div>
);
export function Empty({ icon: Icon, title, body, children }: { icon: LucideIcon; title: string; body: string; children?: React.ReactNode }) {
  return (
    <div className="flex flex-col items-center px-6 py-12 text-center">
      <span className="grid size-12 place-items-center rounded-full bg-brand-soft text-brand"><Icon size={22} aria-hidden /></span>
      <h3 className="mt-4 font-semibold">{title}</h3>
      <p className="mt-1 max-w-sm text-sm text-muted">{body}</p>
      {children && <div className="mt-5">{children}</div>}
    </div>
  );
}
export function LoadError({ error, retry }: { error: unknown; retry: () => void }) {
  return (
    <div role="alert" className="flex flex-col items-center gap-3 px-6 py-12 text-center">
      <p className="text-debit">{friendlyError(error)}</p>
      <Button variant="secondary" onClick={retry}>Try again</Button>
    </div>
  );
}

export function Pager({ page, total, onPage }: { page: number; total: number; onPage: (p: number) => void }) {
  if (total <= PAGE_SIZE) return null;
  const last = Math.ceil(total / PAGE_SIZE) - 1;
  return (
    <nav aria-label="Pages" className="flex items-center justify-between border-t border-line px-4 py-2 text-sm text-muted">
      <span className="tnum">{page * PAGE_SIZE + 1} to {Math.min(total, (page + 1) * PAGE_SIZE)} of {total}</span>
      <span className="flex">
        <IconButton label="Previous page" icon={ChevronLeft} disabled={page === 0} onClick={() => onPage(page - 1)} className="disabled:opacity-40" />
        <IconButton label="Next page" icon={ChevronRight} disabled={page >= last} onClick={() => onPage(page + 1)} className="disabled:opacity-40" />
      </span>
    </nav>
  );
}

export const Badge = ({ tone, children }: { tone: 'credit' | 'debit' | 'warn' | 'neutral'; children: React.ReactNode }) => (
  <span className={`inline-block whitespace-nowrap rounded-full px-2.5 py-0.5 text-xs font-semibold ${{
    credit: 'bg-credit-soft text-credit', debit: 'bg-debit-soft text-debit',
    warn: 'bg-warn-soft text-warn', neutral: 'bg-canvas text-muted',
  }[tone]}`}>{children}</span>
);

export const balanceTone = (n: number) => (n > 0 ? 'text-debit' : n < 0 ? 'text-credit' : 'text-muted');
export function Stat({ label, value, tone = '', hint }: { label: string; value: number | string; tone?: string; hint?: string }) {
  return (
    <div className="card p-4">
      <p className="text-sm text-muted">{label}</p>
      <p className={`tnum mt-1 text-xl font-semibold ${tone}`}>{typeof value === 'number' ? formatMoney(value) : value}</p>
      {hint && <p className="mt-0.5 text-sm text-muted">{hint}</p>}
    </div>
  );
}
