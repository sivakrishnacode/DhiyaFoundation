import { CustomerList } from '@/components/customer-list';
export const metadata = { title: 'Customers' };
export default async function Page({ searchParams }: { searchParams: Promise<{ balance?: string }> }) {
  return <CustomerList initialBalance={(await searchParams).balance === 'due' ? 'due' : 'all'} />;
}
