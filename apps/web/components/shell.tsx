'use client';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect } from 'react';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { BadgeCheck, BellRing, HandCoins, LayoutDashboard, LogOut, Settings, Users, type LucideIcon } from 'lucide-react';
import { formatDateTime } from '@dhiya/core';
import { getApi, getDb } from '@/lib/client';
import { Brand } from './brand';

const NAV: { href: string; label: string; short?: string; icon: LucideIcon }[] = [
  { href: '/', label: 'Dashboard', icon: LayoutDashboard },
  { href: '/customers', label: 'Customers', icon: Users },
  { href: '/follow-ups', label: 'Follow-up loans', short: 'Follow-ups', icon: HandCoins },
  { href: '/sanctions', label: 'Sanctions', icon: BadgeCheck },
  { href: '/reminders', label: 'Reminders', icon: BellRing },
  { href: '/settings', label: 'Settings', icon: Settings },
];

export async function signOut() {
  await getDb().auth.signOut({ scope: 'local' });
  location.assign('/login');
}

/** Shows changes made on another device without a reload. */
function useLiveSync() {
  const client = useQueryClient();
  useEffect(() => {
    const db = getDb();
    let timer: ReturnType<typeof setTimeout>;
    const refresh = () => { clearTimeout(timer); timer = setTimeout(() => client.invalidateQueries(), 250); };
    const channel = db.channel('ledger');
    for (const table of ['customers', 'transactions', 'reminders', 'follow_up_loans', 'sanctions']) {
      channel.on('postgres_changes', { event: '*', schema: 'public', table }, refresh);
    }
    channel.subscribe();
    return () => { clearTimeout(timer); void db.removeChannel(channel); };
  }, [client]);
}

/** Browser notifications for reminders that fall due while the app is open. */
function useDueNotifications() {
  const { data } = useQuery({
    queryKey: ['reminders', 'open'], queryFn: () => getApi().reminders({ open: true }), refetchInterval: 60_000,
  });
  useEffect(() => {
    if (!data || typeof Notification === 'undefined' || Notification.permission !== 'granted') return;
    const now = Date.now();
    const timers = data.map((r) => ({ r, wait: new Date(r.due_at).getTime() - now }))
      .filter(({ wait }) => wait > 0 && wait < 60_000 * 60)
      .map(({ r, wait }) => setTimeout(() => {
        try {
          new Notification(`Payment reminder: ${r.customer_name}`, { body: `${r.description}\nDue ${formatDateTime(r.due_at)}`, tag: r.id });
        } catch { /* some mobile browsers only allow notifications from a service worker */ }
      }, wait));
    return () => timers.forEach(clearTimeout);
  }, [data]);
  return data?.filter((r) => r.status === 'overdue').length ?? 0;
}

export function Shell({ children }: { children: React.ReactNode }) {
  const path = usePathname();
  useLiveSync();
  const overdue = useDueNotifications();
  const active = (href: string) => (href === '/' ? path === '/' : path.startsWith(href));
  return (
    <div className="min-h-dvh md:grid md:grid-cols-[232px_1fr]">
      <aside className="sticky top-0 hidden h-dvh flex-col border-r border-line bg-surface p-4 md:flex">
        <Link href="/" className="px-3 py-2"><Brand className="w-36" /></Link>
        <nav aria-label="Main" className="mt-6 flex-1 space-y-1">
          {NAV.map(({ href, label, icon: Icon }) => (
            <Link key={href} href={href} aria-current={active(href) ? 'page' : undefined}
              className={`flex min-h-11 items-center gap-3 rounded-[10px] px-3 text-sm font-medium transition ${active(href) ? 'bg-brand-soft text-brand' : 'text-muted hover:bg-canvas hover:text-ink'}`}>
              <Icon size={19} aria-hidden />{label}
              {href === '/reminders' && overdue > 0 && <span className="tnum ml-auto rounded-full bg-debit px-2 text-xs font-semibold text-white">{overdue}<span className="sr-only"> overdue</span></span>}
            </Link>
          ))}
        </nav>
        <button type="button" onClick={signOut} className="flex min-h-11 items-center gap-3 rounded-[10px] px-3 text-sm font-medium text-muted hover:bg-canvas hover:text-ink"><LogOut size={19} aria-hidden />Sign out</button>
      </aside>
      <main className="mx-auto w-full min-w-0 max-w-6xl px-4 pb-28 pt-5 md:px-8 md:pb-12 md:pt-8">{children}</main>
      <nav aria-label="Main" className="fixed inset-x-0 bottom-0 z-10 grid grid-cols-6 border-t border-line bg-surface pb-[env(safe-area-inset-bottom)] md:hidden">
        {NAV.map(({ href, label, short, icon: Icon }) => (
          <Link key={href} href={href} aria-current={active(href) ? 'page' : undefined}
            className={`relative flex min-h-16 flex-col items-center justify-center gap-1 text-[11px] font-medium ${active(href) ? 'text-brand' : 'text-muted'}`}>
            <Icon size={21} aria-hidden />{short ?? label}
            {href === '/reminders' && overdue > 0 && <span className="absolute right-[28%] top-2 size-2 rounded-full bg-debit" />}
          </Link>
        ))}
      </nav>
    </div>
  );
}
