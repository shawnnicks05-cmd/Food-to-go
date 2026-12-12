begin;

alter table public.food_items
  add column if not exists category text not null default 'Uncategorized';
grant insert (category), update (category) on public.food_items to authenticated;

create or replace function public.is_food_to_go_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from auth.users
    where id = auth.uid() and raw_app_meta_data ->> 'account_type' = 'admin'
  );
$$;
revoke all on function public.is_food_to_go_admin() from public, anon;
grant execute on function public.is_food_to_go_admin() to authenticated;

-- Refresh approval checks and include legacy owners whose assignments need repair.
create or replace function public.list_pending_food_stall_accounts()
returns table (user_id uuid, email text, created_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from auth.users
    where id = auth.uid() and raw_app_meta_data ->> 'account_type' = 'admin'
  ) then
    raise exception 'Administrator access is required.';
  end if;

  return query
    select u.id, u.email::text, u.created_at
    from auth.users as u
    left join public.food_stalls as s
      on s.id = u.raw_app_meta_data ->> 'storefront_id'
    where u.raw_app_meta_data ->> 'account_type' is distinct from 'admin'
      and (
        u.raw_user_meta_data ->> 'requested_account_type' = 'foodstall'
        or u.raw_app_meta_data ->> 'account_type' = 'foodstall'
      )
      and (
        u.raw_app_meta_data ->> 'account_type' is distinct from 'foodstall'
        or s.id is null
        or exists (
          select 1 from auth.users as other
          where other.id <> u.id
            and other.raw_app_meta_data ->> 'account_type' = 'foodstall'
            and other.raw_app_meta_data ->> 'storefront_id' = s.id
        )
      )
    order by u.created_at;
end;
$$;

create or replace function public.list_available_storefront_ids()
returns setof text
language sql stable security definer
set search_path = ''
as $$
  select s.id
  from public.food_stalls as s
  where exists (
    select 1 from auth.users
    where id = auth.uid() and raw_app_meta_data ->> 'account_type' = 'admin'
  ) and not exists (
      select 1 from auth.users as u
      where u.raw_app_meta_data ->> 'account_type' = 'foodstall'
        and u.raw_app_meta_data ->> 'storefront_id' = s.id
    );
$$;
revoke all on function public.list_available_storefront_ids() from public, anon;
grant execute on function public.list_available_storefront_ids() to authenticated;

create or replace function public.approve_food_stall_account(
  p_user_id uuid,
  p_stall_id text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from auth.users
    where id = auth.uid() and raw_app_meta_data ->> 'account_type' = 'admin'
  ) then
    raise exception 'Administrator access is required.';
  end if;

  perform 1 from public.food_stalls where id = p_stall_id for update;
  if not found then
    raise exception 'The selected storefront does not exist.';
  end if;

  if exists (
    select 1 from auth.users as u
    where u.id <> p_user_id
      and u.raw_app_meta_data ->> 'account_type' = 'foodstall'
      and u.raw_app_meta_data ->> 'storefront_id' = p_stall_id
  ) then
    raise exception 'This storefront is already assigned. Choose another storefront.';
  end if;

  update auth.users as target
    set raw_app_meta_data =
      coalesce(raw_app_meta_data, '{}'::jsonb) ||
      jsonb_build_object(
        'account_type', 'foodstall',
        'storefront_id', p_stall_id
      )
    where id = p_user_id
      and (
        raw_user_meta_data ->> 'requested_account_type' = 'foodstall'
        or raw_app_meta_data ->> 'account_type' = 'foodstall'
      )
      and raw_app_meta_data ->> 'account_type' is distinct from 'admin'
      and (
        raw_app_meta_data ->> 'account_type' is distinct from 'foodstall'
        or not exists (
          select 1 from public.food_stalls as current_stall
          where current_stall.id = target.raw_app_meta_data ->> 'storefront_id'
            and not exists (
              select 1 from auth.users as other
              where other.id <> p_user_id
                and other.raw_app_meta_data ->> 'account_type' = 'foodstall'
                and other.raw_app_meta_data ->> 'storefront_id' = current_stall.id
            )
        )
      );

  if not found then
    raise exception 'The pending Food Stall account was not found.';
  end if;
end;
$$;

revoke all on function public.list_pending_food_stall_accounts()
  from public, anon, authenticated;
revoke all on function public.approve_food_stall_account(uuid, text)
  from public, anon, authenticated;
grant execute on function public.list_pending_food_stall_accounts()
  to authenticated;
grant execute on function public.approve_food_stall_account(uuid, text)
  to authenticated;

-- Return storefront names with their IDs, directly from the current catalog.
create or replace function public.list_available_storefronts()
returns table (id text, name text)
language sql stable security definer
set search_path = ''
as $$
  select s.id, s.name
  from public.food_stalls s
  where public.is_food_to_go_admin()
    and s.id in (select public.list_available_storefront_ids())
  order by s.name, s.id;
$$;

-- Creation and approval succeed together or roll back together.
create or replace function public.approve_with_new_storefront(
  p_user_id uuid, p_name text
)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  new_id text := gen_random_uuid()::text;
  stall_name text := trim(p_name);
begin
  if not public.is_food_to_go_admin() then
    raise exception 'Administrator access is required.';
  end if;
  if stall_name is null or char_length(stall_name) not between 1 and 80 then
    raise exception 'Enter a storefront name of 1 to 80 characters.';
  end if;

  -- Serialize duplicate-name checks for newly created storefronts.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(lower(stall_name), 0));
  if exists (select 1 from public.food_stalls where lower(trim(name)) = lower(stall_name)) then
    raise exception 'A storefront with that name already exists. Choose it from the list if available.';
  end if;
  insert into public.food_stalls (id, name) values (new_id, stall_name);
  perform public.approve_food_stall_account(p_user_id, new_id);
end;
$$;

create or replace function public.list_storefront_requests()
returns table (user_id uuid, email text, created_at timestamptz, needs_review boolean)
language sql stable security definer
set search_path = ''
as $$
  select pending.user_id, pending.email, pending.created_at,
    coalesce(u.raw_app_meta_data ->> 'account_type' = 'foodstall', false)
  from public.list_pending_food_stall_accounts() pending
  join auth.users u on u.id = pending.user_id
  where public.is_food_to_go_admin();
$$;

create table if not exists public.student_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  stall_id text references public.food_stalls(id) on delete set null,
  kind text not null check (kind in ('Report', 'Concern')),
  subject text not null check (char_length(trim(subject)) between 1 and 100),
  description text not null check (char_length(trim(description)) between 1 and 2000),
  status text not null default 'New' check (status in ('New', 'Reviewed', 'Resolved')),
  created_at timestamptz not null default now()
);
alter table public.student_feedback enable row level security;
revoke all on public.student_feedback from public, anon, authenticated;
grant insert (stall_id, kind, subject, description) on public.student_feedback to authenticated;
grant update (status) on public.student_feedback to authenticated;
grant select on public.student_feedback to authenticated;

drop policy if exists "Students can submit feedback" on public.student_feedback;
create policy "Students can submit feedback" on public.student_feedback
for insert to authenticated with check (
  user_id = (select auth.uid())
  and coalesce(auth.jwt() -> 'app_metadata' ->> 'account_type', 'regular') = 'regular'
  and coalesce(auth.jwt() -> 'user_metadata' ->> 'requested_account_type', 'regular') <> 'foodstall'
);
drop policy if exists "Admins can read feedback" on public.student_feedback;
create policy "Admins can read feedback" on public.student_feedback
for select to authenticated using ((select public.is_food_to_go_admin()));
drop policy if exists "Admins can update feedback" on public.student_feedback;
create policy "Admins can update feedback" on public.student_feedback
for update to authenticated using ((select public.is_food_to_go_admin()))
with check ((select public.is_food_to_go_admin()));

create or replace function public.favorite_dashboard()
returns jsonb
language sql stable security definer
set search_path = ''
as $$
  with counts as (
    select s.id as stall_id, s.name as stall_name, i.id as food_id, i.name as food_name,
           coalesce(nullif(trim(i.category), ''), 'Uncategorized') as category,
           count(*) as saves
    from public.favorites f
    join public.food_items i on i.id = f.food_item_id
    join public.food_stalls s on s.id = i.stall_id
    group by s.id, i.id
  ), top_foods as (
    select * from counts order by saves desc, food_name, food_id limit 3
  ), category_counts as (
    select stall_id, stall_name, category, sum(saves) as saves
    from counts group by stall_id, stall_name, category
  ), top_categories as (
    select distinct on (stall_id) stall_name, category, saves
    from category_counts order by stall_id, saves desc, category
  )
  select jsonb_build_object(
    'foods', coalesce((select jsonb_agg(to_jsonb(f) order by saves desc, food_name, food_id) from top_foods f), '[]'),
    'categories', coalesce((select jsonb_agg(to_jsonb(c) order by stall_name, category) from top_categories c), '[]')
  )
  where public.is_food_to_go_admin();
$$;

create table if not exists public.product_notification_reads (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  food_item_id text not null references public.food_items(id) on delete cascade,
  primary key (user_id, food_item_id)
);
alter table public.product_notification_reads enable row level security;
revoke all on public.product_notification_reads from public, anon, authenticated;
grant select on public.product_notification_reads to authenticated;
grant insert (food_item_id) on public.product_notification_reads to authenticated;
drop policy if exists "Users read their product notification records" on public.product_notification_reads;
create policy "Users read their product notification records" on public.product_notification_reads
for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "Users mark their product notifications read" on public.product_notification_reads;
create policy "Users mark their product notifications read" on public.product_notification_reads
for insert to authenticated with check (user_id = (select auth.uid()));

revoke all on function public.list_available_storefronts() from public, anon;
revoke all on function public.approve_with_new_storefront(uuid, text) from public, anon;
revoke all on function public.list_storefront_requests() from public, anon;
revoke all on function public.favorite_dashboard() from public, anon;
grant execute on function public.list_available_storefronts() to authenticated;
grant execute on function public.approve_with_new_storefront(uuid, text) to authenticated;
grant execute on function public.list_storefront_requests() to authenticated;
grant execute on function public.favorite_dashboard() to authenticated;

commit;
