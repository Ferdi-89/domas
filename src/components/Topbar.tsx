'use client';

import { useEffect, useState } from 'react';
import type { User } from '@supabase/supabase-js';
import {
  BellIcon,
  LogOutIcon,
  MenuIcon,
  SearchIcon,
  XIcon,
} from './icons';

export type TopbarNotification = {
  id: string;
  title: string;
  description: string;
  tone: 'green' | 'amber' | 'blue';
};

interface TopbarProps {
  user: User | null;
  displayName: string;
  userEmail?: string;
  avatarUrl?: string | null;
  notifications: TopbarNotification[];
  onOpenMenu: () => void;
  onSignOut: () => void;
}

export default function Topbar({
  user,
  displayName,
  userEmail,
  avatarUrl,
  notifications,
  onOpenMenu,
  onSignOut,
}: TopbarProps) {
  const [panel, setPanel] = useState<'notifications' | 'user' | null>(null);
  const [searchOpen, setSearchOpen] = useState(false);
  const avatar = avatarUrl || '/avatar.svg';
  const email = userEmail || user?.email || '';

  useEffect(() => {
    function onKeyDown(event: KeyboardEvent) {
      if (event.key === 'Escape') {
        setPanel(null);
        setSearchOpen(false);
      }
    }

    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, []);

  return (
    <header className="topbar">
      <div className="topbar-left">
        <button
          type="button"
          className="icon-button mobile-menu-button"
          onClick={onOpenMenu}
          aria-label="Buka menu navigasi"
        >
          <MenuIcon size={18} />
        </button>

        <div className="topbar-breadcrumb">
          <strong>Mahasiswa Portal</strong>
          <span className="sep">|</span>
          <span className="optional">Solusi Keuangan Pintar</span>
        </div>
      </div>

      <div className="topbar-actions">
        {searchOpen ? (
          <div className="topbar-search">
            <SearchIcon size={15} />
            <input
              autoFocus
              type="search"
              placeholder="Cari transaksi, kategori..."
              aria-label="Cari transaksi atau kategori"
              onKeyDown={event => {
                if (event.key === 'Escape') setSearchOpen(false);
              }}
            />
            <button
              type="button"
              className="topbar-search-close"
              onClick={() => setSearchOpen(false)}
              aria-label="Tutup pencarian"
            >
              <XIcon size={13} />
            </button>
          </div>
        ) : (
          <button
            type="button"
            className="icon-button"
            onClick={() => setSearchOpen(true)}
            title="Cari"
            aria-label="Cari"
          >
            <SearchIcon size={17} />
          </button>
        )}

        <div className="dropdown">
          <button
            type="button"
            className={`icon-button ${panel === 'notifications' ? 'active' : ''}`}
            onClick={() => setPanel(panel === 'notifications' ? null : 'notifications')}
            title="Notifikasi"
            aria-label="Notifikasi"
            aria-expanded={panel === 'notifications'}
          >
            <BellIcon size={17} />
            {notifications.length > 0 && <span className="dot" />}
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

        <div className="topbar-profile">
          <div className="dropdown">
            <button
              type="button"
              className={`topbar-user ${panel === 'user' ? 'active' : ''}`}
              onClick={() => setPanel(panel === 'user' ? null : 'user')}
              aria-label="Menu pengguna"
              aria-expanded={panel === 'user'}
              title={displayName}
            >
              <span
                className="topbar-avatar"
                style={{ backgroundImage: `url(${avatar})` }}
                role="img"
                aria-label={displayName}
              />
            </button>

            {panel === 'user' && (
              <div className="dropdown-panel user-panel">
                <div className="user-panel-head">
                  <span
                    className="topbar-avatar large"
                    style={{ backgroundImage: `url(${avatar})` }}
                    role="img"
                    aria-label={displayName}
                  />
                  <div className="user-panel-meta">
                    <div className="user-panel-name" title={displayName}>{displayName}</div>
                    <div className="user-panel-role" title={email}>{email}</div>
                  </div>
                </div>

                <button
                  type="button"
                  className="user-panel-logout"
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

          <div className="topbar-user-info">
            <div className="topbar-user-name" title={displayName}>{displayName}</div>
            <div className="topbar-user-email" title={email}>{email}</div>
          </div>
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
