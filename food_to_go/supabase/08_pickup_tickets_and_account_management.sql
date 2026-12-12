begin;

alter table public.orders
  add column if not exists ticket_number bigint generated always as identity;
create unique index if not exists orders_ticket_number_key
  on public.orders(ticket_number);

alter table public.stall_orders
  add column if not exists hidden_by_customer boolean not null default false,
  add column if not exists hidden_by_stall boolean not null default false;
alter table public.stall_orders drop constraint if exists stall_orders_status_check;
alter table public.stall_orders add constraint stall_orders_status_check
  check (status in ('placed', 'preparing', 'ready', 'completed', 'cancelled'));

create or replace function public.place_numbered_food_order(p_items jsonb, p_payment_method text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  result jsonb;
  number bigint;
begin
  result := public.place_food_order(p_items, p_payment_method);
  select ticket_number into strict number from public.orders
  where id = (result ->> 'order_id')::uuid and user_id = auth.uid();
  return result || jsonb_build_object('ticket_number', number);
end;
$$;

create or replace function public.list_pickup_tickets(p_stall_id text default null)
returns table (
  order_id uuid, stall_name text, created_at timestamptz,
  payment_method text, status text, items jsonb, ticket_number bigint
)
language sql stable security definer set search_path = ''
as $$
  select t.order_id, t.stall_name, t.created_at, t.payment_method,
    t.status, t.items, o.ticket_number
  from public.list_pickup_orders(p_stall_id) t
  join public.orders o on o.id = t.order_id
  left join public.stall_orders s on s.order_id = t.order_id
    and s.stall_id = t.items -> 0 ->> 'stall_id'
  where case when p_stall_id is null then not coalesce(s.hidden_by_customer, false)
    else not coalesce(s.hidden_by_stall, false) end
  order by t.created_at desc, t.order_id, t.stall_name;
$$;

create or replace function public.manage_pickup_ticket(
  p_order_id uuid, p_stall_id text, p_action text, p_as_staff boolean
)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null or p_as_staff is null or not coalesce(
    case when p_as_staff then public.can_manage_storefront(p_stall_id)
      else exists (
        select 1 from public.orders o where o.id = p_order_id and o.user_id = auth.uid()
      )
    end, false
  ) then
    raise exception 'You cannot change this ticket.';
  end if;

  if p_action = 'cancel' then
    update public.stall_orders set status = 'cancelled'
    where order_id = p_order_id and stall_id = p_stall_id
      and (status = 'placed' or (p_as_staff and status in ('preparing', 'ready')));
  elsif p_action = 'hide' then
    update public.stall_orders
    set hidden_by_customer = hidden_by_customer or not p_as_staff,
        hidden_by_stall = hidden_by_stall or p_as_staff
    where order_id = p_order_id and stall_id = p_stall_id
      and status in ('completed', 'cancelled');
  else
    raise exception 'Invalid ticket action.';
  end if;

  if not found then
    raise exception 'This ticket changed. Refresh and try again.';
  end if;
end;
$$;

create or replace function public.list_managed_accounts(p_search text default '', p_offset integer default 0)
returns table (user_id uuid, email text, account_type text)
language sql stable security definer set search_path = ''
as $$
  select u.id, coalesce(u.email, ''), coalesce(
    u.raw_app_meta_data ->> 'account_type',
    u.raw_user_meta_data ->> 'requested_account_type', 'regular')
  from auth.users u
  where public.is_food_to_go_admin()
    and strpos(lower(coalesce(u.email, '')), lower(trim(coalesce(p_search, '')))) > 0
  order by lower(coalesce(u.email, '')), u.id
  limit 50 offset greatest(coalesce(p_offset, 0), 0);
$$;

create or replace function public.delete_managed_account(p_user_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
begin
  -- Serialize deletions so two administrators cannot delete each other.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('food_to_go.delete_managed_account', 0)
  );
  if not public.is_food_to_go_admin() then
    raise exception 'Administrator access is required.';
  end if;
  if p_user_id = actor then
    raise exception 'Use another administrator account to delete this account.';
  end if;
  -- Preserve uploaded files and transfer only their ownership metadata.
  update storage.objects
  set owner_id = case
        when owner_id = p_user_id::text or owner_id is null then actor::text
        else owner_id end,
      owner = case when owner = p_user_id then actor else owner end
  where owner_id = p_user_id::text or owner = p_user_id;

  delete from auth.users where id = p_user_id;
  if not found then
    raise exception 'This account is already gone.';
  end if;
end;
$$;

revoke all on function public.place_numbered_food_order(jsonb, text),
  public.list_pickup_tickets(text), public.manage_pickup_ticket(uuid, text, text, boolean),
  public.list_managed_accounts(text, integer), public.delete_managed_account(uuid)
  from public, anon;
grant execute on function public.place_numbered_food_order(jsonb, text),
  public.list_pickup_tickets(text), public.manage_pickup_ticket(uuid, text, text, boolean),
  public.list_managed_accounts(text, integer), public.delete_managed_account(uuid)
  to authenticated;

notify pgrst, 'reload schema';
commit;
