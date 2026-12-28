'use client';
import { createContext, useCallback, useContext, useEffect, useRef, useState } from 'react';
import { CircleAlert, CircleCheck } from 'lucide-react';

type Tone = 'success' | 'error';
const Ctx = createContext<(message: string, tone?: Tone) => void>(() => {});
export const useToast = () => useContext(Ctx);

export function ToastProvider({ children }: { children: React.ReactNode }) {
  const [toast, setToast] = useState<{ message: string; tone: Tone; key: number } | null>(null);
  const ref = useRef<HTMLDivElement>(null);
  const show = useCallback((message: string, tone: Tone = 'success') => setToast({ message, tone, key: Date.now() }), []);
  useEffect(() => {
    if (!toast) return;
    // The top layer keeps the message above an open dialog.
    ref.current?.showPopover?.();
    const t = setTimeout(() => setToast(null), toast.tone === 'error' ? 6000 : 3000);
    return () => clearTimeout(t);
  }, [toast]);
  return (
    <Ctx.Provider value={show}>
      {children}
      <div aria-live="polite">
        {toast && (
          <div key={toast.key} ref={ref} popover="manual" role={toast.tone === 'error' ? 'alert' : 'status'}
            className={`fade fixed inset-auto bottom-24 left-1/2 m-0 w-max max-w-[calc(100vw-2rem)] -translate-x-1/2 rounded-xl px-4 py-3 text-sm font-medium text-white shadow-lg md:bottom-6 ${toast.tone === 'error' ? 'bg-debit' : 'bg-brand-deep'}`}>
            <span className="flex items-center gap-2">
              {toast.tone === 'error' ? <CircleAlert size={18} /> : <CircleCheck size={18} />}{toast.message}
            </span>
          </div>
        )}
      </div>
    </Ctx.Provider>
  );
}
