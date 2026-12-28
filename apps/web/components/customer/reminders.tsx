'use client';
import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { AlarmClock, Plus } from 'lucide-react';
import type { Customer } from '@dhiya/core';
import { getApi } from '@/lib/client';
import { NotifyButton } from '../notify-button';
import { ReminderForm, ReminderList } from '../reminder-list';
import { Button, Empty, LoadError, RowsSkeleton } from '../ui';

export function Reminders({ customer: c }: { customer: Customer }) {
  const [adding, setAdding] = useState(false);
  const list = useQuery({ queryKey: ['reminders', c.id], queryFn: () => getApi().reminders({ customerId: c.id }) });
  return (
    <>
      <div className="mb-4 flex flex-wrap gap-2"><Button icon={Plus} onClick={() => setAdding(true)}>New reminder</Button><NotifyButton /></div>
      <div className="card overflow-hidden">
        {list.isError ? <LoadError error={list.error} retry={list.refetch} /> : !list.data ? <RowsSkeleton rows={3} /> : list.data.length === 0
          ? <Empty icon={AlarmClock} title="No reminders" body="Set a due date and send the reminder on WhatsApp when it is time." /> : <ReminderList items={list.data} />}
      </div>
      {adding && <ReminderForm customerId={c.id} pending={Math.max(0, c.balance)} onClose={() => setAdding(false)} />}
    </>
  );
}
