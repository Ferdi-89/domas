'use client';

import { useMemo } from 'react';
import { formatRupiah } from '@/lib/format';
import type { Transaction } from '@/types';
import type { TabKey } from './Sidebar';
import {
  BarChartIcon,
  PieChartIcon,
  PlusIcon,
  TrendingDownIcon,
  TrendingUpIcon,
  WalletIcon,
} from './icons';

interface AnalyticsViewProps {
  transactions: Transaction[];
  onNavigate: (tab: TabKey) => void;
}

type BreakdownItem = {
  name: string;
  amount: number;
  percentage: number;
};

const BAR_TONES = ['safe', 'slate', 'warning', 'danger'];

export default function AnalyticsView({
  transactions,
  onNavigate,
}: AnalyticsViewProps) {
  const now = new Date();
  const nowYear = now.getFullYear();
  const nowMonth = now.getMonth();
  const currentMonth = nowMonth + 1;
  const currentYear = nowYear;

  const currentMonthTransactions = useMemo(
    () =>
      transactions.filter(transaction => {
        const date = new Date(`${transaction.transaction_date}T00:00:00`);
        return date.getMonth() + 1 === currentMonth && date.getFullYear() === currentYear;
      }),
    [transactions, currentMonth, currentYear]
  );

  const totalIncome = currentMonthTransactions
    .filter(transaction => transaction.type === 'income')
    .reduce((acc, transaction) => acc + Number(transaction.amount), 0);

  const totalExpense = currentMonthTransactions
    .filter(transaction => transaction.type === 'expense')
    .reduce((acc, transaction) => acc + Number(transaction.amount), 0);

  const savingsRate = totalIncome > 0 ? ((totalIncome - totalExpense) / totalIncome) * 100 : 0;

  const series = useMemo(() => {
    return Array.from({ length: 6 }, (_, index) => {
      const date = new Date(nowYear, nowMonth - (5 - index), 1);
      const month = date.getMonth() + 1;
      const year = date.getFullYear();
      const monthTransactions = transactions.filter(transaction => {
        const transactionDate = new Date(`${transaction.transaction_date}T00:00:00`);
        return (
          transactionDate.getMonth() + 1 === month &&
          transactionDate.getFullYear() === year
        );
      });

      return {
        label: date.toLocaleDateString('id-ID', { month: 'short' }),
        income: monthTransactions
          .filter(transaction => transaction.type === 'income')
          .reduce((acc, transaction) => acc + Number(transaction.amount), 0),
        expense: monthTransactions
          .filter(transaction => transaction.type === 'expense')
          .reduce((acc, transaction) => acc + Number(transaction.amount), 0),
      };
    });
  }, [transactions, nowYear, nowMonth]);

  const maxValue = Math.max(1, ...series.flatMap(item => [item.income, item.expense]));

  const breakdown = useMemo<BreakdownItem[]>(() => {
    const grouped = new Map<string, number>();
    currentMonthTransactions
      .filter(transaction => transaction.type === 'expense')
      .forEach(transaction => {
        const name = transaction.categories?.name || 'Lainnya';
        grouped.set(name, (grouped.get(name) || 0) + Number(transaction.amount));
      });

    const total = Array.from(grouped.values()).reduce((acc, value) => acc + value, 0);
    return Array.from(grouped.entries())
      .map(([name, amount]) => ({
        name,
        amount,
        percentage: total > 0 ? (amount / total) * 100 : 0,
      }))
      .sort((a, b) => b.amount - a.amount)
      .slice(0, 6);
  }, [currentMonthTransactions]);

  return (
    <div className="analytics-view">
      <section className="dashboard-hero">
        <div>
          <div className="hero-title-row">
            <h1 className="hero-title">Laporan Analitik</h1>
            <span className="semester-pill">6 Bulan Terakhir</span>
          </div>
          <p className="hero-sub">
            Lihat pola pemasukan, pengeluaran, dan kategori yang paling banyak menguras kantongmu.
          </p>
        </div>
        <button
          type="button"
          className="hero-cta"
          onClick={() => onNavigate('transactions')}
        >
          <PlusIcon size={15} />
          Catat Transaksi
        </button>
      </section>

      <section className="summary-grid" aria-label="Ringkasan analitik">
        <article className="metric-card">
          <div className="summary-top">
            <div className="summary-label">Total Pemasukan</div>
            <span className="summary-icon green">
              <TrendingUpIcon size={15} />
            </span>
          </div>
          <div className="summary-value income">{formatRupiah(totalIncome)}</div>
          <div className="summary-foot">
            <span>Bulan berjalan</span>
          </div>
        </article>

        <article className="metric-card">
          <div className="summary-top">
            <div className="summary-label">Total Pengeluaran</div>
            <span className="summary-icon red">
              <TrendingDownIcon size={15} />
            </span>
          </div>
          <div className="summary-value">{formatRupiah(totalExpense)}</div>
          <div className="summary-foot">
            <span>Bulan berjalan</span>
          </div>
        </article>

        <article className="metric-card">
          <div className="summary-top">
            <div className="summary-label">Rasio Tabungan</div>
            <span className="summary-icon">
              <WalletIcon size={15} />
            </span>
          </div>
          <div className="summary-value">
            {savingsRate.toLocaleString('id-ID', {
              maximumFractionDigits: 1,
              minimumFractionDigits: 1,
            })}
            %
          </div>
          <div className="summary-foot">
            <span>Dari total pemasukan</span>
          </div>
        </article>
      </section>

      <section className="card chart-card">
        <div className="card-header">
          <div className="card-title">
            <BarChartIcon size={14} />
            Arus Kas 6 Bulan Terakhir
          </div>
          <div className="chart-legend">
            <span className="legend-item">
              <span className="legend-dot income" />
              Pemasukan
            </span>
            <span className="legend-item">
              <span className="legend-dot expense" />
              Pengeluaran
            </span>
          </div>
        </div>

        <div className="chart-area">
          <div className="chart-bars">
            {series.map(item => (
              <div className="chart-group" key={item.label}>
                <div className="chart-bars-pair">
                  <div
                    className="chart-bar income"
                    style={{ height: `${Math.max(2, (item.income / maxValue) * 100)}%` }}
                    title={`Pemasukan ${item.label}: ${formatRupiah(item.income)}`}
                  />
                  <div
                    className="chart-bar expense"
                    style={{ height: `${Math.max(2, (item.expense / maxValue) * 100)}%` }}
                    title={`Pengeluaran ${item.label}: ${formatRupiah(item.expense)}`}
                  />
                </div>
                <div className="chart-label">{item.label}</div>
              </div>
            ))}
          </div>
        </div>
      </section>

      <section className="card breakdown-card">
        <div className="card-header">
          <div className="card-title">
            <PieChartIcon size={14} />
            Breakdown Pengeluaran per Kategori
          </div>
          <span className="receivable-total">Total {formatRupiah(totalExpense)}</span>
        </div>

        <div className="card-body">
          {breakdown.length > 0 ? (
            <div className="breakdown-list">
              {breakdown.map((item, index) => (
                <div className="breakdown-item" key={item.name}>
                  <div className="breakdown-top">
                    <span className="breakdown-name">{item.name}</span>
                    <span className="breakdown-value">{formatRupiah(item.amount)}</span>
                  </div>
                  <div className="budget-bar">
                    <div
                      className={`budget-fill ${BAR_TONES[index % BAR_TONES.length]}`}
                      style={{ width: `${Math.min(100, item.percentage)}%` }}
                    />
                  </div>
                  <div className="breakdown-meta">
                    {item.percentage.toLocaleString('id-ID', { maximumFractionDigits: 0 })}% dari
                    total pengeluaran
                  </div>
                </div>
              ))}
            </div>
          ) : (
            <div className="empty-state">
              <PieChartIcon size={22} />
              <span>Belum ada pengeluaran yang bisa dianalisis.</span>
            </div>
          )}
        </div>
      </section>
    </div>
  );
}
