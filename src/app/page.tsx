'use client';

import { FormEvent, useCallback, useEffect, useState } from 'react';
import type { Session, User } from '@supabase/supabase-js';
import { supabase } from '@/lib/supabase';
import {
  Category,
  Transaction,
  Budget,
  ShoppingList,
  SplitBill,
  Subscription,
} from '@/types';
import Sidebar, { TabKey } from '@/components/Sidebar';
import Navbar from '@/components/Navbar';
import DashboardView from '@/components/DashboardView';
import TransactionsView from '@/components/TransactionsView';
import BudgetsView from '@/components/BudgetsView';
import ShoppingListView from '@/components/ShoppingListView';
import SplitBillView from '@/components/SplitBillView';
import SubscriptionsView from '@/components/SubscriptionsView';

type RawShoppingList = ShoppingList & { shopping_items?: ShoppingList['items'] };
type RawSplitBill = SplitBill & { split_bill_members?: SplitBill['members']; split_bill_items?: SplitBill['items'] };

export default function Home() {
  const [session, setSession] = useState<Session | null>(null);
  const [activeTab, setActiveTab] = useState<TabKey>('dashboard');

  // Main state collections
  const [categories, setCategories] = useState<Category[]>([]);
  const [transactions, setTransactions] = useState<Transaction[]>([]);
  const [budgets, setBudgets] = useState<Budget[]>([]);
  const [shoppingLists, setShoppingLists] = useState<ShoppingList[]>([]);
  const [splitBills, setSplitBills] = useState<SplitBill[]>([]);
  const [subscriptions, setSubscriptions] = useState<Subscription[]>([]);

  // UI state
  const [signup, setSignup] = useState(false);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const [error, setError] = useState(false);
  const [sidebarOpen, setSidebarOpen] = useState(false);

  const client = supabase;
  const user = session?.user;
  const displayName =
    (user?.user_metadata?.name as string | undefined) ||
    (user?.user_metadata?.full_name as string | undefined) ||
    user?.email?.split('@')[0] ||
    'Pengguna';

  const notify = (text: string, isError = false) => {
    setMessage(text);
    setError(isError);
  };

  // Pesan sukses/status (mis. "Berhasil masuk.") hilang otomatis setelah 3 detik.
  // Timer dibersihkan saat pesan berubah atau komponen unmount agar tidak memory leak.
  useEffect(() => {
    if (!message || error) return;
    const timer = setTimeout(() => setMessage(''), 3000);
    return () => clearTimeout(timer);
  }, [message, error]);

  // Helper to calculate budget percentages based on transactions
  const computeBudgetsWithSpent = useCallback((rawBudgets: Budget[], transList: Transaction[]) => {
    const now = new Date();
    const curMonth = now.getMonth() + 1;
    const curYear = now.getFullYear();

    return rawBudgets.map(b => {
      const isCurrentPeriod = b.month === curMonth && b.year === curYear;
      const spent = transList
        .filter(t => {
          if (t.type !== 'expense' || t.category_id !== b.category_id) return false;
          if (!isCurrentPeriod) return false;
          const d = new Date(t.transaction_date);
          return d.getMonth() + 1 === curMonth && d.getFullYear() === curYear;
        })
        .reduce((sum, t) => sum + Number(t.amount), 0);

      const percentage = b.limit_amount > 0 ? (spent / b.limit_amount) * 100 : 0;
      return {
        ...b,
        spent,
        percentage,
      };
    });
  }, []);

  // Load all user data
  const loadAllData = useCallback(async (currentUser: User) => {
    if (!client) return;

    try {
      // 1. Categories
      const { data: catData, error: catError } = await client
        .from('categories')
        .select('*')
        .order('name');
      if (catError) throw catError;
      const loadedCats = (catData ?? []) as Category[];

      // Ensure standard default categories exist
      for (const [name, catType] of [
        ['Makanan', 'expense'],
        ['Transportasi', 'expense'],
        ['Pemasukan lain', 'income'],
        ['Gaji / Uang Saku', 'income'],
      ] as const) {
        if (!loadedCats.some(c => c.name === name && c.type === catType)) {
          const { data: created, error: insErr } = await client
            .from('categories')
            .insert({ user_id: currentUser.id, name, type: catType })
            .select('*')
            .single();
          if (!insErr && created) loadedCats.push(created as Category);
        }
      }
      setCategories(loadedCats);

      // 2. Transactions
      const { data: transData, error: transError } = await client
        .from('transactions')
        .select('*, categories(name, icon, color)')
        .eq('user_id', currentUser.id)
        .order('transaction_date', { ascending: false })
        .order('id', { ascending: false })
        .limit(100);
      if (transError) throw transError;
      const loadedTrans = (transData ?? []) as unknown as Transaction[];
      setTransactions(loadedTrans);

      // 3. Budgets for current month
      const now = new Date();
      const curMonth = now.getMonth() + 1;
      const curYear = now.getFullYear();

      const { data: budgetData, error: budgetError } = await client
        .from('budgets')
        .select('*, categories(name)')
        .eq('user_id', currentUser.id)
        .eq('month', curMonth)
        .eq('year', curYear);
      if (budgetError) throw budgetError;
      const loadedBudgets = (budgetData ?? []) as unknown as Budget[];
      setBudgets(computeBudgetsWithSpent(loadedBudgets, loadedTrans));

      // 4. Shopping Lists & Items
      const { data: slData, error: slError } = await client
        .from('shopping_lists')
        .select('*, categories(name), shopping_items(*)')
        .eq('user_id', currentUser.id)
        .order('id', { ascending: false });
      if (slError) throw slError;
      const formattedShoppingLists = ((slData ?? []) as unknown as RawShoppingList[]).map(sl => ({
        ...sl,
        items: sl.shopping_items || [],
      }));
      setShoppingLists(formattedShoppingLists);

      // 5. Split Bills & Members & Items
      const { data: sbData, error: sbError } = await client
        .from('split_bills')
        .select('*, split_bill_members(*), split_bill_items(*)')
        .eq('user_id', currentUser.id)
        .order('created_at', { ascending: false });
      if (sbError) throw sbError;
      const formattedSplitBills = ((sbData ?? []) as unknown as RawSplitBill[]).map(sb => ({
        ...sb,
        members: sb.split_bill_members || [],
        items: sb.split_bill_items || [],
      }));
      setSplitBills(formattedSplitBills);

      // 6. Subscriptions
      const { data: subData, error: subError } = await client
        .from('subscriptions')
        .select('*, categories(name)')
        .eq('user_id', currentUser.id)
        .order('next_due_date', { ascending: true });
      if (subError) throw subError;
      setSubscriptions((subData ?? []) as unknown as Subscription[]);
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Gagal memuat data.';
      notify(msg, true);
    }
  }, [client, computeBudgetsWithSpent]);

  // Init Auth & Listeners
  useEffect(() => {
    if (!supabase) return;
    let alive = true;

    supabase.auth.getSession().then(({ data, error: sessionError }) => {
      if (!alive) return;
      if (sessionError) notify(sessionError.message, true);
      setSession(data.session);
      if (data.session) {
        void loadAllData(data.session.user);
      }
    });

    const { data: { subscription } } = supabase.auth.onAuthStateChange((_event, nextSession) => {
      if (!alive) return;
      setSession(nextSession);
      if (nextSession) {
        setTimeout(() => { void loadAllData(nextSession.user); }, 0);
      } else {
        setCategories([]);
        setTransactions([]);
        setBudgets([]);
        setShoppingLists([]);
        setSplitBills([]);
        setSubscriptions([]);
      }
    });

    return () => {
      alive = false;
      subscription.unsubscribe();
    };
  }, [loadAllData]);

  // Auth Submit
  async function submitAuth(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!supabase) return;
    setBusy(true);
    const form = new FormData(event.currentTarget);
    const email = String(form.get('email')).trim();
    const password = String(form.get('password'));

    try {
      const result = signup
        ? await supabase.auth.signUp({
            email,
            password,
            options: { data: { name: String(form.get('name')).trim() } },
          })
        : await supabase.auth.signInWithPassword({ email, password });

      if (result.error) throw result.error;
      if (!result.data.session) {
        notify('Akun berhasil dibuat. Silakan verifikasi email bila diminta, lalu masuk.');
      } else {
        notify('Berhasil masuk.');
      }
    } catch (e: unknown) {
      notify(e instanceof Error ? e.message : 'Autentikasi gagal.', true);
    } finally {
      setBusy(false);
    }
  }

  // --- Transactions Operations ---
  const handleAddTransaction = async (data: {
    type: 'income' | 'expense';
    categoryId: number;
    amount: number;
    date: string;
    description: string;
  }) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: insErr } = await client.from('transactions').insert({
        user_id: user.id,
        category_id: data.categoryId,
        type: data.type,
        amount: data.amount,
        transaction_date: data.date,
        description: data.description || null,
        source: 'manual',
      });
      if (insErr) throw insErr;
      await loadAllData(user);
      notify('Transaksi berhasil disimpan.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal menyimpan transaksi.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleDeleteTransaction = async (id: number) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: delErr } = await client.from('transactions').delete().eq('id', id);
      if (delErr) throw delErr;
      await loadAllData(user);
      notify('Transaksi dihapus.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal menghapus transaksi.', true);
    } finally {
      setBusy(false);
    }
  };

  // --- Budgets Operations ---
  const handleSetBudget = async (categoryId: number, limitAmount: number) => {
    if (!client || !user) return;
    setBusy(true);
    const now = new Date();
    const month = now.getMonth() + 1;
    const year = now.getFullYear();

    try {
      const { error: upsertErr } = await client.from('budgets').upsert(
        {
          user_id: user.id,
          category_id: categoryId,
          limit_amount: limitAmount,
          month,
          year,
        },
        { onConflict: 'user_id,category_id,month,year' }
      );
      if (upsertErr) throw upsertErr;
      await loadAllData(user);
      notify('Batas anggaran berhasil diperbarui.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal mengatur anggaran.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleDeleteBudget = async (budgetId: number) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: delErr } = await client.from('budgets').delete().eq('id', budgetId);
      if (delErr) throw delErr;
      await loadAllData(user);
      notify('Anggaran dihapus.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal menghapus anggaran.', true);
    } finally {
      setBusy(false);
    }
  };

  // --- Shopping List Operations ---
  const handleCreateShoppingList = async (title: string, categoryId: number) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: insErr } = await client.from('shopping_lists').insert({
        user_id: user.id,
        category_id: categoryId,
        title,
      });
      if (insErr) throw insErr;
      await loadAllData(user);
      notify('Daftar belanja baru dibuat.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal membuat daftar belanja.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleAddShoppingItem = async (listId: number, name: string, estimatedPrice: number) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: insErr } = await client.from('shopping_items').insert({
        shopping_list_id: listId,
        name,
        estimated_price: estimatedPrice,
        is_purchased: false,
      });
      if (insErr) throw insErr;
      await loadAllData(user);
      notify('Barang belanja ditambahkan.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal menambah barang.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleMarkPurchased = async (
    listId: number,
    itemId: number,
    categoryId: number,
    actualPrice: number,
    itemName: string
  ) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      // 1. Update item status
      const nowIso = new Date().toISOString();
      const { error: updateErr } = await client
        .from('shopping_items')
        .update({
          is_purchased: true,
          actual_price: actualPrice,
          purchased_at: nowIso,
        })
        .eq('id', itemId);
      if (updateErr) throw updateErr;

      // 2. Auto-Deduct: Record transaction expense
      const todayStr = nowIso.slice(0, 10);
      const { error: transErr } = await client.from('transactions').insert({
        user_id: user.id,
        category_id: categoryId,
        type: 'expense',
        amount: actualPrice,
        transaction_date: todayStr,
        description: `Beli: ${itemName} (Shopping List)`,
        source: 'shopping_list',
        reference_id: String(itemId),
      });
      if (transErr) throw transErr;

      await loadAllData(user);
      notify(`Barang "${itemName}" dibeli. Pengeluaran otomatis dicatat & memotong kuota budget.`);
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal menyelesaikan pembelian.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleDeleteShoppingItem = async (itemId: number) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: delErr } = await client.from('shopping_items').delete().eq('id', itemId);
      if (delErr) throw delErr;
      await loadAllData(user);
      notify('Barang dihapus.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal menghapus barang.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleDeleteShoppingList = async (listId: number) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: delErr } = await client.from('shopping_lists').delete().eq('id', listId);
      if (delErr) throw delErr;
      await loadAllData(user);
      notify('Daftar belanja dihapus.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal menghapus daftar belanja.', true);
    } finally {
      setBusy(false);
    }
  };

  // --- Split Bill Operations ---
  const handleCreateSplitBill = async (data: {
    title: string;
    taxAmount: number;
    discountAmount: number;
    members: { name: string; phoneNumber?: string }[];
    items: { name: string; price: number; quantity: number }[];
  }) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const itemsTotal = data.items.reduce((acc, it) => acc + it.price * it.quantity, 0);
      const totalAmount = Math.max(0, itemsTotal + data.taxAmount - data.discountAmount);

      // 1. Insert split_bill
      const { data: billRecord, error: billErr } = await client
        .from('split_bills')
        .insert({
          user_id: user.id,
          title: data.title,
          total_amount: totalAmount,
          tax_amount: data.taxAmount,
          discount_amount: data.discountAmount,
        })
        .select()
        .single();
      if (billErr || !billRecord) throw billErr || new Error('Gagal membuat tagihan.');

      // 2. Insert items
      const itemsToInsert = data.items.map(it => ({
        split_bill_id: billRecord.id,
        name: it.name,
        price: it.price,
        quantity: it.quantity,
      }));
      const { error: itemsErr } = await client.from('split_bill_items').insert(itemsToInsert);
      if (itemsErr) throw itemsErr;

      // 3. Simple fair calculation across members
      const memberCount = data.members.length;
      const portionPerMember = Math.round(totalAmount / memberCount);

      const membersToInsert = data.members.map((m, index) => {
        // Adjust any rounding diff to the first member (owner)
        const isOwner = index === 0;
        const diff = totalAmount - portionPerMember * memberCount;
        const finalPortion = isOwner ? portionPerMember + diff : portionPerMember;

        return {
          split_bill_id: billRecord.id,
          name: m.name,
          phone_number: m.phoneNumber || null,
          amount_owed: finalPortion,
          is_paid: isOwner, // Owner considers themselves paid initially
        };
      });

      const { error: membersErr } = await client.from('split_bill_members').insert(membersToInsert);
      if (membersErr) throw membersErr;

      await loadAllData(user);
      notify('Sesi Split Bill berhasil dibuat. Anda dapat membagikan Guest Link atau menagih via WhatsApp.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal membuat Split Bill.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleConfirmSplitBillPayment = async (
    billId: string,
    memberId: number,
    memberName: string,
    amount: number
  ) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      // 1. Mark member paid
      const nowIso = new Date().toISOString();
      const { error: updateErr } = await client
        .from('split_bill_members')
        .update({ is_paid: true, paid_at: nowIso })
        .eq('id', memberId);
      if (updateErr) throw updateErr;

      // 2. Auto-record income transaction
      const incomeCat = categories.find(c => c.type === 'income') || categories[0];
      const todayStr = nowIso.slice(0, 10);
      const { error: transErr } = await client.from('transactions').insert({
        user_id: user.id,
        category_id: incomeCat.id,
        type: 'income',
        amount,
        transaction_date: todayStr,
        description: `Pelunasan Patungan: ${memberName}`,
        source: 'split_bill',
        reference_id: String(memberId),
      });
      if (transErr) throw transErr;

      await loadAllData(user);
      notify(`Pembayaran dari ${memberName} dikonfirmasi & otomatis dicatat sebagai pemasukan kas.`);
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal konfirmasi pembayaran.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleSettleSplitBill = async (billId: string) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: updateErr } = await client
        .from('split_bills')
        .update({ status: 'settled', settled_at: new Date().toISOString() })
        .eq('id', billId);
      if (updateErr) throw updateErr;
      await loadAllData(user);
      notify('Sesi Split Bill ditandai selesai.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal menyelesaikan sesi.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleDeleteSplitBill = async (billId: string) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: delErr } = await client.from('split_bills').delete().eq('id', billId);
      if (delErr) throw delErr;
      await loadAllData(user);
      notify('Sesi Split Bill dihapus.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal menghapus Split Bill.', true);
    } finally {
      setBusy(false);
    }
  };

  // --- Subscriptions Operations ---
  const handleAddSubscription = async (data: {
    serviceName: string;
    categoryId: number;
    amount: number;
    billingCycle: 'monthly' | 'yearly' | 'weekly';
    dueDay: number;
    nextDueDate: string;
    reminderDays: number;
  }) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: insErr } = await client.from('subscriptions').insert({
        user_id: user.id,
        service_name: data.serviceName,
        category_id: data.categoryId,
        amount: data.amount,
        billing_cycle: data.billingCycle,
        due_day: data.dueDay,
        next_due_date: data.nextDueDate,
        reminder_days_before: data.reminderDays,
        is_active: true,
      });
      if (insErr) throw insErr;
      await loadAllData(user);
      notify('Tagihan berkala berhasil didaftarkan.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal mendaftarkan tagihan.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleConfirmSubscriptionPayment = async (sub: Subscription) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const nowIso = new Date().toISOString();
      const todayStr = nowIso.slice(0, 10);

      // Advance next due date
      const curDue = new Date(sub.next_due_date);
      if (sub.billing_cycle === 'weekly') {
        curDue.setDate(curDue.getDate() + 7);
      } else if (sub.billing_cycle === 'yearly') {
        curDue.setFullYear(curDue.getFullYear() + 1);
      } else {
        // monthly
        curDue.setMonth(curDue.getMonth() + 1);
      }
      const newNextDueStr = curDue.toISOString().slice(0, 10);

      // 1. Update subscription record
      const { error: updateErr } = await client
        .from('subscriptions')
        .update({
          last_paid_at: nowIso,
          next_due_date: newNextDueStr,
        })
        .eq('id', sub.id);
      if (updateErr) throw updateErr;

      // 2. Auto-record transaction expense
      const { error: transErr } = await client.from('transactions').insert({
        user_id: user.id,
        category_id: sub.category_id,
        type: 'expense',
        amount: sub.amount,
        transaction_date: todayStr,
        description: `Bayar Langganan: ${sub.service_name}`,
        source: 'subscription',
        reference_id: String(sub.id),
      });
      if (transErr) throw transErr;

      await loadAllData(user);
      notify(`Tagihan "${sub.service_name}" dibayar. Pengeluaran otomatis dicatat dan jatuh tempo diperbarui.`);
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal mencatat pembayaran langganan.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleToggleSubscriptionStatus = async (subId: number, currentActive: boolean) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: updateErr } = await client
        .from('subscriptions')
        .update({ is_active: !currentActive })
        .eq('id', subId);
      if (updateErr) throw updateErr;
      await loadAllData(user);
      notify('Status tagihan diperbarui.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal mengubah status tagihan.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleDeleteSubscription = async (subId: number) => {
    if (!client || !user) return;
    setBusy(true);
    try {
      const { error: delErr } = await client.from('subscriptions').delete().eq('id', subId);
      if (delErr) throw delErr;
      await loadAllData(user);
      notify('Tagihan dihapus.');
    } catch (err: unknown) {
      notify(err instanceof Error ? err.message : 'Gagal menghapus tagihan.', true);
    } finally {
      setBusy(false);
    }
  };

  const handleSignOut = async () => {
    if (!client) return;
    const { error: signOutError } = await client.auth.signOut();
    if (signOutError) notify(signOutError.message, true);
  };

  return (
    <div className="flex h-screen w-screen overflow-hidden bg-[#f8f9fa]">
      {supabase && session && user && (
        <>
          <div className="shrink-0">
            <Sidebar
              activeTab={activeTab}
              onSelectTab={setActiveTab}
              user={user}
              displayName={displayName}
              userEmail={user.email}
              onSignOut={handleSignOut}
              open={sidebarOpen}
              onClose={() => setSidebarOpen(false)}
            />
          </div>
          {sidebarOpen && (
            <button
              type="button"
              className="sidebar-overlay"
              aria-label="Tutup menu navigasi"
              onClick={() => setSidebarOpen(false)}
            />
          )}
        </>
      )}

      <div
        className="app-main flex-1 flex flex-col h-full min-h-0 overflow-hidden"
        style={supabase && session && user ? undefined : { marginLeft: 0 }}
      >
      {supabase && session && user && (
        <Navbar
          user={user}
          displayName={displayName}
          userEmail={user.email}
          notifications={[]}
          onOpenMenu={() => setSidebarOpen(true)}
          onSignOut={handleSignOut}
        />
      )}

      {message && (
        <div className={`notice ${error ? 'error' : ''}`} role="status" aria-live="polite">
          <span>{message}</span>
          <button className="text-button btn-sm" onClick={() => setMessage('')} type="button">
            ✕
          </button>
        </div>
      )}

      <div className="flex-1 min-h-0 overflow-hidden flex flex-col">
      {/* Jika Supabase Belum Dikonfigurasi */}
      {!supabase && (
        <div className="app-content flex-1 overflow-y-auto">
        <section className="panel">
          <h2>Konfigurasi Supabase Belum Terhubung</h2>
          <p>
            Pastikan file <code>.env.local</code> telah dibuat dan diisi sesuai dengan <code>.env.example</code>,
            kemudian jalankan SQL dari <code>supabase.sql</code> di SQL Editor Supabase Anda.
          </p>
        </section>
        </div>
      )}

      {/* Jika Belum Login */}
      {supabase && !session && (
        <div className="app-content flex-1 overflow-y-auto">
        <section className="panel">
          <div className="panel-head">
            <div>
              <h2>{signup ? 'Daftar Akun Baru' : 'Masuk ke DOMAS'}</h2>
              <p className="muted">
                {signup
                  ? 'Mulai kelola keuangan Anda secara rapi dan transparan.'
                  : 'Silakan masuk menggunakan akun terdaftar Anda.'}
              </p>
            </div>
            <button
              className="text-button"
              onClick={() => setSignup(!signup)}
              type="button"
            >
              {signup ? 'Sudah punya akun? Masuk' : 'Belum punya akun? Daftar'}
            </button>
          </div>

          <form onSubmit={submitAuth} className="form">
            <label>
              Email
              <input name="email" type="email" autoComplete="email" placeholder="nama@kampus.ac.id" required />
            </label>

            <label>
              Kata Sandi
              <input
                name="password"
                type="password"
                autoComplete={signup ? 'new-password' : 'current-password'}
                minLength={8}
                placeholder="Minimal 8 karakter"
                required
              />
            </label>

            {signup && (
              <label>
                Nama Lengkap / Panggilan
                <input name="name" autoComplete="name" maxLength={100} placeholder="Nama Anda" required />
              </label>
            )}

            <button className="primary" disabled={busy} type="submit">
              {busy ? 'Memproses…' : signup ? 'Daftar Sekarang' : 'Masuk'}
            </button>
          </form>
        </section>
        </div>
      )}

      {/* Jika Sudah Login */}
      {supabase && session && user && (
        <>
          {activeTab === 'dashboard' && (
            <DashboardView
              transactions={transactions}
              budgets={budgets}
              subscriptions={subscriptions}
              splitBills={splitBills}
              userName={displayName}
              onNavigate={setActiveTab}
            />
          )}

          {activeTab !== 'dashboard' && (
            <div className="app-content flex-1 overflow-y-auto">
          {activeTab === 'transactions' && (
            <TransactionsView
              categories={categories}
              transactions={transactions}
              budgets={budgets}
              busy={busy}
              onAddTransaction={handleAddTransaction}
              onDeleteTransaction={handleDeleteTransaction}
              onRefresh={() => loadAllData(user)}
            />
          )}

          {activeTab === 'budgets' && (
            <BudgetsView
              budgets={budgets}
              categories={categories}
              busy={busy}
              onSetBudget={handleSetBudget}
              onDeleteBudget={handleDeleteBudget}
            />
          )}

          {activeTab === 'shopping' && (
            <ShoppingListView
              shoppingLists={shoppingLists}
              categories={categories}
              busy={busy}
              onCreateList={handleCreateShoppingList}
              onAddItem={handleAddShoppingItem}
              onMarkPurchased={handleMarkPurchased}
              onDeleteItem={handleDeleteShoppingItem}
              onDeleteList={handleDeleteShoppingList}
            />
          )}

          {activeTab === 'split_bill' && (
            <SplitBillView
              splitBills={splitBills}
              busy={busy}
              onCreateBill={handleCreateSplitBill}
              onConfirmPayment={handleConfirmSplitBillPayment}
              onSettleBill={handleSettleSplitBill}
              onDeleteBill={handleDeleteSplitBill}
            />
          )}

          {activeTab === 'subscriptions' && (
            <SubscriptionsView
              subscriptions={subscriptions}
              categories={categories}
              busy={busy}
              onAddSubscription={handleAddSubscription}
              onConfirmPayment={handleConfirmSubscriptionPayment}
              onToggleStatus={handleToggleSubscriptionStatus}
              onDeleteSubscription={handleDeleteSubscription}
            />
          )}
            </div>
          )}
        </>
      )}
      </div>
      </div>
    </div>
  );
}
