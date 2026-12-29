begin;
create table public.domas_feedback (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references auth.users(id) on delete cascade,
 category text not null check(category in ('Masalah','Saran','Lainnya')),
 page text not null check(page ~ '^[a-z-]{1,32}$'),
 message text not null check(length(trim(message)) between 1 and 2000),
 created_at timestamptz not null default now()
);
alter table public.domas_feedback enable row level security;
revoke all on public.domas_feedback from public,anon,authenticated;
grant insert(user_id,category,page,message) on public.domas_feedback to authenticated;
create policy feedback_insert on public.domas_feedback for insert to authenticated with check(user_id=auth.uid());
commit;
