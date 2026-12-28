import type { Metadata, Viewport } from 'next';
import localFont from 'next/font/local';
import { Providers } from '@/components/providers';
import './globals.css';

const figtree = localFont({ src: './fonts/Figtree.ttf', variable: '--font-figtree', weight: '300 900' });

export const metadata: Metadata = {
  title: { default: 'Dhiya Ledger', template: '%s | Dhiya Ledger' },
  description: 'Customer accounts, payments and reminders for your business.',
};
export const viewport: Viewport = { themeColor: '#164fa4' };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en-IN" className={figtree.variable}>
      <body><Providers>{children}</Providers></body>
    </html>
  );
}
