import Link from 'next/link';
export default function NotFound() {
  return <main className="grid min-h-dvh place-content-center px-6 text-center"><h1 className="text-2xl font-semibold">Page not found</h1><Link href="/" className="mt-3 font-semibold text-brand">Go to dashboard</Link></main>;
}
