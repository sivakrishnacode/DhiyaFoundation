'use client';
import { useEffect, useState } from 'react';
import { Bell } from 'lucide-react';
import { Button } from './ui';
export function NotifyButton() {
  const [state, setState] = useState<NotificationPermission | 'unsupported'>('unsupported');
  useEffect(() => { if (typeof Notification !== 'undefined' && window.isSecureContext) setState(Notification.permission); }, []);
  if (state !== 'default') return null;
  return <Button variant="secondary" icon={Bell} onClick={async () => setState(await Notification.requestPermission())}>Turn on notifications</Button>;
}
