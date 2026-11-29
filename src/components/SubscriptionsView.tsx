'use client';

import { useState, FormEvent } from 'react';
import { formatRupiah, formatDate } from '@/lib/format';
import { Subscription, Category } from '@/types';

interface SubscriptionsViewProps {
  subscriptions: Subscription[];
  categories: Category[];
  busy: boolean;
  onAddSubscription: (data: {
    serviceName: string;
    categoryId: number;
    amount: number;
    billingCycle: 'monthly' | 'yearly' | 'weekly';
    dueDay: number;
    nextDueDate: string;
    reminderDays: number;
  }) => Promise<void>;
  onConfirmPayment: (sub: Subscription) => Promise<void>;
  onToggleStatus: (subId: number, currentActive: boolean) => Promise<void>;
  onDeleteSubscription: (subId: number) => Promise<void>;
}

export default function SubscriptionsView({
  subscriptions,
  categories,
  busy,
  onAddSubscription,
  onConfirmPayment,
  onToggleStatus,
  onDeleteSubscription,
}: SubscriptionsViewProps) {
  const expenseCategories = categories.filter(c => c.type === 'expense');

  const [serviceName, setServiceName] = useState('');
  const [categoryId, setCategoryId] = useState(
    expenseCategories[0] ? String(expenseCategories[0].id) : ''
  );
  const [amount, setAmount] = useState('');
  const [billingCycle, setBillingCycle] = useState<'monthly' | 'yearly' | 'weekly'>('monthly');
  const [nextDueDate, setNextDueDate] = useState(() => {
    const next = new Date();
    next.setDate(next.getDate() + 7);
    return next.toISOString().slice(0, 10);
  });
  const [reminderDays, setReminderDays] = useState('3');

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    const val = Number(amount);
    if (!serviceName.trim() || !Number.isFinite(val) || val <= 0 || !categoryId) return;

    const dateObj = new Date(nextDueDate);
    const dueDay = dateObj.getDate();

    await onAddSubscription({
      serviceName: serviceName.trim(),
      categoryId: Number(categoryId),
      amount: val,
      billingCycle,
      dueDay,
      nextDueDate,
      reminderDays: Number(reminderDays) || 3,
    });

    setServiceName('');
    setAmount('');
  };

  const now = new Date();

  return (
    <div className="subscriptions-view">
      {/* Form Tambah Tagihan Rutin */}
      <section className="panel">
        <div className="panel-head">
          <div>
            <h2>Kelola Tagihan Rutin & Langganan</h2>
            <p className="muted">
              Catat tagihan berkala seperti WiFi, Uang Kos, Spotify, atau cicilan agar tidak terlewat tanggal jatuh tempo.
            </p>
          </div>
        </div>

        <form onSubmit={handleSubmit} className="form">
          <div className="grid">
            <label>
              Nama Layanan / Tagihan
              <input
                value={serviceName}
                onChange={e => setServiceName(e.target.value)}
                placeholder="misal: Uang Kos Bulanan / WiFi"
                required
              />
            </label>

            <label>
              Kategori Terkait
              <select
                value={categoryId}
                onChange={e => setCategoryId(e.target.value)}
                required
              >
                {expenseCategories.map(c => (
                  <option key={c.id} value={c.id}>
                    {c.name}
                  </option>
                ))}
              </select>
            </label>
          </div>

          <div className="grid-3">
            <label>
              Nominal (Rp)
              <input
                type="number"
                min="1000"
                step="1000"
                value={amount}
                onChange={e => setAmount(e.target.value)}
                placeholder="misal: 600000"
                required
              />
            </label>

            <label>
              Siklus Tagihan
              <select
                value={billingCycle}
                onChange={e => setBillingCycle(e.target.value as 'monthly' | 'yearly' | 'weekly')}
              >
                <option value="monthly">Bulanan</option>
                <option value="yearly">Tahunan</option>
                <option value="weekly">Mingguan</option>
              </select>
            </label>

            <label>
              Tanggal Jatuh Tempo Berikutnya
              <input
                type="date"
                value={nextDueDate}
                onChange={e => setNextDueDate(e.target.value)}
                required
              />
            </label>

            <label>
              Pengingat (H-berapa hari)
              <input
                type="number"
                min="0"
                max="14"
                value={reminderDays}
                onChange={e => setReminderDays(e.target.value)}
                required
              />
            </label>
          </div>

          <button className="primary" disabled={busy} type="submit">
            {busy ? 'Menyimpan…' : '+ Daftarkan Tagihan Rutin'}
          </button>
        </form>
      </section>

      {/* Daftar Tagihan Aktif */}
      <section className="panel">
        <div className="panel-head">
          <div>
            <h2>Daftar Tagihan & Langganan</h2>
            <p className="muted">Status pengingat jatuh tempo dan riwayat tagihan.</p>
          </div>
        </div>

        {subscriptions.length ? (
          <ul className="list">
            {subscriptions.map(sub => {
              const dueDate = new Date(sub.next_due_date);
              const diffDays = Math.ceil((dueDate.getTime() - now.getTime()) / (1000 * 60 * 60 * 24));
              const isOverdue = diffDays < 0;
              const isDueSoon = diffDays <= sub.reminder_days_before && !isOverdue;

              return (
                <li key={sub.id} style={{ opacity: sub.is_active ? 1 : 0.6 }}>
                  <div>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                      <strong>{sub.service_name}</strong>
                      {isOverdue ? (
                        <span className="badge badge-danger">Lewat Jatuh Tempo ({Math.abs(diffDays)} hari)</span>
                      ) : isDueSoon ? (
                        <span className="badge badge-warning">Jatuh Tempo {diffDays === 0 ? 'Hari Ini' : `${diffDays} hari lagi`}</span>
                      ) : (
                        <span className="badge badge-neutral">Siklus: {sub.billing_cycle}</span>
                      )}
                      {!sub.is_active && <span className="badge badge-neutral">Nonaktif</span>}
                    </div>
                    <small>
                      Jatuh tempo: <strong>{formatDate(sub.next_due_date)}</strong> · {formatRupiah(sub.amount)}
                      {sub.last_paid_at && ` · Terakhir dibayar: ${formatDate(sub.last_paid_at)}`}
                    </small>
                  </div>

                  <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                    {sub.is_active && (
                      <button
                        className="btn-secondary btn-sm"
                        disabled={busy}
                        onClick={() => {
                          if (window.confirm(`Konfirmasi pembayaran untuk "${sub.service_name}" sebesar ${formatRupiah(sub.amount)}? Pembayaran ini akan dicatat sebagai pengeluaran kas.`)) {
                            void onConfirmPayment(sub);
                          }
                        }}
                        type="button"
                      >
                        ✓ Catat Lunas
                      </button>
                    )}

                    <button
                      className="text-button btn-sm"
                      onClick={() => void onToggleStatus(sub.id, sub.is_active)}
                      type="button"
                    >
                      {sub.is_active ? 'Jeda' : 'Aktifkan'}
                    </button>

                    <button
                      className="text-button danger btn-sm"
                      onClick={() => {
                        if (window.confirm(`Hapus langganan "${sub.service_name}"?`)) {
                          void onDeleteSubscription(sub.id);
                        }
                      }}
                      type="button"
                    >
                      ✕
                    </button>
                  </div>
                </li>
              );
            })}
          </ul>
        ) : (
          <p className="muted">Belum ada tagihan rutin yang terdaftar. Tambahkan tagihan di atas.</p>
        )}
      </section>
    </div>
  );
}
