'use client';

import type { FormEvent } from 'react';
import {
  CheckIcon,
  LockIcon,
  MailIcon,
  SparklesIcon,
  UserIcon,
  WalletIcon,
} from './icons';
import PixelCatMascot from './PixelCatMascot';

interface AuthViewProps {
  signup: boolean;
  busy: boolean;
  supabaseReady: boolean;
  onSubmit: (event: FormEvent<HTMLFormElement>) => void;
  onToggleMode: () => void;
}

export default function AuthView({
  signup,
  busy,
  supabaseReady,
  onSubmit,
  onToggleMode,
}: AuthViewProps) {
  return (
    <div className="auth-screen">
      <div className="auth-card">
        <aside className="auth-aside">
          <div className="auth-brand">
            <span className="brand-mark light" aria-hidden="true">
              <WalletIcon size={20} />
              <PixelCatMascot variant="peeking" size={28} className="brand-cat" />
            </span>
            <div>
              <div className="brand-name">DOMAS</div>
              <div className="brand-sub">Keuangan Mahasiswa</div>
            </div>
          </div>

          <div className="auth-copy">
            <span className="auth-eyebrow">
              <SparklesIcon size={13} />
              Solusi Keuangan Pintar
            </span>
            <h1>Kelola uang kuliahmu, tanpa drama akhir bulan.</h1>
            <p>
              Catat transaksi, atur budget, tagih patungan, dan pantau tagihan rutin dalam satu
              dashboard yang rapi.
            </p>

            <ul className="auth-features">
              <li>
                <CheckIcon size={14} />
                Budgeting per kategori dengan peringatan dini
              </li>
              <li>
                <CheckIcon size={14} />
                Split bill & piutang otomatis
              </li>
              <li>
                <CheckIcon size={14} />
                Pengingat tagihan rutin H-3
              </li>
            </ul>
          </div>

          <div className="auth-quote">
            “Uang habis sebelum akhir bulan? Sekarang ketahuan ke mana perginya.”
          </div>
        </aside>

        <section className="auth-panel">
          <div className="auth-heading">
            <div className="auth-eyebrow">Selamat datang</div>
            <h2>{signup ? 'Daftar akun baru' : 'Masuk ke DOMAS'}</h2>
            <p>
              {signup
                ? 'Mulai kelola keuanganmu secara rapi dan transparan.'
                : 'Gunakan akun yang sudah terdaftar untuk melanjutkan.'}
            </p>
          </div>

          {!supabaseReady && (
            <div className="notice warning">
              Supabase belum dikonfigurasi. Isi `.env.local` dengan `NEXT_PUBLIC_SUPABASE_URL`
              dan key Supabase lalu restart server.
            </div>
          )}

          <form onSubmit={onSubmit} className="form auth-form">
            {signup && (
              <label>
                Nama Lengkap / Panggilan
                <div className="input-with-icon">
                  <UserIcon size={15} />
                  <input
                    name="name"
                    autoComplete="name"
                    maxLength={100}
                    placeholder="Nama kamu"
                    required
                  />
                </div>
              </label>
            )}

            <label>
              Email
              <div className="input-with-icon">
                <MailIcon size={15} />
                <input
                  name="email"
                  type="email"
                  autoComplete="email"
                  placeholder="nama@kampus.ac.id"
                  required
                />
              </div>
            </label>

            <label>
              Kata Sandi
              <div className="input-with-icon">
                <LockIcon size={15} />
                <input
                  name="password"
                  type="password"
                  autoComplete={signup ? 'new-password' : 'current-password'}
                  minLength={8}
                  placeholder="Minimal 8 karakter"
                  required
                />
              </div>
            </label>

            <button
              className="primary btn-block"
              disabled={busy || !supabaseReady}
              type="submit"
            >
              {busy ? 'Memproses…' : signup ? 'Daftar Sekarang' : 'Masuk'}
            </button>
          </form>

          <div className="auth-switch">
            {signup ? 'Sudah punya akun?' : 'Belum punya akun?'}{' '}
            <button type="button" className="text-button" onClick={onToggleMode}>
              {signup ? 'Masuk' : 'Daftar gratis'}
            </button>
          </div>
        </section>
      </div>
    </div>
  );
}
