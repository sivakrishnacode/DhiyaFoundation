import Image from 'next/image';
import logo from '@/assets/logo.png';

export const Brand = ({ className = '' }: { className?: string }) => (
  <Image src={logo} alt="Dhiya Foundation Private Limited" priority className={`h-auto ${className}`} />
);
