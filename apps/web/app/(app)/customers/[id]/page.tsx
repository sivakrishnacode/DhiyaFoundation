import { CustomerProfile } from '@/components/customer/profile';
import { isTab } from '@/components/customer/tabs';
export const metadata = { title: 'Customer' };
export default async function Page({ params, searchParams }: { params: Promise<{ id: string }>; searchParams: Promise<{ tab?: string }> }) {
  const { tab } = await searchParams;
  return <CustomerProfile id={(await params).id} initialTab={isTab(tab) ? tab : 'details'} />;
}
