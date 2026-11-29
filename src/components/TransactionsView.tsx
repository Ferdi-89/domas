'use client';

import { useState, useMemo, FormEvent } from 'react';
import { formatRupiah, formatDate } from '@/lib/format';
import { getBudgetAlertLevel } from '@/lib/calculations';
import { Transaction, Category, Budget } from '@/types';

interface TransactionsViewProps {
  categories: Category[];
  transactions: Transaction[];
  budgets: Budget[];
  busy: boolean;
  onAddTransaction: (data: {
    type: 'income' | 'expense';
    categoryId: number;
    amount: number;
    date: string;
    description: string;
  }) => Promise<void>;
  onDeleteTransaction: (id: number) => Promise<void>;
  onRefresh: () => Promise<void>;
}

export default function TransactionsView({
  categories,
  transactions,
  budgets,
  busy,
  onAddTransaction,
  onDeleteTransaction,
  onRefresh,
}: TransactionsViewProps) {
  const [type, setType] = useState<'income' | 'expense'>('expense');
  const [categoryId, setCategoryId] = useState('');
  const [amount, setAmount] = useState('');
  const [date, setDate] = useState(new Date().toISOString().slice(0, 10));
  const [description, setDescription] = useState('');

  // Filter state
  const [filterType, setFilterType] = useState<'all' | 'income' | 'expense'>('all');
  const [filterCategory, setFilterCategory] = useState<string>('all');

  // Categories matching current selected type
  const availableCategories = useMemo(() => {
    return categories.filter(c => c.type === type);
  }, [categories, type]);

  // Set initial category when type changes
  const activeCategoryId = categoryId || (availableCategories[0] ? String(availableCategories[0].id) : '');

  // Live Budget Evaluation for the current form inputs
  const liveBudgetAlert = useMemo(() => {
    if (type !== 'expense' || !activeCategoryId || !amount) return null;
    const catIdNum = Number(activeCategoryId);
    const budget = budgets.find(b => b.category_id === catIdNum);
    if (!budget) return null;

    const inputVal = Number(amount) || 0;
    const currentSpent = budget.spent || 0;
    const projectedSpent = currentSpent + inputVal;
    const projectedPercentage = (projectedSpent / budget.limit_amount) * 100;

    const currentAlert = getBudgetAlertLevel(budget.percentage || 0);
    const projectedAlert = getBudgetAlertLevel(projectedPercentage);

    return {
      budget,
      projectedSpent,
      projectedPercentage,
      currentAlert,
      projectedAlert,
      isOver: projectedPercentage >= 100,
      isNearLimit: projectedPercentage >= 80 && projectedPercentage < 100,
    };
  }, [type, activeCategoryId, amount, budgets]);

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    const value = Number(amount);
    if (!Number.isFinite(value) || value <= 0) return;

    await onAddTransaction({
      type,
      categoryId: Number(activeCategoryId),
      amount: value,
      date,
      description: description.trim(),
    });

    setAmount('');
    setDescription('');
  };

  const filteredTransactions = useMemo(() => {
    return transactions.filter(t => {
      if (filterType !== 'all' && t.type !== filterType) return false;
      if (filterCategory !== 'all' && String(t.category_id) !== filterCategory) return false;
      return true;
    });
  }, [transactions, filterType, filterCategory]);

  return (
    <div className="transactions-view">
      {/* Form Transaksi Baru */}
      <section className="panel">
        <div className="panel-head">
          <div>
            <h2>Catat Transaksi</h2>
            <p className="muted">Masukkan mutasi arus kas pemasukan atau pengeluaran Anda.</p>
          </div>
        </div>

        <form onSubmit={handleSubmit} className="form">
          <div className="grid">
            <label>
              Jenis
              <select
                value={type}
                onChange={e => {
                  const newType = e.target.value as 'income' | 'expense';
                  setType(newType);
                  const first = categories.find(c => c.type === newType);
                  setCategoryId(first ? String(first.id) : '');
                }}
              >
                <option value="expense">Pengeluaran</option>
                <option value="income">Pemasukan</option>
              </select>
            </label>

            <label>
              Kategori
              <select
                value={activeCategoryId}
                onChange={e => setCategoryId(e.target.value)}
                required
              >
                {availableCategories.map(c => (
                  <option key={c.id} value={c.id}>
                    {c.name}
                  </option>
                ))}
              </select>
            </label>
          </div>

          <div className="grid">
            <label>
              Nominal (Rp)
              <input
                type="number"
                min="1"
                step="1"
                inputMode="numeric"
                value={amount}
                onChange={e => setAmount(e.target.value)}
                placeholder="misal: 25000"
                required
              />
            </label>

            <label>
              Tanggal
              <input
                type="date"
                value={date}
                onChange={e => setDate(e.target.value)}
                required
              />
            </label>
          </div>

          <label>
            Catatan / Deskripsi (opsional)
            <input
              value={description}
              onChange={e => setDescription(e.target.value)}
              placeholder="misal: Beli makan siang nasi padang"
              maxLength={200}
            />
          </label>

          {/* Live Alert Peringatan Budget */}
          {liveBudgetAlert && (liveBudgetAlert.isNearLimit || liveBudgetAlert.isOver) && (
            <div className={`notice ${liveBudgetAlert.isOver ? 'error' : 'warning'}`}>
              <div>
                <strong>
                  {liveBudgetAlert.isOver ? '🚨 Perhatian: Overbudget!' : '⚠️ Perhatian: Mendekati Limit!'}
                </strong>
                <div>
                  Dengan transaksi ini, pengeluaran kategori{' '}
                  <strong>{liveBudgetAlert.budget.categories?.name}</strong> akan mencapai{' '}
                  <strong>{Math.round(liveBudgetAlert.projectedPercentage)}%</strong> dari limit ({formatRupiah(liveBudgetAlert.projectedSpent)} / {formatRupiah(liveBudgetAlert.budget.limit_amount)}).
                </div>
              </div>
            </div>
          )}

          <button className="primary" disabled={busy} type="submit">
            {busy ? 'Menyimpan…' : 'Simpan Transaksi'}
          </button>
        </form>
      </section>

      {/* Riwayat Transaksi */}
      <section className="panel">
        <div className="panel-head">
          <div>
            <h2>Riwayat Transaksi</h2>
            <p className="muted">Total {filteredTransactions.length} transaksi ditampilkan.</p>
          </div>
          <button className="text-button" onClick={() => void onRefresh()} type="button">
            ↻ Segarkan
          </button>
        </div>

        {/* Filter Bar */}
        <div className="grid" style={{ marginBottom: '16px' }}>
          <label>
            Filter Jenis
            <select
              value={filterType}
              onChange={e => setFilterType(e.target.value as 'all' | 'income' | 'expense')}
            >
              <option value="all">Semua Jenis</option>
              <option value="expense">Hanya Pengeluaran</option>
              <option value="income">Hanya Pemasukan</option>
            </select>
          </label>

          <label>
            Filter Kategori
            <select
              value={filterCategory}
              onChange={e => setFilterCategory(e.target.value)}
            >
              <option value="all">Semua Kategori</option>
              {categories.map(c => (
                <option key={c.id} value={String(c.id)}>
                  {c.name} ({c.type === 'income' ? 'Masuk' : 'Keluar'})
                </option>
              ))}
            </select>
          </label>
        </div>

        {filteredTransactions.length ? (
          <ul className="list">
            {filteredTransactions.map(t => (
              <li key={t.id}>
                <div>
                  <strong>{t.description || t.categories?.name || 'Transaksi'}</strong>
                  <small>
                    {t.categories?.name} · {formatDate(t.transaction_date)}{' '}
                    {t.source !== 'manual' && (
                      <span className="badge badge-neutral" style={{ marginLeft: '6px' }}>
                        {t.source === 'split_bill'
                          ? 'Split Bill'
                          : t.source === 'shopping_list'
                          ? 'Belanja'
                          : 'Langganan'}
                      </span>
                    )}
                  </small>
                </div>
                <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
                  <strong className={t.type}>
                    {t.type === 'income' ? '+' : '−'} {formatRupiah(Number(t.amount))}
                  </strong>
                  <button
                    className="text-button danger btn-sm"
                    title="Hapus transaksi"
                    onClick={() => {
                      if (window.confirm('Hapus transaksi ini dari catatan?')) {
                        void onDeleteTransaction(t.id);
                      }
                    }}
                  >
                    ✕
                  </button>
                </div>
              </li>
            ))}
          </ul>
        ) : (
          <p className="muted">Tidak ada transaksi yang cocok dengan filter.</p>
        )}
      </section>
    </div>
  );
}
