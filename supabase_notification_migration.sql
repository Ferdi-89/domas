-- INISIATOR / Supabase migration: dukungan sumber transaksi 'notification'
-- (auto-catat dari notifikasi Android BRImo, GoPay, DANA, ShopeePay).
-- Jalankan sekali di Supabase SQL Editor setelah supabase.sql +
-- supabase_budget_migration.sql. Idempoten (aman dijalankan ulang).
--
-- 1) Izinkan source = 'notification' pada public.transactions.
--    Nama constraint mengikuti default PostgreSQL dari CHECK inline
--    di supabase.sql (transactions_source_check).
alter table public.transactions
  drop constraint if exists transactions_source_check;

alter table public.transactions
  add constraint transactions_source_check
  check (source in ('manual', 'shopping_list', 'split_bill', 'subscription', 'notification'));

-- 2) Dedup anti-dobel transaksi notifikasi per pengguna.
--    reference_id diisi hash dedup parser (wallet+arah+nominal+bucket 2 menit,
--    contoh: nf_gopay_expense_25000_12345678). Index parsial hanya untuk
--    source='notification' agar reference_id sumber lain (shopping_list,
--    split_bill, subscription) tidak ikut dibatasi.
create unique index if not exists uq_transactions_user_notification_reference
  on public.transactions (user_id, reference_id)
  where source = 'notification' and reference_id is not null;
