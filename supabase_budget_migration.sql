-- Migration SQL: Perbaikan Cara Kerja Anggaran DOMAS
-- Jalankan di Supabase SQL Editor sekali pada project yang sudah berjalan.
-- Perubahan:
-- 1. public.budgets mendukung nama anggaran (`name`), `category_id` opsional, dan multi-anggaran per periode.
-- 2. public.transactions & public.shopping_lists mendukung kolom opsional `budget_id`.
-- 3. RPC record_transaction_with_account, update_transaction_with_account, dan mark_shopping_item_purchased
--    mendukung parameter opsional `p_budget_id`.

-- 1) Tabel public.budgets
alter table public.budgets
  add column if not exists name varchar(100) not null default '';

alter table public.budgets
  alter column category_id drop not null;

alter table public.budgets
  drop constraint if exists uq_user_category_period;

-- Backfill nama anggaran lama dari nama kategori bila masih kosong
update public.budgets b
set name = coalesce(c.name, 'Anggaran')
from public.categories c
where b.category_id = c.id
  and coalesce(trim(b.name), '') = '';

-- Perbarui RLS policy budgets_owner agar mendukung category_id null
drop policy if exists budgets_owner on public.budgets;
create policy budgets_owner on public.budgets for all to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and (
      category_id is null
      or exists (
        select 1 from public.categories c
        where c.id = category_id
          and (c.user_id is null or c.user_id = (select auth.uid()))
      )
    )
  );

-- 2) Tabel public.transactions & public.shopping_lists
alter table public.transactions
  add column if not exists budget_id bigint references public.budgets(id) on delete set null;

create index if not exists idx_transactions_budget_id
  on public.transactions(budget_id);

alter table public.shopping_lists
  add column if not exists budget_id bigint references public.budgets(id) on delete set null;

drop policy if exists shopping_lists_owner on public.shopping_lists;
create policy shopping_lists_owner on public.shopping_lists for all to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.categories c
      where c.id = category_id
        and (c.user_id is null or c.user_id = (select auth.uid()))
    )
    and (
      budget_id is null
      or exists (
        select 1 from public.budgets b
        where b.id = budget_id
          and b.user_id = (select auth.uid())
      )
    )
  );

-- Perbarui RLS policy transactions_owner agar memvalidasi kepemilikan budget_id
drop policy if exists transactions_owner on public.transactions;
create policy transactions_owner on public.transactions for all to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.categories c
      where c.id = category_id
        and c.type = transactions.type
        and (c.user_id is null or c.user_id = (select auth.uid()))
    )
    and (
      budget_id is null
      or exists (
        select 1 from public.budgets b
        where b.id = budget_id
          and b.user_id = (select auth.uid())
      )
    )
  );

-- 3) RPC record_transaction_with_account (+ p_budget_id opsional)
drop function if exists public.record_transaction_with_account(bigint, text, numeric, date, text, bigint, text, text);
create or replace function public.record_transaction_with_account(
  p_category_id bigint,
  p_type text,
  p_amount numeric,
  p_transaction_date date default current_date,
  p_description text default null,
  p_account_id bigint default null,
  p_source text default 'manual',
  p_reference_id text default null,
  p_budget_id bigint default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_tx public.transactions;
  v_delta numeric;
  v_new_balance numeric;
  v_budget_id bigint;
begin
  if v_user_id is null then
    raise exception 'Sesi pengguna tidak aktif.';
  end if;

  if p_amount is null or p_amount <= 0 then
    raise exception 'Nominal transaksi harus lebih dari 0.';
  end if;

  if p_type not in ('income', 'expense') then
    raise exception 'Tipe transaksi tidak valid.';
  end if;

  if not exists (
    select 1 from public.categories c
    where c.id = p_category_id
      and c.type = p_type
      and (c.user_id is null or c.user_id = v_user_id)
  ) then
    raise exception 'Kategori tidak valid atau tidak sesuai tipe transaksi.';
  end if;

  v_budget_id := case when p_type = 'expense' then p_budget_id else null end;
  if v_budget_id is not null and not exists (
    select 1 from public.budgets b
    where b.id = v_budget_id and b.user_id = v_user_id
  ) then
    raise exception 'Anggaran yang dipilih tidak ditemukan.';
  end if;

  if p_account_id is not null then
    v_delta := case when p_type = 'income' then p_amount else -p_amount end;
    update public.accounts a
    set balance = a.balance + v_delta,
        updated_at = now()
    where a.id = p_account_id
      and a.user_id = v_user_id
      and (a.balance + v_delta) >= 0
    returning a.balance into v_new_balance;

    if not found then
      raise exception 'Saldo akun kas tidak mencukupi atau akun tidak ditemukan.';
    end if;
  end if;

  insert into public.transactions (
    user_id, category_id, account_id, budget_id, type, amount,
    transaction_date, description, source, reference_id
  ) values (
    v_user_id, p_category_id, p_account_id, v_budget_id, p_type, p_amount,
    coalesce(p_transaction_date, current_date), p_description,
    coalesce(p_source, 'manual'), p_reference_id
  )
  returning * into v_tx;

  return jsonb_build_object(
    'transaction', to_jsonb(v_tx),
    'account_balance', v_new_balance
  );
end;
$$;

revoke all on function public.record_transaction_with_account(bigint, text, numeric, date, text, bigint, text, text, bigint) from public;
grant execute on function public.record_transaction_with_account(bigint, text, numeric, date, text, bigint, text, text, bigint) to authenticated;

-- 4) RPC update_transaction_with_account (+ p_budget_id opsional)
drop function if exists public.update_transaction_with_account(bigint, bigint, text, numeric, date, text, bigint);
create or replace function public.update_transaction_with_account(
  p_transaction_id bigint,
  p_category_id bigint,
  p_type text,
  p_amount numeric,
  p_transaction_date date,
  p_description text default null,
  p_account_id bigint default null,
  p_budget_id bigint default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_old public.transactions;
  v_tx public.transactions;
  v_old_reverse numeric;
  v_new_apply numeric;
  v_budget_id bigint;
begin
  if v_user_id is null then
    raise exception 'Sesi pengguna tidak aktif.';
  end if;

  select * into v_old
  from public.transactions t
  where t.id = p_transaction_id and t.user_id = v_user_id
  for update;

  if not found then
    raise exception 'Transaksi tidak ditemukan.';
  end if;

  if p_amount is null or p_amount <= 0 then
    raise exception 'Nominal transaksi harus lebih dari 0.';
  end if;

  if not exists (
    select 1 from public.categories c
    where c.id = p_category_id
      and c.type = p_type
      and (c.user_id is null or c.user_id = v_user_id)
  ) then
    raise exception 'Kategori tidak valid atau tidak sesuai tipe transaksi.';
  end if;

  v_budget_id := case when p_type = 'expense' then p_budget_id else null end;
  if v_budget_id is not null and not exists (
    select 1 from public.budgets b
    where b.id = v_budget_id and b.user_id = v_user_id
  ) then
    raise exception 'Anggaran yang dipilih tidak ditemukan.';
  end if;

  if v_old.account_id is not null then
    v_old_reverse := case when v_old.type = 'income' then -v_old.amount else v_old.amount end;
    update public.accounts a
    set balance = a.balance + v_old_reverse,
        updated_at = now()
    where a.id = v_old.account_id and a.user_id = v_user_id;
  end if;

  if p_account_id is not null then
    v_new_apply := case when p_type = 'income' then p_amount else -p_amount end;
    update public.accounts a
    set balance = a.balance + v_new_apply,
        updated_at = now()
    where a.id = p_account_id
      and a.user_id = v_user_id
      and (a.balance + v_new_apply) >= 0;

    if not found then
      raise exception 'Saldo akun kas tidak mencukupi atau akun tidak ditemukan.';
    end if;
  end if;

  update public.transactions
  set category_id = p_category_id,
      account_id = p_account_id,
      budget_id = v_budget_id,
      type = p_type,
      amount = p_amount,
      transaction_date = coalesce(p_transaction_date, transaction_date),
      description = p_description,
      updated_at = now()
  where id = p_transaction_id and user_id = v_user_id
  returning * into v_tx;

  return jsonb_build_object('transaction', to_jsonb(v_tx));
end;
$$;

revoke all on function public.update_transaction_with_account(bigint, bigint, text, numeric, date, text, bigint, bigint) from public;
grant execute on function public.update_transaction_with_account(bigint, bigint, text, numeric, date, text, bigint, bigint) to authenticated;

-- 5) RPC mark_shopping_item_purchased (+ p_budget_id & override opsional)
drop function if exists public.mark_shopping_item_purchased(bigint, numeric, bigint);
drop function if exists public.mark_shopping_item_purchased(bigint, numeric, bigint, bigint);
create or replace function public.mark_shopping_item_purchased(
  p_item_id bigint,
  p_actual_price numeric default null,
  p_account_id bigint default null,
  p_budget_id bigint default null,
  p_override_account boolean default false,
  p_override_budget boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_item public.shopping_items;
  v_list public.shopping_lists;
  v_price numeric;
  v_account_id bigint;
  v_budget_id bigint;
  v_new_balance numeric;
  v_tx public.transactions;
begin
  if v_user_id is null then
    raise exception 'Sesi pengguna tidak aktif.';
  end if;

  select i.* into v_item
  from public.shopping_items i
  join public.shopping_lists l on l.id = i.shopping_list_id
  where i.id = p_item_id and l.user_id = v_user_id
  for update of i;

  if not found then
    raise exception 'Item daftar belanja tidak ditemukan.';
  end if;

  if v_item.is_purchased then
    return jsonb_build_object(
      'already_purchased', true,
      'item', to_jsonb(v_item)
    );
  end if;

  select * into v_list
  from public.shopping_lists l
  where l.id = v_item.shopping_list_id and l.user_id = v_user_id;

  v_price := coalesce(p_actual_price, v_item.estimated_price);
  if v_price is null or v_price <= 0 then
    raise exception 'Harga aktual harus lebih besar dari 0.';
  end if;

  v_account_id := case when p_override_account then p_account_id else coalesce(p_account_id, v_list.account_id) end;
  v_budget_id := case when p_override_budget then p_budget_id else coalesce(p_budget_id, v_list.budget_id) end;

  if v_budget_id is not null and not exists (
    select 1 from public.budgets b where b.id = v_budget_id and b.user_id = v_user_id
  ) then
    raise exception 'Anggaran yang dipilih tidak ditemukan.';
  end if;

  if v_account_id is not null then
    update public.accounts a
    set balance = a.balance - v_price,
        updated_at = now()
    where a.id = v_account_id
      and a.user_id = v_user_id
      and (a.balance - v_price) >= 0
    returning a.balance into v_new_balance;

    if not found then
      raise exception 'Saldo akun kas tidak mencukupi atau akun tidak ditemukan.';
    end if;
  end if;

  update public.shopping_items
  set actual_price = v_price,
      is_purchased = true,
      purchased_at = now()
  where id = v_item.id
  returning * into v_item;

  insert into public.transactions (
    user_id, category_id, account_id, budget_id, type, amount,
    transaction_date, description, source, reference_id
  ) values (
    v_user_id, v_list.category_id, v_account_id, v_budget_id, 'expense', v_price,
    current_date, 'Belanja: ' || v_item.name, 'shopping_list', v_item.id::text
  )
  returning * into v_tx;

  return jsonb_build_object(
    'already_purchased', false,
    'item', to_jsonb(v_item),
    'transaction', to_jsonb(v_tx),
    'account_balance', v_new_balance
  );
end;
$$;

revoke all on function public.mark_shopping_item_purchased(bigint, numeric, bigint, bigint, boolean, boolean) from public;
grant execute on function public.mark_shopping_item_purchased(bigint, numeric, bigint, bigint, boolean, boolean) to authenticated;
