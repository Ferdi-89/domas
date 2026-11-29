'use client';

import { useState, FormEvent } from 'react';
import { formatRupiah } from '@/lib/format';
import { getBudgetAlertLevel } from '@/lib/calculations';
import { Budget, Category } from '@/types';
import type { TabKey } from './Sidebar';

interface BudgetsViewProps {
  budgets: Budget[];
  categories: Category[];
  busy: boolean;
  onSetBudget: (categoryId: number, limitAmount: number) => Promise<void>;
  onDeleteBudget: (budgetId: number) => Promise<void>;
  onNavigate?: (tab: TabKey) => void;
}

export default function BudgetsView({
  budgets,
  categories,
  busy,
  onSetBudget,
  onDeleteBudget,
  onNavigate,
}: BudgetsViewProps) {
  const expenseCategories = categories.filter(c => c.type === 'expense');

  const [selectedCategory, setSelectedCategory] = useState<string>(
    expenseCategories[0] ? String(expenseCategories[0].id) : ''
  );
  const [limitInput, setLimitInput] = useState('');

  const now = new Date();
  const monthName = now.toLocaleDateString('id-ID', { month: 'long', year: 'numeric' });

  // Totals
  const totalLimit = budgets.reduce((acc, b) => acc + Number(b.limit_amount), 0);
  const totalSpent = budgets.reduce((acc, b) => acc + Number(b.spent || 0), 0);
  const overallPercentage = totalLimit > 0 ? (totalSpent / totalLimit) * 100 : 0;
  const overallAlert = getBudgetAlertLevel(overallPercentage);

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    const limit = Number(limitInput);
    if (!Number.isFinite(limit) || limit <= 0 || !selectedCategory) return;

    await onSetBudget(Number(selectedCategory), limit);
    setLimitInput('');
  };

  const handleEdit = (budget: Budget) => {
    setSelectedCategory(String(budget.category_id));
    setLimitInput(String(budget.limit_amount));
  };

  return (
    <div className="budgets-view">
      {/* Overview Kartu Anggaran */}
      <div className="stat-grid">
        <div className="stat-card">
          <div className="label">Total Plafon Anggaran ({monthName})</div>
          <div className="value">{formatRupiah(totalLimit)}</div>
        </div>
        <div className="stat-card">
          <div className="label">Total Terpakai</div>
          <div className={`value ${overallAlert.level === 'danger' ? 'expense' : ''}`}>
            {formatRupiah(totalSpent)}
          </div>
        </div>
        <div className="stat-card">
          <div className="label">Sisa Anggaran Tersedia</div>
          <div className="value income">
            {formatRupiah(Math.max(0, totalLimit - totalSpent))}
          </div>
        </div>
      </div>

      {/* Form Buat / Ubah Budget */}
      <section className="panel">
        <div className="panel-head">
          <div>
            <h2>Atur Batas Anggaran Kategori</h2>
            <p className="muted">Tentukan batas maksimal belanja untuk periode {monthName}.</p>
          </div>
        </div>

        <form onSubmit={handleSubmit} className="form">
          <div className="grid">
            <label>
              Pilih Kategori Pengeluaran
              <select
                value={selectedCategory}
                onChange={e => setSelectedCategory(e.target.value)}
                required
              >
                {expenseCategories.map(c => (
                  <option key={c.id} value={c.id}>
                    {c.name}
                  </option>
                ))}
              </select>
            </label>

            <label>
              Batas Maksimal / Limit (Rp)
              <input
                type="number"
                min="1000"
                step="1000"
                inputMode="numeric"
                value={limitInput}
                onChange={e => setLimitInput(e.target.value)}
                placeholder="misal: 500000"
                required
              />
            </label>
          </div>

          <button className="primary" disabled={busy} type="submit">
            {busy ? 'Menyimpan…' : 'Simpan Batas Anggaran'}
          </button>
        </form>
      </section>

      {/* Daftar Budget Kategori */}
      <section className="panel">
        <div className="panel-head">
          <div>
            <h2>Daftar Anggaran Kategori ({monthName})</h2>
            <p className="muted">Pantau penggunaan pengeluaran secara visual terhadap batas anggaran.</p>
          </div>
          {onNavigate && (
            <button className="link-arrow" type="button" onClick={() => onNavigate('shopping')}>
              Daftar Belanja →
            </button>
          )}
        </div>

        {budgets.length ? (
          <div style={{ display: 'grid', gap: '16px' }}>
            {budgets.map(budget => {
              const spent = Number(budget.spent || 0);
              const limit = Number(budget.limit_amount);
              const pct = Math.round(budget.percentage || 0);
              const alert = getBudgetAlertLevel(pct);

              return (
                <div key={budget.id} className="item-card">
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                    <div>
                      <strong>{budget.categories?.name}</strong>
                      <span className={`badge ${alert.badgeClass}`} style={{ marginLeft: '8px' }}>
                        {alert.label} ({pct}%)
                      </span>
                    </div>
                    <div style={{ display: 'flex', gap: '6px' }}>
                      <button
                        className="text-button btn-sm"
                        onClick={() => handleEdit(budget)}
                        type="button"
                      >
                        Ubah
                      </button>
                      <button
                        className="text-button danger btn-sm"
                        onClick={() => {
                          if (window.confirm(`Hapus anggaran untuk ${budget.categories?.name}?`)) {
                            void onDeleteBudget(budget.id);
                          }
                        }}
                        type="button"
                      >
                        Hapus
                      </button>
                    </div>
                  </div>

                  {/* Progress Bar */}
                  <div className="progress-container">
                    <div
                      className={`progress-fill ${alert.level}`}
                      style={{ width: `${Math.min(100, pct)}%` }}
                    />
                  </div>

                  <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: '0.86rem', color: 'var(--muted)' }}>
                    <span>Terpakai: <strong>{formatRupiah(spent)}</strong></span>
                    <span>Limit: <strong>{formatRupiah(limit)}</strong></span>
                  </div>
                </div>
              );
            })}
          </div>
        ) : (
          <p className="muted">
            Belum ada batas anggaran yang diatur untuk bulan ini. Buat batas anggaran di atas agar Anda mendapatkan peringatan ketika belanja mendekati limit.
          </p>
        )}
      </section>
    </div>
  );
}
