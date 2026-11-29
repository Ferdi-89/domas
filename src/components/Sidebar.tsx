'use client';

import type { ComponentType } from 'react';
import type { User } from '@supabase/supabase-js';
import { LogOut } from 'lucide-react';
import {
  BarChartIcon,
  GridIcon,
  PieChartIcon,
  ReceiptIcon,
  UsersIcon,
} from './icons';

export type TabKey =
  | 'dashboard'
  | 'transactions'
  | 'budgets'
  | 'shopping'
  | 'split_bill'
  | 'subscriptions'
  | 'analytics';

type NavItem = {
  key: TabKey;
  label: string;
  Icon: ComponentType<{ size?: number; className?: string }>;
};

const NAV_ITEMS: NavItem[] = [
  { key: 'dashboard', label: 'Beranda', Icon: GridIcon },
  { key: 'transactions', label: 'Transaksi', Icon: ReceiptIcon },
  { key: 'budgets', label: 'Anggaran & Belanja', Icon: PieChartIcon },
  { key: 'split_bill', label: 'Split Bill', Icon: UsersIcon },
  { key: 'subscriptions', label: 'Langganan', Icon: ReceiptIcon },
  { key: 'analytics', label: 'Laporan', Icon: BarChartIcon },
];

interface SidebarProps {
  activeTab: TabKey;
  onSelectTab: (tab: TabKey) => void;
  user: User | null;
  displayName: string;
  userEmail?: string;
  avatarUrl?: string | null;
  onSignOut: () => void;
  open: boolean;
  onClose: () => void;
}

function initials(name: string, email: string) {
  const source = name.trim() || email.trim();
  const parts = source.split(/\s+/).filter(Boolean);
  if (parts.length === 0) return 'D';
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase();
}

export default function Sidebar({
  activeTab,
  onSelectTab,
  user,
  displayName,
  userEmail,
  onSignOut,
  open,
  onClose,
}: SidebarProps) {
  const email = userEmail || user?.email || '';
  const name = displayName || user?.email?.split('@')[0] || 'Pengguna';

  function handleLogout() {
    onSignOut();
  }

  return (
    <aside className={`sidebar h-screen overflow-hidden flex ${open ? 'open' : ''}`} aria-label="Navigasi utama DOMAS">
      <div className="sidebar-brand brand-layout">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src="/screen2.png"
          alt="DOMAS"
          className="w-8 h-8 object-contain"
          draggable={false}
        />
        <div className="brand-text">
          <div className="brand-name font-bold">DOMAS</div>
        </div>
      </div>

      <button
        className="sidebar-cta"
        type="button"
        onClick={() => {
          onSelectTab('transactions');
          onClose();
        }}
      >
        + CATAT TRANSAKSI
        <span className="kbd-hint">[N]</span>
      </button>

      <nav className="sidebar-nav" aria-label="Menu aplikasi">
        {NAV_ITEMS.map(({ key, label, Icon }) => (
          <button
            key={key}
            type="button"
            className={`sidebar-link ${activeTab === key ? 'active' : ''}`}
            onClick={() => {
              onSelectTab(key);
              onClose();
            }}
            title={label}
            aria-current={activeTab === key ? 'page' : undefined}
          >
            <Icon size={16} />
            <span>{label}</span>
          </button>
        ))}
      </nav>

      <div className="sidebar-footer">
        <div className="h-16 px-4 border-t border-zinc-200 bg-white flex items-center justify-between w-full shrink-0">
          <div className="flex items-center gap-3 min-w-0 flex-1 pr-3">
            <span className="profile-avatar profile-avatar-black" role="img" aria-label={name}>
              {initials(name, email)}
            </span>
            <div className="profile-info min-w-0">
              <div className="profile-name truncate" title={name}>{name}</div>
              <div className="profile-role truncate" title={email}>{email}</div>
            </div>
          </div>
          <button
            type="button"
            onClick={handleLogout}
            title="Keluar"
            aria-label="Keluar"
            className="shrink-0 ml-auto bg-transparent border-0 shadow-none p-1.5 text-zinc-700 hover:text-red-600 transition-colors"
          >
            <LogOut className="w-4 h-4" />
          </button>
        </div>
      </div>
    </aside>
  );
}
