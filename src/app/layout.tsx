import type { Metadata } from 'next';
import './styles.css';

export const metadata: Metadata = {
  title: 'DOMAS · Dashboard Keuangan Mahasiswa',
  description:
    'Dashboard pengelolaan keuangan mahasiswa: saldo, budget, tagihan rutin, split bill, dan analitik.',
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="id" suppressHydrationWarning>
      <body suppressHydrationWarning>{children}</body>
    </html>
  );
}
