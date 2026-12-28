import { Brand } from '@/components/brand';
export default function AuthLayout({ children }: { children: React.ReactNode }) {
  return (
    <main className="grid min-h-dvh lg:grid-cols-[1fr_1.1fr]">
      <section className="flex flex-col justify-between bg-brand-deep px-6 py-8 text-white lg:p-12">
        <span className="self-start rounded-xl bg-white px-4 py-3"><Brand className="w-32 lg:w-44" /></span>
        <p className="mt-6 max-w-md text-2xl font-semibold leading-snug lg:mt-0 lg:text-4xl">
          Know who owes you, how much, and since when.
        </p>
        <p className="mt-2 hidden max-w-sm text-white/75 lg:block">The same accounts on your phone and your computer.</p>
      </section>
      <section className="flex items-start justify-center px-5 py-10 lg:items-center"><div className="w-full max-w-sm">{children}</div></section>
    </main>
  );
}
