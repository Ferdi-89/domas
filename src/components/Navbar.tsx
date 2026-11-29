'use client';

import { useEffect, useState } from 'react';
import type { User } from '@supabase/supabase-js';
import { BellIcon, LogOutIcon, MenuIcon, UserIcon } from './icons';
import type { TabKey } from './Sidebar';

export type TopbarNotification = {
  id: string;
  title: string;
  description: string;
  tone: 'green' | 'amber' | 'blue';
};

interface NavbarProps {
  user: User | null;
  displayName?: string;
  userEmail?: string;
  avatarUrl?: string | null;
  notifications?: TopbarNotification[];
  onOpenMenu?: () => void;
  onSignOut: () => void;
  onPeriodChange?: (periodOffset: number) => void;
}

export type { TabKey };

function initials(name: string, email: string) {
  const source = name.trim() || email.trim();
  const parts = source.split(/\s+/).filter(Boolean);
  if (parts.length === 0) return 'D';
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase();
}

export default function Navbar({
  user,
  displayName,
  userEmail,
  notifications = [],
  onOpenMenu = () => {},
  onSignOut,
  onPeriodChange,
}: NavbarProps) {
  const [panel, setPanel] = useState<'notifications' | 'user' | null>(null);
  const [periodOffset, setPeriodOffset] = useState(0);

  const email = userEmail || user?.email || '';
  const name = displayName || user?.email?.split('@')[0] || 'Pengguna';
  const now = new Date();
  const periodDate = new Date(now.getFullYear(), now.getMonth() + periodOffset, 1);
  const periodLabel = periodDate
    .toLocaleDateString('id-ID', { month: 'long', year: 'numeric' })
    .toUpperCase();

  useEffect(() => {
    function onKeyDown(event: KeyboardEvent) {
      if (event.key === 'Escape') {
        setPanel(null);
      }
    }

    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, []);

  function changePeriod(nextOffset: number) {
    setPeriodOffset(nextOffset);
    onPeriodChange?.(nextOffset);
  }

  return (
    <header className="topbar ledger-topbar">
      <div className="topbar-left">
        <button
          type="button"
          className="icon-button mobile-menu-button"
          onClick={onOpenMenu}
          aria-label="Buka menu navigasi"
        >
          <MenuIcon size={18} />
        </button>

        <div className="period-selector" aria-label="Pemilih periode bulan">
          <button
            type="button"
            className="period-nav"
            onClick={() => changePeriod(periodOffset - 1)}
            aria-label="Bulan sebelumnya"
          >
            &lt;
          </button>
          <span className="period-label">{periodLabel}</span>
          <button
            type="button"
            className="period-nav"
            onClick={() => changePeriod(periodOffset + 1)}
            aria-label="Bulan berikutnya"
          >
            &gt;
          </button>
        </div>

        <div className="ledger-status">
          <span className="ledger-square green" aria-hidden="true">■</span>
          <span>LEDGER STATUS: SYNCHRONIZED</span>
        </div>
      </div>

      <div className="topbar-actions">
        <div className="topbar-search" role="search">
          <input
            type="search"
            placeholder="Cari entri..."
            aria-label="Cari entri"
          />
          <span className="kbd-hint">⌘K</span>
        </div>

        <div className="dropdown">
          <button
            type="button"
            className={`icon-button bell-button ${panel === 'notifications' ? 'active' : ''}`}
            onClick={() => setPanel(panel === 'notifications' ? null : 'notifications')}
            title="Notifikasi"
            aria-label="Notifikasi"
            aria-expanded={panel === 'notifications'}
          >
            <BellIcon size={17} />
            <span className="dot red-dot" aria-hidden="true" />
          </button>

          {panel === 'notifications' && (
            <div className="dropdown-panel notifications-panel">
              <div className="dropdown-head">
                <strong>Notifikasi</strong>
                <span>{notifications.length} baru</span>
              </div>
              {notifications.length > 0 ? (
                notifications.map(item => (
                  <div key={item.id} className="notification-item">
                    <span className={`notification-dot ${item.tone}`} />
                    <div>
                      <div className="notification-title">{item.title}</div>
                      <div className="notification-desc">{item.description}</div>
                    </div>
                  </div>
                ))
              ) : (
                <div className="dropdown-empty">Belum ada notifikasi baru.</div>
              )}
            </div>
          )}
        </div>

        <div className="topbar-profile dropdown">
          <button
            type="button"
            className={`topbar-user w-9 h-9 rounded-full bg-zinc-950 text-white ${panel === 'user' ? 'active' : ''}`}
            title={name}
            aria-label="Menu pengguna"
            aria-haspopup="menu"
            aria-expanded={panel === 'user'}
            onClick={() => setPanel(panel === 'user' ? null : 'user')}
          >
            <UserIcon size={16} />
          </button>

          {panel === 'user' && (
            <div className="dropdown-panel user-panel" role="menu">
              <div className="user-panel-head">
                <span className="topbar-avatar large profile-avatar-black" role="img" aria-label={name}>
                  {initials(name, email)}
                </span>
                <div className="user-panel-meta">
                  <div className="user-panel-name" title={name}>{name}</div>
                  <div className="user-panel-role" title={email}>{email}</div>
                </div>
              </div>

              <button
                type="button"
                className="user-panel-logout"
                role="menuitem"
                onClick={() => {
                  setPanel(null);
                  onSignOut();
                }}
              >
                <LogOutIcon size={15} />
                Keluar
              </button>
            </div>
          )}
        </div>
      </div>

      {panel && (
        <button
          type="button"
          className="dropdown-backdrop"
          onClick={() => setPanel(null)}
          aria-label="Tutup menu"
        />
      )}
    </header>
  );
}
