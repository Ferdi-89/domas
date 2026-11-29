'use client';

import { useMemo, useState } from 'react';
import { formatDate, formatDateShort, formatRupiah, generateWhatsAppLink } from '@/lib/format';
import type { Budget, SplitBill, Subscription, Transaction } from '@/types';
import type { TabKey } from './Sidebar';
import {
  BikeIcon,
  BookOpenIcon,
  CalendarIcon,
  EyeIcon,
  EyeOffIcon,
  HomeIcon,
  ReceiptIcon,
  TargetIcon,
  TrendingDownIcon,
  TrendingUpIcon,
  UsersIcon,
  UtensilsIcon,
  WhatsAppIcon,
  WifiIcon,
} from './icons';

interface DashboardViewProps {
  transactions: Transaction[];
  budgets: Budget[];
  subscriptions: Subscription[];
  splitBills: SplitBill[];
  userName?: string;
  onNavigate: (tab: TabKey) => void;
  onPaySubscription?: (sub: Subscription) => Promise<void>;
}

type BudgetTone = 'safe' | 'warning' | 'slate' | 'danger';

type Receivable = {
  key: string;
  name: string;
  note: string;
  amount: number;
  phone: string | null;
  guestToken: string;
  billTitle: string;
};

type SystemWarning = {
  message: string;
  target: TabKey;
};

const AVATAR_TONES = [
  { bg: '#e8f1ff', color: '#2563eb' },
  { bg: '#eef8f2', color: '#0b8a63' },
  { bg: '#fff4e6', color: '#b45309' },
  { bg: '#fdecef', color: '#be123c' },
];

const TRANSACTION_FILTERS = ['SEMUA', 'MAKAN', 'TRANSPORT', 'TAGIHAN', 'SPLIT BILL'] as const;
type TransactionFilter = (typeof TRANSACTION_FILTERS)[number];

function initials(name: string) {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return '?';
  if (parts.length === 1) return parts[0].slice(0, 1).toUpperCase();
  return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
}

function daysUntil(dateString: string, from: Date) {
  const target = new Date(`${dateString}T00:00:00`);
  const base = new Date(from.getFullYear(), from.getMonth(), from.getDate());
  return Math.round((target.getTime() - base.getTime()) / 86_400_000);
}

function budgetIcon(name: string) {
  const normalized = name.toLowerCase();
  if (normalized.includes('makan') || normalized.includes('minum')) return UtensilsIcon;
  if (normalized.includes('kos') || normalized.includes('utilitas') || normalized.includes('sewa')) return HomeIcon;
  if (normalized.includes('transport') || normalized.includes('bensin')) return BikeIcon;
  if (normalized.includes('kuliah') || normalized.includes('pendidikan') || normalized.includes('buku')) return BookOpenIcon;
  return TargetIcon;
}

function budgetTone(percentage: number): { label: string; tone: BudgetTone } {
  if (percentage >= 100) return { label: 'OVERBUDGET', tone: 'danger' };
  if (percentage >= 95) return { label: 'WASPADA', tone: 'slate' };
  if (percentage >= 80) return { label: 'WASPADA', tone: 'warning' };
  return { label: 'AMAN', tone: 'safe' };
}

function budgetStatusLabel(tone: BudgetTone) {
  if (tone === 'danger') return 'OVERBUDGET';
  if (tone === 'warning' || tone === 'slate') return 'WASPADA';
  return 'AMAN';
}

function categoryTone(name: string | undefined, type: 'income' | 'expense') {
  if (type === 'income') return 'green';
  const normalized = (name || '').toLowerCase();
  if (normalized.includes('makan') || normalized.includes('minum')) return 'green';
  if (normalized.includes('transport') || normalized.includes('bensin')) return 'blue';
  if (normalized.includes('kuliah') || normalized.includes('pendidikan') || normalized.includes('buku')) return 'red';
  if (normalized.includes('hiburan')) return 'amber';
  if (normalized.includes('kos') || normalized.includes('utilitas')) return 'slate';
  return 'slate';
}

function formatPercentInt(value: number) {
  return `${Math.round(value)}%`;
}

function formatSource(source: Transaction['source'] | undefined) {
  switch (source) {
    case 'subscription':
      return 'Langganan';
    case 'split_bill':
      return 'Split Bill';
    case 'shopping_list':
      return 'Belanja';
    case 'manual':
    default:
      return 'Manual';
  }
}

function matchesTransactionFilter(transaction: Transaction, filter: TransactionFilter) {
  if (filter === 'SEMUA') return true;

  const category = (transaction.categories?.name || '').toLowerCase();
  const source = transaction.source;

  if (filter === 'MAKAN') {
    return category.includes('makan') || category.includes('minum') || category.includes('food');
  }

  if (filter === 'TRANSPORT') {
    return category.includes('transport') || category.includes('bensin');
  }

  if (filter === 'TAGIHAN') {
    return (
      category.includes('tagihan') ||
      category.includes('langganan') ||
      source === 'subscription'
    );
  }

  if (filter === 'SPLIT BILL') {
    return source === 'split_bill' || category.includes('split');
  }

  return true;
}

export default function DashboardView({
  transactions,
  budgets,
  subscriptions,
  splitBills,
  onNavigate,
  onPaySubscription,
}: DashboardViewProps) {
  const today = useMemo(() => new Date(), []);
  const todayYear = today.getFullYear();
  const todayMonth = today.getMonth();
  const currentMonth = todayMonth + 1;
  const currentYear = todayYear;

  const [payingSubId, setPayingSubId] = useState<number | null>(null);
  const [showBalance, setShowBalance] = useState(true);
  const [transactionFilter, setTransactionFilter] = useState<TransactionFilter>('SEMUA');

  const currentMonthTransactions = useMemo(
    () =>
      transactions.filter(t => {
        const date = new Date(`${t.transaction_date}T00:00:00`);
        return date.getMonth() + 1 === currentMonth && date.getFullYear() === currentYear;
      }),
    [transactions, currentMonth, currentYear]
  );

  const totalIncome = currentMonthTransactions
    .filter(t => t.type === 'income')
    .reduce((acc, t) => acc + Number(t.amount), 0);

  const totalExpense = currentMonthTransactions
    .filter(t => t.type === 'expense')
    .reduce((acc, t) => acc + Number(t.amount), 0);

  const netBalance = transactions.reduce(
    (acc, t) => acc + (t.type === 'income' ? Number(t.amount) : -Number(t.amount)),
    0
  );

  const previousMonthIncome = useMemo(() => {
    const prev = new Date(currentYear, currentMonth - 2, 1);
    const prevMonth = prev.getMonth() + 1;
    const prevYear = prev.getFullYear();
    return transactions
      .filter(t => {
        if (t.type !== 'income') return false;
        const date = new Date(`${t.transaction_date}T00:00:00`);
        return date.getMonth() + 1 === prevMonth && date.getFullYear() === prevYear;
      })
      .reduce((acc, t) => acc + Number(t.amount), 0);
  }, [transactions, currentMonth, currentYear]);

  const incomeChangePercent =
    previousMonthIncome > 0
      ? ((totalIncome - previousMonthIncome) / previousMonthIncome) * 100
      : totalIncome > 0
        ? 100
        : 0;
  const incomeChangeLabel = `${incomeChangePercent >= 0 ? '+' : ''}${formatPercentInt(incomeChangePercent)}`;

  const currentPeriodBudgets = useMemo(
    () => budgets.filter(budget => budget.month === currentMonth && budget.year === currentYear),
    [budgets, currentMonth, currentYear]
  );

  const totalBudgetLimit = currentPeriodBudgets.reduce((acc, budget) => acc + Number(budget.limit_amount), 0);
  const totalBudgetSpent = currentPeriodBudgets.reduce((acc, budget) => acc + Number(budget.spent || 0), 0);

  const expenseBudgetLimit = currentPeriodBudgets.reduce((acc, budget) => acc + Number(budget.limit_amount), 0);
  const expenseBudgetRatio = expenseBudgetLimit > 0 ? (totalExpense / expenseBudgetLimit) * 100 : 0;
  const expenseBudgetRatioLabel = formatPercentInt(expenseBudgetRatio);

  const dueSubscriptions = useMemo(() => {
    return subscriptions
      .filter(sub => {
        if (!sub.is_active) return false;
        const diff = daysUntil(sub.next_due_date, today);
        return diff >= 0 && diff <= Number(sub.reminder_days_before ?? 3);
      })
      .sort(
        (a, b) =>
          new Date(`${a.next_due_date}T00:00:00`).getTime() -
          new Date(`${b.next_due_date}T00:00:00`).getTime()
      );
  }, [subscriptions, today]);

  const upcomingSubscriptions = useMemo(() => {
    return subscriptions
      .filter(sub => sub.is_active)
      .sort(
        (a, b) =>
          new Date(`${a.next_due_date}T00:00:00`).getTime() -
          new Date(`${b.next_due_date}T00:00:00`).getTime()
      )
      .slice(0, 2);
  }, [subscriptions]);

  const monthlySubscriptionsTotal = subscriptions
    .filter(sub => sub.is_active && sub.billing_cycle === 'monthly')
    .reduce((acc, sub) => acc + Number(sub.amount), 0);

  const receivables = useMemo<Receivable[]>(() => {
    return splitBills.flatMap(bill =>
      (bill.members ?? [])
        .filter(member => !member.is_paid)
        .map(member => ({
          key: `${bill.id}-${member.id}`,
          name: member.name,
          note: bill.title,
          amount: Number(member.amount_owed),
          phone: member.phone_number,
          guestToken: bill.guest_token,
          billTitle: bill.title,
        }))
    );
  }, [splitBills]);

  const totalReceivables = receivables.reduce((acc, item) => acc + item.amount, 0);

  const filteredAll = useMemo(() => {
    return transactions.filter(transaction => matchesTransactionFilter(transaction, transactionFilter));
  }, [transactions, transactionFilter]);

  const filteredRecentTransactions = useMemo(() => filteredAll.slice(0, 5), [filteredAll]);
  const totalEntri = filteredAll.length;

  const systemWarning = useMemo<SystemWarning | null>(() => {
    const budgetWarning = currentPeriodBudgets.find(budget => {
      const limit = Number(budget.limit_amount);
      const spent = Number(budget.spent || 0);
      const percentage = budget.percentage ?? (limit > 0 ? (spent / limit) * 100 : 0);
      return percentage >= 80;
    });

    if (budgetWarning) {
      const limit = Number(budgetWarning.limit_amount);
      const spent = Number(budgetWarning.spent || 0);
      const percentage = Math.round(budgetWarning.percentage ?? (limit > 0 ? (spent / limit) * 100 : 0));
      return {
        message: `Budget ${budgetWarning.categories?.name || 'kategori'} sudah ${percentage}% terpakai.`,
        target: 'budgets',
      };
    }

    const dueSubscription = subscriptions.find(sub => {
      if (!sub.is_active) return false;
      const diff = daysUntil(sub.next_due_date, today);
      return diff >= 0 && diff <= Number(sub.reminder_days_before ?? 3);
    });

    if (dueSubscription) {
      const diff = daysUntil(dueSubscription.next_due_date, today);
      return {
        message: `Tagihan ${dueSubscription.service_name} jatuh tempo ${
          diff === 0 ? 'hari ini' : `H-${diff}`
        } (${formatRupiah(Number(dueSubscription.amount))}).`,
        target: 'subscriptions',
      };
    }

    return null;
  }, [currentPeriodBudgets, subscriptions, today]);

  async function handlePaySubscription(sub: Subscription) {
    if (!onPaySubscription) return;
    setPayingSubId(sub.id);
    try {
      await onPaySubscription(sub);
    } finally {
      setPayingSubId(null);
    }
  }

  function openWhatsApp(item: Receivable) {
    const guestLink = `${window.location.origin}/guest/bill/${item.guestToken}`;

    const message =
      `Halo ${item.name}, ini rincian patungan untuk *"${item.billTitle}"*:\n\n` +
      `Total bagian kamu: *${formatRupiah(item.amount)}*\n\n` +
      `Rincian lengkap bisa dicek di tautan berikut:\n${guestLink}\n\n` +
      `Terima kasih ya! 😊`;

    const url = item.phone
      ? generateWhatsAppLink(item.phone, item.name, item.billTitle, item.amount, guestLink)
      : `https://wa.me/?text=${encodeURIComponent(message)}`;

    window.open(url, '_blank', 'noopener,noreferrer');
  }

  return (
    <div className="dashboard ledger-dashboard flex-1 flex flex-col h-full min-h-0 overflow-hidden gap-5">
      <main className="flex-1 flex flex-col h-full min-h-0 overflow-y-auto gap-5">
      <section className="system-banner bg-amber-50/70" role="status">
        <span className="system-banner-icon" aria-hidden="true">!</span>
        <div>
          <strong>PERINGATAN SISTEM:</strong>
          <p>
            {systemWarning
              ? systemWarning.message
              : 'Tidak ada peringatan. Semua anggaran dan tagihan dalam kondisi normal.'}
          </p>
        </div>
        <button
          type="button"
          className="system-banner-action"
          onClick={() => onNavigate(systemWarning?.target ?? 'dashboard')}
        >
          LIHAT DETAIL -&gt;
        </button>
      </section>

      <section className="summary-grid ledger-metrics items-stretch" aria-label="Ringkasan keuangan">
        <article className="metric-card ledger-metric flex flex-col justify-between border border-zinc-900">
          <div className="summary-top min-h-[32px] flex items-center justify-between">
            <div className="summary-label">SALDO KAS (AKTIF)</div>
            <button
              type="button"
              className="eye-toggle"
              onClick={() => setShowBalance(previous => !previous)}
              aria-label={showBalance ? 'Sembunyikan saldo' : 'Tampilkan saldo'}
              title={showBalance ? 'Sembunyikan saldo' : 'Tampilkan saldo'}
            >
              {showBalance ? <EyeIcon size={15} /> : <EyeOffIcon size={15} />}
            </button>
          </div>
          <div className="summary-value my-auto">
            {showBalance ? formatRupiah(netBalance) : '••••••'}
          </div>
          <div className="summary-foot">
            <span className="ledger-status">
              <span className="ledger-square green" aria-hidden="true">■</span>
              NORMAL
            </span>
            <span>0 Rekening Terkoneksi</span>
          </div>
        </article>

        <article className="metric-card ledger-metric flex flex-col justify-between border border-zinc-900">
          <div className="summary-top min-h-[32px] flex items-center justify-between">
            <div className="summary-label">PEMASUKAN BULAN INI</div>
            <span className="summary-icon green">
              <TrendingUpIcon size={15} />
            </span>
          </div>
          <div className="summary-value income my-auto">+{formatRupiah(totalIncome)}</div>
          <div className="summary-foot">
            <span className="ledger-status green">[{incomeChangeLabel}]</span>
            <span>Dari kiriman ortu &amp; freelance</span>
          </div>
        </article>

        <article className="metric-card ledger-metric flex flex-col justify-between border border-zinc-900">
          <div className="summary-top min-h-[32px] flex items-center justify-between">
            <div className="summary-label">PENGELUARAN BULAN INI</div>
            <span className="summary-icon red">
              <TrendingDownIcon size={15} />
            </span>
          </div>
          <div className="summary-value expense my-auto">-{formatRupiah(totalExpense)}</div>
          <div className="summary-foot">
            <span className="ledger-status red">[{expenseBudgetRatioLabel}]</span>
            <span>{expenseBudgetRatioLabel} dari batas pagu bulanan</span>
          </div>
        </article>

        <article className="metric-card ledger-metric relative flex flex-col justify-between border border-zinc-900">
          <div className="summary-top min-h-[32px] flex items-center justify-between">
            <div className="summary-label">PIUTANG PATUNGAN</div>
            <span className="summary-icon">
              <UsersIcon size={15} />
            </span>
          </div>
          <div className="summary-value my-auto">{formatRupiah(totalReceivables)}</div>
          <div className="min-h-[44px] flex items-end justify-between w-full">
            <div className="flex flex-col items-start gap-1">
              <span className={`status-chip ${totalReceivables > 0 ? 'warning' : 'safe'}`}>
                {totalReceivables > 0 ? 'PENDING' : 'LUNAS'}
              </span>
              <span className="summary-foot-text">{receivables.length} tagihan belum lunas</span>
            </div>
            <div className="flex flex-col items-end gap-1">
              <button type="button" className="link-arrow" onClick={() => onNavigate('split_bill')}>
                Tagih -&gt;
              </button>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src="/screen.png" alt="Mascot" className="w-11 h-7 object-contain" />
            </div>
          </div>
        </article>
      </section>

      <div className="dashboard-grid ledger-grid gap-5">
        <div className="dashboard-column ledger-main">
          <section className="card table-card border border-zinc-900">
            <div className="card-header">
              <div className="card-title">TRANSAKSI TERBARU</div>
              <span className="entry-count">{totalEntri} TOTAL ENTRI</span>
              <button type="button" className="link-arrow" onClick={() => onNavigate('transactions')}>
                LIHAT SEMUA TRANSAKSI [T] -&gt;
              </button>
            </div>

            <div className="filter-tabs" role="tablist" aria-label="FILTER KELOMPOK">
              <span className="filter-label">FILTER KELOMPOK</span>
              {TRANSACTION_FILTERS.map(filter => (
                <button
                  key={filter}
                  type="button"
                  role="tab"
                  aria-selected={transactionFilter === filter}
                  className={`filter-tab ${transactionFilter === filter ? 'active' : ''}`}
                  onClick={() => setTransactionFilter(filter)}
                >
                  {filter}
                </button>
              ))}
            </div>

            <div className="table-wrap">
              <table className="tx-table">
                <thead>
                  <tr>
                    <th>TANGGAL</th>
                    <th>KATEGORI</th>
                    <th>DESKRIPSI TRANSAKSI</th>
                    <th>METODE / AKUN</th>
                    <th>NOMINAL</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredRecentTransactions.map(transaction => {
                    const categoryName = transaction.categories?.name || 'Lainnya';
                    const tone = categoryTone(categoryName, transaction.type);
                    const isIncome = transaction.type === 'income';

                    return (
                      <tr key={transaction.id}>
                        <td className="tx-date" data-label="Tanggal">
                          {formatDate(transaction.transaction_date)}
                        </td>
                        <td data-label="Kategori">
                          <span className={`tx-category ${tone}`}>{categoryName}</span>
                        </td>
                        <td className="tx-note" data-label="Deskripsi">
                          {transaction.description || 'Tanpa catatan'}
                        </td>
                        <td className="tx-method" data-label="Metode / Akun">
                          {formatSource(transaction.source)}
                        </td>
                        <td className={`tx-amount ${isIncome ? 'income' : ''}`} data-label="Nominal">
                          {isIncome ? '+' : '-'}
                          {formatRupiah(Number(transaction.amount))}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            {filteredRecentTransactions.length === 0 && (
              <div className="empty-state">
                <ReceiptIcon size={22} />
                <span>Belum ada transaksi untuk filter ini.</span>
              </div>
            )}
          </section>
        </div>

        <div className="dashboard-column ledger-side flex flex-col gap-5">
          <section className="card budget-card border border-zinc-900">
            <div className="card-header budget-header">
              <div className="card-title">
                <TargetIcon size={14} />
                RINGKASAN BUDGET
              </div>
              <button type="button" className="link-arrow" onClick={() => onNavigate('budgets')}>
                Kelola -&gt;
              </button>
            </div>

            <div className="card-body budget-list">
              {currentPeriodBudgets.length > 0 ? (
                currentPeriodBudgets.map(budget => {
                  const limit = Number(budget.limit_amount);
                  const spent = Number(budget.spent || 0);
                  const rawPercentage = budget.percentage ?? (limit > 0 ? (spent / limit) * 100 : 0);
                  const percentage = Math.floor(rawPercentage);
                  const remaining = Math.max(0, limit - spent);
                  const over = Math.max(0, spent - limit);
                  const { tone } = budgetTone(rawPercentage);
                  const Icon = budgetIcon(budget.categories?.name || '');
                  const statusLabel = budgetStatusLabel(tone);

                  return (
                    <div className="budget-item" key={budget.id}>
                      <div className="budget-item-top">
                        <div className="budget-name">
                          <Icon size={13} />
                          <span>{budget.categories?.name || 'Kategori'}</span>
                        </div>
                        <div className="budget-status">
                          <span className={`status-chip ${tone}`}>{statusLabel}</span>
                        </div>
                      </div>

                      <div className="budget-bar">
                        <div
                          className={`budget-fill ${tone}`}
                          style={{ width: `${Math.min(100, rawPercentage)}%` }}
                        />
                      </div>

                      <div className="budget-meta">
                        <span>
                          Terpakai <strong>{formatRupiah(spent)}</strong>
                          {tone === 'danger' && over > 0 && (
                            <span className="budget-over"> (+{formatRupiah(over)})</span>
                          )}
                        </span>
                        <span>
                          Plafon <strong>{formatRupiah(limit)}</strong>
                        </span>
                      </div>

                      <div className="budget-meta">
                        <span>{percentage}% dari pagu</span>
                        <span>Sisa {formatRupiah(remaining)}</span>
                      </div>
                    </div>
                  );
                })
              ) : (
                <div className="empty-state">
                  <TargetIcon size={22} />
                  <span>Belum ada budget untuk bulan ini.</span>
                  <button
                    type="button"
                    className="primary btn-sm btn-atur-budget"
                    onClick={() => onNavigate('budgets')}
                  >
                    + Atur Budget
                  </button>
                </div>
              )}

              <div className="budget-total ledger-total">
                <div className="budget-total-row">
                  <strong>Pagu Keseluruhan</strong>
                  <span>
                    {formatRupiah(totalBudgetSpent)} / {formatRupiah(totalBudgetLimit)}
                  </span>
                </div>
              </div>
            </div>
          </section>

          <section className="card side-card border border-zinc-900">
            <div className="card-header">
              <div className="card-title">
                <CalendarIcon size={14} />
                TAGIHAN BERKALA
              </div>
              <span className="entry-count">{dueSubscriptions.length} JATUH TEMPO</span>
            </div>

            <div className="card-body">
              {upcomingSubscriptions.length > 0 ? (
                <div className="bill-list">
                  {upcomingSubscriptions.map(sub => {
                    const diff = daysUntil(sub.next_due_date, today);
                    const dueText =
                      diff < 0
                        ? `TERLAMBAT ${Math.abs(diff)} HARI`
                        : diff === 0
                          ? 'JATUH TEMPO HARI INI'
                          : `JATUH TEMPO H-${diff}`;
                    const BillIcon = sub.service_name.toLowerCase().includes('wifi') ? WifiIcon : ReceiptIcon;

                    return (
                      <div className="bill-item" key={sub.id}>
                        <span className="bill-icon">
                          <BillIcon size={15} />
                        </span>
                        <div className="bill-main">
                          <div className="bill-name">{sub.service_name}</div>
                          <div className="bill-meta">
                            {dueText} · {formatDateShort(sub.next_due_date)}
                          </div>
                          <div className="bill-bottom">
                            <span className="bill-amount">{formatRupiah(Number(sub.amount))}</span>
                            <button
                              type="button"
                              className="btn-pay"
                              onClick={() => void handlePaySubscription(sub)}
                              disabled={payingSubId === sub.id}
                            >
                              {payingSubId === sub.id ? 'MEMPROSES…' : 'BAYAR'}
                            </button>
                          </div>
                        </div>
                        <span className="due-badge">H-{sub.reminder_days_before}</span>
                      </div>
                    );
                  })}
                </div>
              ) : (
                <div className="empty-state">
                  <CalendarIcon size={22} />
                  <span>Tidak ada tagihan mendatang.</span>
                </div>
              )}

              <div className="bill-total ledger-total">
                <strong>TOTAL TAGIHAN BULANAN</strong>
                <span>{formatRupiah(monthlySubscriptionsTotal)}</span>
              </div>
            </div>
          </section>

          {receivables.length > 0 && (
            <section className="card side-card receivables-card border border-zinc-900">
              <div className="card-header">
                <div className="card-title">
                  <UsersIcon size={14} />
                  PIUTANG PATUNGAN
                </div>
                <span className="receivable-total">PENDING {formatRupiah(totalReceivables)}</span>
              </div>
              <div className="card-body">
                <div className="receivable-list">
                  {receivables.slice(0, 3).map((item, index) => {
                    const tone = AVATAR_TONES[index % AVATAR_TONES.length];
                    return (
                      <div className="receivable-item" key={item.key}>
                        <span className="receivable-avatar" style={{ background: tone.bg, color: tone.color }}>
                          {initials(item.name)}
                        </span>
                        <div className="receivable-main">
                          <div className="receivable-name">
                            {item.name} <span className="receivable-sep">·</span>{' '}
                            <span className="receivable-note">{item.note}</span>
                          </div>
                          <div className="receivable-amount">{formatRupiah(item.amount)}</div>
                        </div>
                        <button
                          type="button"
                          className="btn-wa-outline"
                          onClick={() => openWhatsApp(item)}
                          title={`Tagih ${item.name} via WhatsApp`}
                        >
                          <WhatsAppIcon size={10} />
                          TAGIH
                        </button>
                      </div>
                    );
                  })}
                </div>
              </div>
            </section>
          )}
        </div>
      </div>
      </main>

      <footer className="h-16 px-6 border-t border-zinc-200 bg-white flex items-center justify-between w-full font-mono font-normal text-xs text-zinc-600 shrink-0">
        <span className="font-mono font-normal text-xs">
          MENAMPILKAN {filteredRecentTransactions.length} DARI {totalEntri} BARIS
        </span>
        <span className="font-mono font-normal text-xs">
          • DEBIT:{' '}
          <span className="text-red-600 font-mono font-normal text-xs">
            -{formatRupiah(totalExpense)}
          </span>
        </span>
        <span className="font-mono font-normal text-xs">
          • KREDIT:{' '}
          <span className="text-emerald-600 font-mono font-normal text-xs">
            +{formatRupiah(totalIncome)}
          </span>
        </span>
        <div className="flex items-center gap-2">
          <span className="border border-zinc-300 px-2 py-1 font-mono font-normal text-xs text-zinc-700">
            J / K
          </span>
          <span className="font-mono font-normal text-xs text-zinc-600">Navigasi Entri</span>
        </div>
      </footer>
    </div>
  );
}
