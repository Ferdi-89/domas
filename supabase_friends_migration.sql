-- Run after the existing Split Bill schema. All mutations go through domas_social.
begin;
alter table public.split_bills add column if not exists payment_info text;
alter table public.split_bills add column if not exists account_id bigint;
alter table public.split_bill_members add column if not exists friend_id uuid references auth.users(id) on delete set null;
create unique index if not exists one_friend_per_bill on public.split_bill_members(split_bill_id,friend_id);
create table public.domas_handles(
 uid uuid primary key references auth.users on delete cascade,
 handle text unique not null check(handle ~ '^[a-z0-9_]{3,24}$'),
 invite uuid unique, expires timestamptz);
create table public.domas_edges(
 sender uuid references public.domas_handles on delete cascade,
 recipient uuid references public.domas_handles on delete cascade,
 accepted boolean not null default false, check(sender<>recipient),
 primary key(sender,recipient));
create unique index domas_pair on public.domas_edges(least(sender,recipient), greatest(sender,recipient));
create table public.domas_blocks(
 actor uuid references public.domas_handles on delete cascade,
 target uuid references public.domas_handles on delete cascade,
 primary key(actor,target), check(actor<>target));
create table public.domas_inbox(
 id uuid primary key default gen_random_uuid(), request_id uuid not null,
 recipient uuid not null references public.domas_handles on delete cascade,
 bill uuid not null references public.split_bills on delete cascade,
 message text not null, seen boolean not null default false,
 created_at timestamptz not null default now(), unique(recipient,request_id));
alter table public.domas_handles enable row level security;
alter table public.domas_edges enable row level security;
alter table public.domas_blocks enable row level security;
alter table public.domas_inbox enable row level security;
revoke all on public.domas_handles,public.domas_edges,public.domas_blocks,public.domas_inbox from anon,authenticated,public;
grant select on public.domas_inbox to authenticated;
create policy own_inbox on public.domas_inbox for select to authenticated using(recipient=auth.uid());
do $$ begin
 if exists(select from pg_publication where pubname='supabase_realtime' and not puballtables) then
 alter publication supabase_realtime add table public.domas_inbox;
 end if;
end $$;

create function public.domas_social(action text, args jsonb default '{}') returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 me uuid:=auth.uid(); peer uuid:=(args->>'peer')::uuid;
 bid uuid:=(args->>'bill')::uuid; mid bigint:=(args->>'member')::bigint;
 q text:=lower(trim(args->>'query')); mine text; result jsonb; token uuid; n int;
begin
 if me is null then raise exception 'Login diperlukan'; end if;
 select handle into mine from public.domas_handles where uid=me;
 if action='profile' then return jsonb_build_object('handle',mine); end if;
 if action='claim' then
  insert into public.domas_handles(uid,handle) values(me,q);
  return '{}'::jsonb;
 end if;
 if mine is null then raise exception 'Lengkapi username'; end if;
 if action='invite' then
  update public.domas_handles set invite=gen_random_uuid(),expires=now()+interval '24 hours'
   where uid=me returning invite into token;
  return jsonb_build_object('token',token);
 elsif action='search' then
  select jsonb_build_object('peer',h.uid,'handle',h.handle,'name',u.name) into result
  from public.domas_handles h join public.users u on u.id=h.uid join auth.users a on a.id=h.uid
  where h.uid<>me and ((args ? 'token' and h.invite=(args->>'token')::uuid and h.expires>now())
   or (not (args ? 'token') and case when position('@' in q)>1 then lower(a.email)=q else h.handle=ltrim(q,'@') end))
  and not exists(select from public.domas_blocks where (actor,target) in ((me,h.uid),(h.uid,me)));
  return coalesce(result,'{}');
 elsif action='list' then
  select jsonb_build_object('handle',mine,'people',coalesce(jsonb_agg(jsonb_build_object(
   'peer',h.uid,'name',u.name,'handle',h.handle,'state',r.state) order by h.handle),'[]'))
  into result from (
   select case when sender=me then recipient else sender end other,
    case when accepted then 'Teman' when sender=me then 'Terkirim' else 'Masuk' end state
    from public.domas_edges where me in (sender,recipient)
   union all select target,'Diblokir' from public.domas_blocks where actor=me
  ) r join public.domas_handles h on h.uid=r.other join public.users u on u.id=h.uid;
  return result;
 elsif action in ('request','accept','reject','block','unblock') then
  if peer is null or peer=me then raise exception 'Akun tidak valid'; end if;
  perform 1 from public.domas_handles where uid in (me,peer) order by uid for update;
  if action='block' then
   delete from public.domas_edges where (sender,recipient) in ((me,peer),(peer,me));
   insert into public.domas_blocks values(me,peer) on conflict do nothing;
  elsif action='unblock' then
   delete from public.domas_blocks where actor=me and target=peer;
  elsif exists(select from public.domas_blocks where (actor,target) in ((me,peer),(peer,me))) then
   raise exception 'Akun tidak tersedia';
  elsif action='request' then
   insert into public.domas_edges(sender,recipient) values(me,peer);
  elsif action='accept' then
   update public.domas_edges set accepted=true where sender=peer and recipient=me and not accepted;
  else
   delete from public.domas_edges where (sender,recipient) in ((peer,me),(me,peer)) and not accepted;
  end if;
  return '{}';
 elsif action='read' then
  update public.domas_inbox set seen=true where recipient=me and id=(args->>'id')::uuid;
  return '{}';
 elsif action='details' then
  select jsonb_build_object('title',b.title,'total',b.total_amount,'tax',b.tax_amount,'discount',b.discount_amount,
   'payment',b.payment_info,'members',(select jsonb_agg(jsonb_build_object('name',m.name,'amount',m.amount_owed,'paid',m.is_paid))
    from public.split_bill_members m where m.split_bill_id=b.id),
   'items',(select jsonb_agg(jsonb_build_object('name',i.name,'price',i.price,'qty',i.quantity,
    'people',(select string_agg(m.name,', ') from public.split_bill_item_assignments x join public.split_bill_members m
    on m.id=x.split_bill_member_id and m.split_bill_id=b.id where x.split_bill_item_id=i.id)))
    from public.split_bill_items i where i.split_bill_id=b.id))
   into result from public.split_bills b where b.id=bid
    and exists(select from public.domas_inbox where bill=bid and recipient=me)
    and exists(select from public.split_bill_members where split_bill_id=bid and friend_id=me)
    and exists(select from public.domas_edges where accepted and (sender,recipient) in ((me,b.user_id),(b.user_id,me)));
  if result is null then raise exception 'Tagihan tidak tersedia'; end if;
  return result;
 elsif action in ('link','send') then
  perform 1 from public.split_bills where id=bid and user_id=me and status='active' for update;
  if not found then raise exception 'Tagihan tidak aktif'; end if;
  if action='link' then
   update public.split_bill_members set friend_id=peer where id=mid and split_bill_id=bid and friend_id is null and not is_paid
    and exists(select from public.domas_edges where accepted and (sender,recipient) in ((me,peer),(peer,me)));
   if not found then raise exception 'Peserta tidak tersedia'; end if;
   return '{}';
  end if;
  insert into public.domas_inbox(request_id,recipient,bill,message)
   select (args->>'request')::uuid,m.friend_id,b.id,'@'||mine||' • '||b.title||' • Rp'||m.amount_owed
    from public.split_bills b join public.split_bill_members m on m.split_bill_id=b.id
    join public.domas_edges e on e.accepted and (e.sender,e.recipient) in ((me,m.friend_id),(m.friend_id,me))
    where b.id=bid and not m.is_paid and m.amount_owed>0 and (mid is null or m.id=mid)
    and m.friend_id in (select value::uuid from jsonb_array_elements_text(args->'targets'))
    and not exists(select from public.domas_blocks where (actor,target) in ((me,m.friend_id),(m.friend_id,me)))
    for share of m,e
   on conflict do nothing;
  select count(*) into n from public.domas_inbox
  where request_id=(args->>'request')::uuid and bill=bid;
  return jsonb_build_object('count',n);
 end if;
 raise exception 'Aksi tidak valid';
end $$;
revoke all on function public.domas_social(text,jsonb) from public,anon;
grant execute on function public.domas_social(text,jsonb) to authenticated;
commit;
