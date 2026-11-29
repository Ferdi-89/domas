'use client';

import { use, useEffect, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { formatRupiah, formatDate } from '@/lib/format';
import { GuestSplitBill } from '@/types';
import Link from 'next/link';

export default function GuestBillPage({ params }: { params: Promise<{ token: string }> }) {
  const resolvedParams = use(params);
  const token = resolvedParams.token;

  const [bill, setBill] = useState<GuestSplitBill | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    async function fetchGuestBill() {
      if (!supabase) {
        setError('Konfigurasi database belum tersedia.');
        setLoading(false);
        return;
      }

      try {
        const { data, error: rpcError } = await supabase.rpc('get_guest_split_bill', {
          p_guest_token: token,
        });

        if (rpcError) throw rpcError;
        if (!data || !data.id) {
          setError('Tagihan tidak ditemukan atau tautan sudah kadaluarsa.');
        } else {
          setBill(data as GuestSplitBill);
        }
      } catch (err: unknown) {
        const msg = err instanceof Error ? err.message : 'Gagal memuat rincian tagihan.';
        setError(msg);
      } finally {
        setLoading(false);
      }
    }

    if (token) {
      void fetchGuestBill();
    }
  }, [token]);

  if (loading) {
    return (
      <main className="shell">
        <div className="panel" style={{ textAlign: 'center', padding: '48px 24px' }}>
          <div className="loading-spinner" />
          <p className="muted">Memuat rincian tagihan patungan...</p>
        </div>
      </main>
    );
  }

  if (error || !bill) {
    return (
      <main className="shell">
        <header className="header">
          <div className="eyebrow">DOMAS · GUEST LINK</div>
          <h1>Rincian Tagihan</h1>
        </header>
        <div className="notice error">{error || 'Tagihan tidak ditemukan.'}</div>
        <div className="panel" style={{ textAlign: 'center' }}>
          <p className="muted">Pastikan URL tautan yang Anda buka sudah sesuai.</p>
          <Link href="/" className="primary text-center" style={{ display: 'inline-block', marginTop: '12px' }}>
            Kembali ke Beranda
          </Link>
        </div>
      </main>
    );
  }

  const itemsSubtotal = bill.items.reduce((acc, item) => acc + item.price * item.quantity, 0);

  return (
    <main className="shell">
      <header className="header">
        <div className="eyebrow">DOMAS · RINCIAN PATUNGAN (READ-ONLY)</div>
        <h1>{bill.title}</h1>
        <p>
          Dibuat pada {formatDate(bill.created_at)} · Status:{' '}
          <span className={`badge ${bill.status === 'settled' ? 'badge-success' : 'badge-warning'}`}>
            {bill.status === 'settled' ? 'Lunas / Selesai' : 'Aktif / Belum Selesai'}
          </span>
        </p>
      </header>

      {/* Ringkasan Total */}
      <section className="panel summary-card">
        <h2>Total Tagihan</h2>
        <div className="summary-amount">{formatRupiah(bill.total_amount)}</div>
        <div className="summary-breakdown">
          <div className="breakdown-row">
            <span>Subtotal Item:</span>
            <span>{formatRupiah(itemsSubtotal)}</span>
          </div>
          {bill.tax_amount > 0 && (
            <div className="breakdown-row">
              <span>Pajak:</span>
              <span>+{formatRupiah(bill.tax_amount)}</span>
            </div>
          )}
          {bill.discount_amount > 0 && (
            <div className="breakdown-row discount">
              <span>Diskon:</span>
              <span>-{formatRupiah(bill.discount_amount)}</span>
            </div>
          )}
        </div>
      </section>

      {/* Pembagian per Anggota */}
      <section className="panel">
        <div className="panel-head">
          <div>
            <h2>Pembagian per Anggota</h2>
            <p className="muted">Daftar nominal yang dibayarkan oleh masing-masing rekan patungan.</p>
          </div>
        </div>
        <ul className="list">
          {bill.members.map((member, idx) => (
            <li key={idx}>
              <div>
                <strong>{member.name}</strong>
                <small>
                  Status:{' '}
                  <span className={`badge ${member.is_paid ? 'badge-success' : 'badge-danger'}`}>
                    {member.is_paid ? '✓ Sudah Bayar' : 'Belum Bayar'}
                  </span>
                </small>
              </div>
              <strong style={{ fontSize: '1.05rem' }}>{formatRupiah(member.amount_owed)}</strong>
            </li>
          ))}
        </ul>
      </section>

      {/* Rincian Item Pesanan */}
      {bill.items.length > 0 && (
        <section className="panel">
          <div className="panel-head">
            <div>
              <h2>Daftar Item / Menu</h2>
              <p className="muted">Rincian belanja atau pesanan yang dipatungkan.</p>
            </div>
          </div>
          <ul className="list">
            {bill.items.map((item, idx) => (
              <li key={idx}>
                <div>
                  <strong>{item.name}</strong>
                  <small>
                    {item.quantity} × {formatRupiah(item.price)}
                  </small>
                </div>
                <strong>{formatRupiah(item.price * item.quantity)}</strong>
              </li>
            ))}
          </ul>
        </section>
      )}

      <footer style={{ textAlign: 'center', marginTop: '24px' }}>
        <p className="muted">
          Halaman ini bersifat hanya-lihat (*read-only*). Konfirmasi pembayaran dicatat oleh pemilik tagihan di aplikasi DOMAS.
        </p>
      </footer>
    </main>
  );
}
