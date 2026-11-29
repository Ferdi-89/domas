'use client';

import {
  ChangeEvent,
  FormEvent,
  KeyboardEvent as ReactKeyboardEvent,
  useCallback,
  useEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
import { supabase } from '@/lib/supabase';
import { formatDateShort, formatRupiah } from '@/lib/format';
import type { Budget, Category, Subscription, Transaction } from '@/types';
import {
  CalendarIcon,
  CheckIcon,
  PlusIcon,
  ReceiptIcon,
  WalletIcon,
} from './icons';
import './TransactionsView.css';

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

type TxType = 'income' | 'expense';
type TypeFilter = 'all' | TxType;

type BillRow = Pick<
  Subscription,
  'id' | 'amount' | 'billing_cycle' | 'is_active' | 'next_due_date' | 'reminder_days_before'
>;

type WalletRow = { id: string | number; name: string; balance: number };

type UiCategory = {
  id: number;
  name: string;
  label: string;
  type: TxType;
};

const FALLBACK_WALLETS: WalletRow[] = [
  { id: 'cash', name: 'Tunai Kas', balance: 0 },
  { id: 'qris-mandiri', name: 'QRIS Mandiri', balance: 0 },
  { id: 'bca', name: 'BCA', balance: 0 },
  { id: 'mandiri', name: 'Mandiri', balance: 0 },
];

const TYPE_FILTERS: { key: TypeFilter; label: string }[] = [
  { key: 'all', label: 'SEMUA' },
  { key: 'expense', label: 'PENGELUARAN' },
  { key: 'income', label: 'PEMASUKAN' },
];

const CATEGORY_PRESETS: Record<TxType, { label: string; pattern: RegExp }[]> = {
  expense: [
    { label: 'Makan & Minum', pattern: /makan|minum|food/ },
    { label: 'Transportasi', pattern: /transport|bensin|ojek/ },
    { label: 'Kos & Tagihan', pattern: /kos|tagihan|sewa|utilitas|langganan/ },
    { label: 'Kebutuhan Kuliah', pattern: /kuliah|pendidikan|buku|sekolah|kampus/ },
    { label: 'Hiburan & Ngopi', pattern: /hiburan|ngopi|kopi|rekreasi/ },
    { label: 'Kesehatan', pattern: /kesehatan|health|obat/ },
  ],
  income: [
    { label: 'Kiriman Ortu', pattern: /ortu|orang tua|kiriman/ },
    { label: 'Freelance / Proyek', pattern: /freelance|proyek|project/ },
    { label: 'Beasiswa', pattern: /beasiswa|scholarship/ },
    { label: 'Gaji / Honor', pattern: /gaji|honor|uang saku|saku/ },
    { label: 'Bonus / Hadiah', pattern: /bonus|hadiah|gift/ },
    { label: 'Lainnya', pattern: /lain|other/ },
  ],
};

function pad(value: number) {
  return String(value).padStart(2, '0');
}

/** Waktu lokal WIB (UTC+7) dalam format yang diterima input datetime-local. */
function nowWibInput() {
  const shifted = new Date(Date.now() + 7 * 60 * 60 * 1000);
  return `${shifted.getUTCFullYear()}-${pad(shifted.getUTCMonth() + 1)}-${pad(shifted.getUTCDate())}T${pad(shifted.getUTCHours())}:${pad(shifted.getUTCMinutes())}`;
}

function formatTransactionTime(value: string) {
  if (!value) return '-';
  const [datePart, timePart = '00:00'] = value.split('T');
  const parsed = new Date(`${datePart}T00:00:00`);
  const todayPart = nowWibInput().slice(0, 10);
  const dayLabel =
    datePart === todayPart
      ? 'Hari ini'
      : parsed.toLocaleDateString('id-ID', { day: '2-digit', month: 'short', year: 'numeric' });
  const fullDate = parsed.toLocaleDateString('id-ID', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
  });
  return `${dayLabel}, ${fullDate} - ${timePart} WIB`;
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

/** Tone badge kategori mengikuti palet BERANDA (hijau/biru/merah/amber/slate). */
function categoryTone(name: string | undefined, type: TxType) {
  if (type === 'income') return 'green';
  const normalized = (name || '').toLowerCase();
  if (/makan|minum|food/.test(normalized)) return 'green';
  if (/transport|bensin|ojek/.test(normalized)) return 'blue';
  if (/kuliah|pendidikan|buku|sekolah|kampus/.test(normalized)) return 'red';
  if (/hiburan|ngopi|kopi|rekreasi/.test(normalized)) return 'amber';
  return 'slate';
}

function daysUntil(dateString: string, from: Date) {
  const target = new Date(`${dateString}T00:00:00`);
  const base = new Date(from.getFullYear(), from.getMonth(), from.getDate());
  return Math.round((target.getTime() - base.getTime()) / 86_400_000);
}

function buildUiCategories(source: Category[], type: TxType): UiCategory[] {
  const available = source.filter(category => category.type === type);
  const usedIds = new Set<number>();
  const result: UiCategory[] = [];

  CATEGORY_PRESETS[type].forEach((preset, index) => {
    const matched = available.find(
      category => preset.pattern.test(category.name.toLowerCase()) && !usedIds.has(category.id)
    );
    if (matched) {
      usedIds.add(matched.id);
      result.push({ id: matched.id, name: matched.name, label: preset.label, type });
    } else {
      // Synthetic id: dibuat di Supabase saat transaksi disimpan.
      result.push({ id: -(index + 1), name: preset.label, label: preset.label, type });
    }
  });

  available.forEach(category => {
    if (!usedIds.has(category.id)) {
      result.push({ id: category.id, name: category.name, label: category.name, type });
    }
  });

  return result;
}

function splitDescription(raw: string | null, wallets: WalletRow[]) {
  const text = raw || 'Tanpa catatan';
  const parts = text.split(' · ');
  if (parts.length > 1) {
    const candidate = parts[parts.length - 1];
    if (wallets.some(wallet => wallet.name === candidate)) {
      return {
        note: parts.slice(0, -1).join(' · ') || 'Transaksi',
        wallet: candidate,
      };
    }
  }
  return { note: text, wallet: null };
}

function isTypingTarget(target: EventTarget | null) {
  const element = target as HTMLElement | null;
  if (!element) return false;
  return (
    element.tagName === 'INPUT' ||
    element.tagName === 'TEXTAREA' ||
    element.tagName === 'SELECT' ||
    element.isContentEditable
  );
}

/**
 * Shortcut `N` dipasang sekali saat modul dimuat (page.tsx mengimpor modul ini
 * secara statis), sehingga bekerja dari tab mana pun tanpa mengubah Sidebar.
 * Klik pada CTA sidebar juga membuka drawer lewat listener di komponen.
 */
if (
  typeof window !== 'undefined' &&
  !(window as Window & { __domasTxShortcut?: boolean }).__domasTxShortcut
) {
  (window as Window & { __domasTxShortcut?: boolean }).__domasTxShortcut = true;
  window.addEventListener('keydown', event => {
    if (event.key.toLowerCase() !== 'n' || event.ctrlKey || event.metaKey || event.altKey) return;
    if (isTypingTarget(event.target)) return;
    document.querySelector<HTMLButtonElement>('.sidebar-cta')?.click();
  });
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
  const today = useMemo(() => new Date(), []);
  const currentMonth = today.getMonth() + 1;
  const currentYear = today.getFullYear();

  const [drawerOpen, setDrawerOpen] = useState(true);
  const [type, setType] = useState<TxType>('expense');
  const [categoryId, setCategoryId] = useState('');
  const [amount, setAmount] = useState('0');
  const [dateTime, setDateTime] = useState(() => nowWibInput());
  const [description, setDescription] = useState('');
  const [cutBudget, setCutBudget] = useState(true);
  const [attachment, setAttachment] = useState<{ name: string; url: string } | null>(null);
  const [walletId, setWalletId] = useState<string>('cash');
  const [walletOpen, setWalletOpen] = useState(false);
  const [wallets, setWallets] = useState<WalletRow[]>(FALLBACK_WALLETS);
  const [bills, setBills] = useState<BillRow[]>([]);
  const [extraCategories, setExtraCategories] = useState<Category[]>([]);
  const [typeFilter, setTypeFilter] = useState<TypeFilter>('all');
  const [categoryFilter, setCategoryFilter] = useState('all');
  const [amountInvalid, setAmountInvalid] = useState(false);
  const [formError, setFormError] = useState('');
  const [flash, setFlash] = useState('');
  const [saving, setSaving] = useState(false);

  const shellRef = useRef<HTMLDivElement>(null);
  const amountRef = useRef<HTMLInputElement>(null);
  const fileRef = useRef<HTMLInputElement>(null);

  // `page.tsx` membungkus tab non-dashboard dengan `.app-content` yang
  // max-width-nya 1280px & center. Tandai wrapper ini agar Transaksi memakai
  // lebar penuh (sejajar sidebar) tanpa mengubah file page/sidebar/top bar.
  useEffect(() => {
    const wrapper = shellRef.current?.closest('.app-content');
    if (!wrapper) return;
    wrapper.classList.add('txv-app-content');
    return () => wrapper.classList.remove('txv-app-content');
  }, []);

  /* ---------------- Supabase-backed pendukung (tagihan & dompet) -------------- */

  useEffect(() => {
    if (!supabase) return;
    let alive = true;

    void (async () => {
      const { data: authData } = await supabase.auth.getUser();
      const userId = authData.user?.id;

      let query = supabase
        .from('subscriptions')
        .select('id, amount, billing_cycle, is_active, next_due_date, reminder_days_before');
      if (userId) query = query.eq('user_id', userId);
      const { data, error } = await query;
      if (!alive || error) return;
      setBills((data ?? []) as BillRow[]);
    })();

    return () => {
      alive = false;
    };
  }, []);

  useEffect(() => {
    if (!supabase) return;
    let alive = true;

    void (async () => {
      const { data: authData } = await supabase.auth.getUser();
      const userId = authData.user?.id;

      // Tabel rekening opsional; fallback aman bila belum tersedia di schema.
      for (const table of ['accounts', 'wallets']) {
        let query = supabase.from(table).select('*').limit(20);
        if (userId) query = query.eq('user_id', userId);
        const { data, error } = await query;
        if (error || !data || data.length === 0) continue;

        const rows = data
          .map(row => {
            const record = row as Record<string, unknown>;
            const name = record.name ?? record.label ?? record.title;
            if (!name) return null;
            return {
              id: String(record.id ?? name),
              name: String(name),
              balance: Number(record.balance ?? record.amount ?? 0) || 0,
            } as WalletRow;
          })
          .filter((row): row is WalletRow => row !== null);

        if (rows.length > 0 && alive) setWallets(rows);
        return;
      }
    })();

    return () => {
      alive = false;
    };
  }, []);

  /* ---------------- Kalkulasi ringkasan ---------------- */

  const currentMonthTransactions = useMemo(
    () =>
      transactions.filter(transaction => {
        const date = new Date(`${transaction.transaction_date}T00:00:00`);
        return date.getMonth() + 1 === currentMonth && date.getFullYear() === currentYear;
      }),
    [transactions, currentMonth, currentYear]
  );

  const netBalance = transactions.reduce(
    (acc, transaction) =>
      acc + (transaction.type === 'income' ? 1 : -1) * Number(transaction.amount),
    0
  );

  const monthIncome = currentMonthTransactions
    .filter(transaction => transaction.type === 'income')
    .reduce((acc, transaction) => acc + Number(transaction.amount), 0);
  const monthExpense = currentMonthTransactions
    .filter(transaction => transaction.type === 'expense')
    .reduce((acc, transaction) => acc + Number(transaction.amount), 0);
  const monthNet = monthIncome - monthExpense;

  const currentBudgets = useMemo(
    () => budgets.filter(budget => budget.month === currentMonth && budget.year === currentYear),
    [budgets, currentMonth, currentYear]
  );
  const primaryBudget =
    currentBudgets.find(budget =>
      /makan|minum/.test((budget.categories?.name || '').toLowerCase())
    ) ?? currentBudgets[0] ?? null;
  const budgetLimit = Number(primaryBudget?.limit_amount ?? 0);
  const budgetSpent = Number(primaryBudget?.spent ?? 0);
  const budgetRemaining = Math.max(0, budgetLimit - budgetSpent);
  const budgetPercent =
    budgetLimit > 0 ? Math.max(0, Math.min(100, (budgetRemaining / budgetLimit) * 100)) : 0;
  const budgetLabel = primaryBudget?.categories?.name
    ? `SISA BUDGET ${primaryBudget.categories.name.toUpperCase()}`
    : 'SISA BUDGET MAKANAN';
  const budgetTone =
    budgetLimit <= 0 ? 'slate' : budgetRemaining <= 0 ? 'danger' : budgetPercent < 20 ? 'warning' : 'safe';
  const budgetStatusLabel =
    budgetLimit <= 0 ? 'BELUM DIATUR' : budgetRemaining <= 0 ? 'HABIS' : budgetPercent < 20 ? 'WASPADA' : 'AMAN';

  const activeBills = bills.filter(bill => bill.is_active);
  const monthlyBillTotal = activeBills.reduce((acc, bill) => {
    const value = Number(bill.amount);
    if (bill.billing_cycle === 'yearly') return acc + value / 12;
    if (bill.billing_cycle === 'weekly') return acc + value * 4;
    return acc + value;
  }, 0);
  const dueBillCount = activeBills.filter(bill => {
    const diff = daysUntil(bill.next_due_date, today);
    return diff <= Number(bill.reminder_days_before ?? 3);
  }).length;

  /* ---------------- Kategori & router state ---------------- */

  const allCategories = useMemo(
    () => [...categories, ...extraCategories],
    [categories, extraCategories]
  );
  const uiCategories = useMemo(
    () => buildUiCategories(allCategories, type),
    [allCategories, type]
  );
  const selectedCategory =
    uiCategories.find(category => String(category.id) === categoryId) ?? uiCategories[0] ?? null;
  const activeWallet = wallets.find(wallet => String(wallet.id) === walletId) ?? wallets[0];
  const amountDisplay = amount ? new Intl.NumberFormat('id-ID').format(Number(amount)) : '';
  const isBusy = busy || saving;

  const filteredTransactions = useMemo(
    () =>
      transactions.filter(transaction => {
        if (typeFilter !== 'all' && transaction.type !== typeFilter) return false;
        if (categoryFilter !== 'all' && String(transaction.category_id) !== categoryFilter) {
          return false;
        }
        return true;
      }),
    [transactions, typeFilter, categoryFilter]
  );

  /* ---------------- Shortcut & sinkronisasi tombol sidebar ---------------- */

  useEffect(() => {
    function onKeyDown(event: KeyboardEvent) {
      if (event.key === 'Escape') {
        setDrawerOpen(false);
        setWalletOpen(false);
        return;
      }
      if (isTypingTarget(event.target) || event.ctrlKey || event.metaKey || event.altKey) return;
      if (event.key.toLowerCase() === 'n') {
        event.preventDefault();
        setDrawerOpen(true);
      }
    }

    function onClick(event: MouseEvent) {
      const element = event.target as HTMLElement | null;
      if (element?.closest('.sidebar-cta')) setDrawerOpen(true);
    }

    window.addEventListener('keydown', onKeyDown);
    document.addEventListener('click', onClick);
    return () => {
      window.removeEventListener('keydown', onKeyDown);
      document.removeEventListener('click', onClick);
    };
  }, []);

  useEffect(() => {
    if (!drawerOpen) return;
    const timer = window.setTimeout(() => amountRef.current?.focus(), 60);
    return () => window.clearTimeout(timer);
  }, [drawerOpen]);

  useEffect(() => {
    if (!flash) return;
    const timer = window.setTimeout(() => setFlash(''), 3000);
    return () => window.clearTimeout(timer);
  }, [flash]);

  useEffect(() => {
    return () => {
      if (attachment?.url) URL.revokeObjectURL(attachment.url);
    };
  }, [attachment]);

  /* ---------------- Form ---------------- */

  const handleAmountChange = useCallback((event: ChangeEvent<HTMLInputElement>) => {
    const digits = event.target.value
      .replace(/\D/g, '')
      .replace(/^0+(?=\d)/, '')
      .slice(0, 12);
    setAmount(digits);
    setAmountInvalid(false);
    setFormError('');
  }, []);

  const addQuickAmount = (value: number) => {
    setAmount(String(Math.min(999_999_999_999, Number(amount || '0') + value)));
    setAmountInvalid(false);
    setFormError('');
  };

  const switchType = (next: TxType) => {
    if (next === type) return;
    setType(next);
    const first = buildUiCategories(allCategories, next)[0];
    setCategoryId(first ? String(first.id) : '');
    setFormError('');
    setAmountInvalid(false);
  };

  const submitTransaction = useCallback(async () => {
    if (isBusy) return;

    const value = Number(amount);
    if (!Number.isFinite(value) || value <= 0) {
      setAmountInvalid(true);
      setFormError('Nominal wajib lebih dari Rp 0.');
      amountRef.current?.focus();
      return;
    }
    if (!selectedCategory) {
      setFormError('Pilih kategori transaksi terlebih dahulu.');
      return;
    }

    setFormError('');
    setSaving(true);

    try {
      let resolvedCategoryId = selectedCategory.id;

      // Kategori bawaan yang belum ada di DB dibuat sekali saat disimpan.
      if (resolvedCategoryId <= 0 && supabase) {
        const { data: authData } = await supabase.auth.getUser();
        const userId = authData.user?.id;
        if (!userId) throw new Error('Sesi pengguna tidak ditemukan.');

        const { data, error: categoryError } = await supabase
          .from('categories')
          .insert({ user_id: userId, name: selectedCategory.name, type })
          .select('id')
          .single();
        if (categoryError) throw categoryError;
        if (data?.id != null) {
          resolvedCategoryId = Number(data.id);
          setExtraCategories(previous =>
            previous.some(item => item.id === resolvedCategoryId)
              ? previous
              : [
                  ...previous,
                  {
                    id: resolvedCategoryId,
                    user_id: userId,
                    name: selectedCategory.name,
                    type,
                  } as Category,
                ]
          );
        }
      }

      const note = description.trim();
      const finalDescription = note
        ? `${note} · ${activeWallet.name}`
        : `Transaksi Manual · ${activeWallet.name}`;

      await onAddTransaction({
        type,
        categoryId: resolvedCategoryId,
        amount: Math.round(value),
        date: dateTime.slice(0, 10) || nowWibInput().slice(0, 10),
        description: finalDescription,
      });

      setAmount('0');
      setDescription('');
      setAttachment(previous => {
        if (previous?.url) URL.revokeObjectURL(previous.url);
        return null;
      });
      setAmountInvalid(false);
      setFlash('✓ TRANSAKSI TERSIMPAN');
    } catch (error) {
      setFormError(error instanceof Error ? error.message : 'Gagal menyimpan transaksi.');
    } finally {
      setSaving(false);
    }
  }, [
    isBusy,
    amount,
    selectedCategory,
    type,
    description,
    activeWallet.name,
    dateTime,
    onAddTransaction,
  ]);

  const handleSubmit = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    void submitTransaction();
  };

  const handleFormKeyDown = (event: ReactKeyboardEvent<HTMLFormElement>) => {
    if (event.key !== 'Enter') return;
    const target = event.target as HTMLElement;

    // Enter pada tombol biarkan menjadi klik tombol tersebut.
    if (target.tagName === 'BUTTON') return;
    // Enter di textarea menambah baris; Ctrl/Cmd+Enter menyimpan.
    if (target.tagName === 'TEXTAREA' && !(event.ctrlKey || event.metaKey)) return;

    event.preventDefault();
    void submitTransaction();
  };

  const handleAttachmentChange = (event: ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0];
    if (!file || !file.type.startsWith('image/')) return;
    setAttachment(previous => {
      if (previous?.url) URL.revokeObjectURL(previous.url);
      return { name: file.name, url: URL.createObjectURL(file) };
    });
  };

  const closeDrawer = () => {
    setDrawerOpen(false);
    setWalletOpen(false);
  };

  const resetFilters = () => {
    setTypeFilter('all');
    setCategoryFilter('all');
  };

  return (
    <div ref={shellRef} className="txv-shell w-full bg-[#FAFAFA] text-neutral-500">
      <main className="txv-main w-full">
        {/* A. Ringkasan atas */}
        <section className="summary-grid ledger-metrics txv-metrics items-stretch w-full" aria-label="Ringkasan keuangan">
          <article className="metric-card ledger-metric flex flex-col justify-between border border-zinc-900">
            <div className="summary-top min-h-[32px] flex items-center justify-between">
              <div className="summary-label">TOTAL SALDO AKTIF</div>
              <span className="summary-icon">
                <ReceiptIcon size={15} />
              </span>
            </div>
            <div className="summary-value my-auto">{formatRupiah(netBalance)}</div>
            <div className="txv-metric-foot summary-foot">
              <span className={`ledger-status ${monthNet >= 0 ? 'green' : 'red'}`}>
                <span
                  className={`txv-dot ${monthNet >= 0 ? 'green' : 'red'}`}
                  aria-hidden="true"
                />
                {monthNet >= 0 ? '+' : '-'}
                {formatRupiah(Math.abs(monthNet))} bln ini
              </span>
              <span>{transactions.length} entri</span>
            </div>
          </article>

          <article className="metric-card ledger-metric flex flex-col justify-between border border-zinc-900">
            <div className="summary-top min-h-[32px] flex items-center justify-between">
              <div className="summary-label">{budgetLabel}</div>
              <span className="summary-icon green">
                <CheckIcon size={15} />
              </span>
            </div>
            <div className="summary-value my-auto">{formatRupiah(budgetRemaining)}</div>
            <div className="txv-metric-foot summary-foot">
              <span className={`status-chip ${budgetTone}`}>{budgetStatusLabel}</span>
              <span>
                {Math.round(budgetPercent)}% tersisa · Pagu {formatRupiah(budgetLimit)}
              </span>
            </div>
            <div className="txv-progress" aria-hidden="true">
              <div className="txv-progress-fill" style={{ width: `${budgetPercent}%` }} />
            </div>
          </article>

          <article className="metric-card ledger-metric flex flex-col justify-between border border-zinc-900">
            <div className="summary-top min-h-[32px] flex items-center justify-between">
              <div className="summary-label">TAGIHAN</div>
              <span className={`summary-icon ${dueBillCount > 0 ? 'red' : ''}`}>
                <CalendarIcon size={15} />
              </span>
            </div>
            <div className="summary-value my-auto">{formatRupiah(Math.round(monthlyBillTotal))}</div>
            <div className="txv-metric-foot summary-foot">
              <span className={`status-chip ${dueBillCount > 0 ? 'warning' : 'safe'}`}>
                {dueBillCount > 0 ? 'JATUH TEMPO' : 'AMAN'}
              </span>
              <span>{dueBillCount} tagihan</span>
            </div>
          </article>
        </section>

        {/* B. Buku Kas Harian */}
        <section className="card table-card border border-zinc-900">
          <div className="card-header">
            <div className="card-title">BUKU KAS HARIAN</div>
            <div className="txv-head-right">
              <span className="entry-count">{filteredTransactions.length} Entri Transaksi</span>
              <select
                className="txv-select"
                value={categoryFilter}
                onChange={event => setCategoryFilter(event.target.value)}
                aria-label="Filter kategori transaksi"
                title="Filter kategori"
              >
                <option value="all">Semua Kategori</option>
                {categories.map(category => (
                  <option key={category.id} value={String(category.id)}>
                    {category.name}
                  </option>
                ))}
              </select>
              <button
                type="button"
                className="txv-refresh"
                onClick={() => void onRefresh()}
                aria-label="Segarkan data transaksi"
                title="Segarkan data"
              >
                ↻
              </button>
            </div>
          </div>

          <div className="filter-tabs" role="tablist" aria-label="Filter jenis transaksi">
            <span className="filter-label">FILTER JENIS</span>
            {TYPE_FILTERS.map(filter => (
              <button
                key={filter.key}
                type="button"
                role="tab"
                aria-selected={typeFilter === filter.key}
                className={`filter-tab ${typeFilter === filter.key ? 'active' : ''}`}
                onClick={() => setTypeFilter(filter.key)}
              >
                {filter.label}
              </button>
            ))}
            <button
              type="button"
              className="filter-tab"
              onClick={resetFilters}
              title="Kembalikan semua filter"
            >
              RESET
            </button>
          </div>

          {filteredTransactions.length > 0 ? (
            <ul className="txv-list">
              {filteredTransactions.map(transaction => {
                const isIncome = transaction.type === 'income';
                const { note, wallet } = splitDescription(transaction.description, wallets);
                const categoryName = transaction.categories?.name || 'Lainnya';

                return (
                  <li className="txv-row" key={transaction.id}>
                    <div className="txv-row-main">
                      <span className="txv-row-title" title={note}>
                        {note || categoryName}
                      </span>
                      <span className="txv-row-sub">
                        {formatDateShort(transaction.transaction_date)} ·{' '}
                        {wallet || formatSource(transaction.source)} ·{' '}
                        <span className={`tx-category ${categoryTone(categoryName, transaction.type)}`}>
                          {categoryName}
                        </span>
                      </span>
                    </div>
                    <div className="txv-row-side">
                      <span className={`txv-row-amount ${isIncome ? 'income' : 'expense'}`}>
                        {isIncome ? '+' : '-'} {formatRupiah(Number(transaction.amount))}
                      </span>
                      <button
                        type="button"
                        className="txv-delete"
                        title="Hapus transaksi"
                        aria-label={`Hapus transaksi ${note}`}
                        onClick={() => {
                          if (window.confirm('Hapus transaksi ini dari catatan?')) {
                            void onDeleteTransaction(transaction.id);
                          }
                        }}
                      >
                        ✕
                      </button>
                    </div>
                  </li>
                );
              })}
            </ul>
          ) : (
            <div className="empty-state">
              <ReceiptIcon size={22} />
              <span>Belum ada transaksi untuk filter ini.</span>
              <button
                type="button"
                className="primary btn-sm"
                onClick={() => setDrawerOpen(true)}
              >
                + Catat Transaksi
              </button>
            </div>
          )}
        </section>
      </main>

      <footer className="txv-footer h-16 px-6 border-t border-zinc-200 bg-white flex items-center justify-between w-full font-mono font-normal text-xs text-zinc-600 shrink-0">
        <span className="font-mono font-normal text-xs">
          MENAMPILKAN {filteredTransactions.length} DARI {transactions.length} BARIS
        </span>
        <span className="font-mono font-normal text-xs">
          • DEBIT:{' '}
          <span className="text-red-600 font-mono font-normal text-xs">
            -{formatRupiah(monthExpense)}
          </span>
        </span>
        <span className="font-mono font-normal text-xs">
          • KREDIT:{' '}
          <span className="text-emerald-600 font-mono font-normal text-xs">
            +{formatRupiah(monthIncome)}
          </span>
        </span>
        <div className="flex items-center gap-2">
          <span className="border border-zinc-300 px-2 py-1 font-mono font-normal text-xs text-zinc-700">
            J / K
          </span>
          <span className="font-mono font-normal text-xs text-zinc-600">Navigasi Entri</span>
        </div>
      </footer>

      {/* B. Drawer form CATAT TRANSAKSI */}
      {drawerOpen && (
        <>
          <button
            type="button"
            className="txv-overlay"
            aria-label="Tutup panel catat transaksi"
            onClick={closeDrawer}
          />

          <aside
            className="txv-drawer"
            role="dialog"
            aria-modal="true"
            aria-label="Catat Transaksi"
          >
            <div className="txv-drawer-head">
              <div className="txv-drawer-title">
                CATAT TRANSAKSI
                <span className="kbd-hint">[ESC]</span>
              </div>
              <button
                type="button"
                className="txv-close"
                onClick={closeDrawer}
                aria-label="Tutup panel"
                title="Tutup (ESC)"
              >
                ✕
              </button>
            </div>

            <form className="txv-drawer-form" onSubmit={handleSubmit} onKeyDown={handleFormKeyDown} noValidate>
              <div className="txv-drawer-body">
                {/* Tipe transaksi */}
                <div className="txv-toggle" role="tablist" aria-label="Jenis transaksi">
                  <button
                    type="button"
                    role="tab"
                    aria-selected={type === 'expense'}
                    className={`txv-toggle-btn ${type === 'expense' ? 'active' : ''}`}
                    onClick={() => switchType('expense')}
                  >
                    ↓ PENGELUARAN
                  </button>
                  <button
                    type="button"
                    role="tab"
                    aria-selected={type === 'income'}
                    className={`txv-toggle-btn ${type === 'income' ? 'active' : ''}`}
                    onClick={() => switchType('income')}
                  >
                    ↑ PEMASUKAN
                  </button>
                </div>

                {/* Nominal */}
                <div className="txv-field">
                  <div className="txv-field-head">
                    <span className="txv-label">NOMINAL (IDR)</span>
                    <span className="txv-hint">Mata Uang: IDR</span>
                  </div>
                  <div className={`txv-amount-wrap ${amountInvalid ? 'invalid' : ''}`}>
                    <span className="txv-currency">Rp</span>
                    <input
                      ref={amountRef}
                      className="txv-amount-input"
                      type="text"
                      inputMode="numeric"
                      autoComplete="off"
                      value={amountDisplay}
                      onChange={handleAmountChange}
                      placeholder="0"
                      aria-label="Nominal transaksi dalam Rupiah"
                    />
                  </div>
                  <div className="txv-quick">
                    <button type="button" onClick={() => addQuickAmount(10_000)}>
                      +10RB
                    </button>
                    <button type="button" onClick={() => addQuickAmount(50_000)}>
                      +50RB
                    </button>
                    <button type="button" onClick={() => addQuickAmount(100_000)}>
                      +100RB
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        setAmount('0');
                        setAmountInvalid(false);
                        setFormError('');
                      }}
                    >
                      C
                    </button>
                  </div>
                </div>

                {/* Kategori */}
                <div className="txv-field">
                  <div className="txv-field-head">
                    <span className="txv-label">KATEGORI TRANSAKSI</span>
                    <span className="txv-hint">Wajib</span>
                  </div>
                  <div className="txv-cats">
                    {uiCategories.map(category => {
                      const active = selectedCategory?.id === category.id;
                      return (
                        <button
                          key={`${category.type}-${category.id}`}
                          type="button"
                          className={`txv-cat ${active ? 'active' : ''}`}
                          aria-pressed={active}
                          onClick={() => {
                            setCategoryId(String(category.id));
                            setFormError('');
                          }}
                        >
                          <span>{category.label}</span>
                          {active && <CheckIcon size={12} className="txv-cat-check" />}
                        </button>
                      );
                    })}
                  </div>
                </div>

                {/* Waktu */}
                <div className="txv-field">
                  <div className="txv-field-head">
                    <span className="txv-label">WAKTU TRANSAKSI</span>
                  </div>
                  <div className="txv-control">
                    <span className="txv-control-left">
                      <CalendarIcon size={14} />
                      <span className="txv-control-text">{formatTransactionTime(dateTime)}</span>
                    </span>
                    <span className="txv-chevron" aria-hidden="true">
                      v
                    </span>
                    <input
                      className="txv-datetime"
                      type="datetime-local"
                      value={dateTime}
                      onChange={event => setDateTime(event.target.value)}
                      aria-label="Ubah waktu transaksi"
                    />
                  </div>
                </div>

                {/* Sumber dana */}
                <div className="txv-field">
                  <div className="txv-field-head">
                    <span className="txv-label">SUMBER DANA / DOMPET</span>
                  </div>
                  <div className="txv-wallet-wrap">
                    <button
                      type="button"
                      className="txv-wallet-trigger"
                      onClick={() => setWalletOpen(open => !open)}
                      aria-expanded={walletOpen}
                      aria-haspopup="listbox"
                    >
                      <span className="txv-control-left">
                        <WalletIcon size={14} />
                        <span className="txv-control-text">
                          {activeWallet?.name ?? 'Tunai Kas'}{' '}
                          <span className="mono">
                            ({formatRupiah(activeWallet?.balance ?? 0)})
                          </span>
                        </span>
                      </span>
                      <span className="txv-ub">UBAH</span>
                    </button>

                    {walletOpen && (
                      <div className="txv-wallet-menu" role="listbox" aria-label="Pilih sumber dana">
                        {wallets.map(wallet => (
                          <button
                            key={wallet.id}
                            type="button"
                            role="option"
                            aria-selected={String(wallet.id) === walletId}
                            className={`txv-wallet-option ${
                              String(wallet.id) === walletId ? 'active' : ''
                            }`}
                            onClick={() => {
                              setWalletId(String(wallet.id));
                              setWalletOpen(false);
                            }}
                          >
                            <span>{wallet.name}</span>
                            <span className="mono">
                              {formatRupiah(wallet.balance)}
                              {String(wallet.id) === walletId ? ' ✓' : ''}
                            </span>
                          </button>
                        ))}
                      </div>
                    )}
                  </div>
                </div>

                {/* Catatan, budget, lampiran */}
                <div className="txv-field">
                  <div className="txv-field-head">
                    <span className="txv-label">CATATAN TAMBAHAN</span>
                    <span className="txv-hint">Opsional</span>
                  </div>
                  <div className="txv-notes">
                    <textarea
                      className="txv-textarea"
                      value={description}
                      maxLength={120}
                      placeholder="Contoh: Kopi & Roti Bakar"
                      onChange={event => setDescription(event.target.value)}
                      aria-label="Catatan tambahan"
                    />
                    <span className="txv-counter">{description.length}/120</span>
                  </div>
                </div>

                {type === 'expense' && (
                  <label className="txv-check">
                    <input
                      type="checkbox"
                      className="txv-checkbox"
                      checked={cutBudget}
                      onChange={event => setCutBudget(event.target.checked)}
                    />
                    <span>
                      Potong dari Budget <strong>{selectedCategory?.label ?? 'Kategori Terpilih'}</strong>
                    </span>
                  </label>
                )}

                <div className="txv-attach-row">
                  <span className="txv-hint">
                    LAMPIRAN STRUK / FOTO · OPSIONAL
                    {attachment ? ` · ${attachment.name}` : ''}
                  </span>
                  <button
                    type="button"
                    className="txv-attach"
                    onClick={() => fileRef.current?.click()}
                    aria-label="Unggah lampiran gambar"
                    title="Unggah lampiran gambar"
                  >
                    {attachment ? (
                      /* eslint-disable-next-line @next/next/no-img-element */
                      <img src={attachment.url} alt="Pratinjau lampiran transaksi" />
                    ) : (
                      <PlusIcon size={16} />
                    )}
                  </button>
                  <input
                    ref={fileRef}
                    type="file"
                    accept="image/*"
                    className="sr-only"
                    onChange={handleAttachmentChange}
                    tabIndex={-1}
                  />
                </div>

                {formError && <div className="txv-error">{formError}</div>}
                {flash && <div className="txv-flash">{flash}</div>}
              </div>

              <div className="txv-drawer-foot">
                <button className="txv-save" type="submit" disabled={isBusy}>
                  <span>{isBusy ? 'MENYIMPAN...' : 'SIMPAN TRANSAKSI'}</span>
                  <span className="kbd-hint">[ENTER]</span>
                </button>
                <div className="txv-foot-status">
                  <span>ESC untuk batal</span>
                  <span>Tersinkronisasi Otomatis</span>
                </div>
              </div>
            </form>
          </aside>
        </>
      )}
    </div>
  );
}
