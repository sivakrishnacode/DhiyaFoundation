'use client';
import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { AlarmClock } from 'lucide-react';
import type { ReminderStatus } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { NotifyButton } from './notify-button';
import { ReminderList } from './reminder-list';
import { Empty, LoadError, RowsSkeleton } from './ui';

const FILTERS: [ReminderStatus | 'open', string][] = [['open', 'Open'], ['overdue', 'Overdue'], ['pending', 'Pending'], ['completed', 'Completed']];
export function AllReminders() {
  const [filter, setFilter] = useState<ReminderStatus | 'open'>('open');
  const list = useQuery({ queryKey: ['reminders', 'all'], queryFn: () => getApi().reminders({}) });
  const items = list.data?.filter((r) => (filter === 'open' ? r.status !== 'completed' : r.status === filter));
  return (
    <>
      <header className="mb-5 flex flex-wrap items-center justify-between gap-3"><h1 className="text-2xl font-semibold">Reminders</h1><NotifyButton /></header>
      <div role="group" aria-label="Show" className="mb-4 flex gap-2 overflow-x-auto">{FILTERS.map(([key, label]) => (
        <button key={key} type="button" aria-pressed={filter === key} onClick={() => setFilter(key)} className={`min-h-11 rounded-full px-4 text-sm font-semibold transition ${filter === key ? 'bg-brand text-white' : 'bg-surface text-muted hover:text-ink'}`}>{label}</button>
      ))}</div>
      <div className="card overflow-hidden">
        {list.isError ? <LoadError error={list.error} retry={list.refetch} /> : !items ? <RowsSkeleton /> : items.length === 0
          ? <Empty icon={AlarmClock} title="No reminders here" body="Open a customer and choose Reminders to set one." /> : <ReminderList items={items} showCustomer />}
      </div>
    </>
  );
}
