'use client';
import { useState } from 'react';
import { MutationCache, QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { friendlyError } from '@dhiya/core';
import { ToastProvider, useToast } from './toast';

function Queries({ children }: { children: React.ReactNode }) {
  const toast = useToast();
  const [client] = useState(() => {
    const c: QueryClient = new QueryClient({
      defaultOptions: { queries: { staleTime: 15_000, retry: 1 } },
      mutationCache: new MutationCache({
        onError: (error) => toast(friendlyError(error), 'error'),
        // Any write can change balances on every screen, so refresh them all.
        onSuccess: () => c.invalidateQueries(),
      }),
    });
    return c;
  });
  return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
}

export const Providers = ({ children }: { children: React.ReactNode }) => (
  <ToastProvider><Queries>{children}</Queries></ToastProvider>
);
