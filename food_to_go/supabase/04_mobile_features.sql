begin;

create table if not exists public.stall_request_declines (
  user_id uuid primary key references auth.users(id) on delete cascade,
  reason text not null check (char_length(trim(reason)) between 1 and 500)
);
alter table public.stall_request_declines enable row level security;
revoke all on public.stall_request_declines from public, anon, authenticated;

create or replace function public.list_named_storefront_requests()
returns table (
  user_id uuid, email text, created_at timestamptz, needs_review boolean,
  requested_name text
)
language sql stable security definer
set search_path = ''
as $$
  select r.user_id, r.email, r.created_at, r.needs_review,
    nullif(trim(u.raw_user_meta_data ->> 'requested_stall_name'), '')
  from public.list_storefront_requests() r
  join auth.users u on u.id = r.user_id
  where public.is_food_to_go_admin()
    and not exists (select 1 from public.stall_request_declines d where d.user_id = r.user_id)
  order by r.created_at, r.user_id;
$$;

create or replace function public.approve_requested_storefront(
  p_user_id uuid, p_expected_name text
)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  stall_name text;
  matching_ids text[];
  current_name text;
begin
  if not public.is_food_to_go_admin() then
    raise exception 'Administrator access is required.';
  end if;

  select trim(u.raw_user_meta_data ->> 'requested_stall_name') into stall_name
  from auth.users u where u.id = p_user_id;
  if stall_name is null or char_length(stall_name) not between 1 and 80 then
    raise exception 'Ask the applicant to save a stall name first.';
  end if;
  if stall_name is distinct from p_expected_name then
    raise exception 'The applicant changed the stall name. Review the updated request.';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(lower(stall_name), 0));

  select array_agg(id order by id) into matching_ids
  from public.food_stalls where lower(trim(name)) = lower(stall_name);

  if cardinality(matching_ids) = 1 then
    perform 1 from public.food_stalls where id = matching_ids[1] for update;
  end if;
  select trim(u.raw_user_meta_data ->> 'requested_stall_name') into current_name
  from auth.users u where u.id = p_user_id for update;
  if exists (select 1 from public.stall_request_declines where user_id = p_user_id) then
    raise exception 'This request was declined. The applicant must resubmit it.';
  end if;
  if current_name is distinct from stall_name then
    raise exception 'The applicant changed the stall name. Review the updated request.';
  end if;

  if cardinality(matching_ids) > 1 then
    raise exception 'More than one storefront has this name. Ask the applicant for a distinct name.';
  elsif cardinality(matching_ids) = 1 then
    perform public.approve_food_stall_account(p_user_id, matching_ids[1]);
  else
    perform public.approve_with_new_storefront(p_user_id, stall_name);
  end if;
end;
$$;

create or replace function public.decline_storefront_request(p_user_id uuid, p_reason text)
returns void
language plpgsql security definer
set search_path = ''
as $$
begin
  if not public.is_food_to_go_admin() then
    raise exception 'Administrator access is required.';
  end if;

  perform 1 from auth.users where id = p_user_id for update;
  if not exists (
    select 1 from public.list_storefront_requests() r where r.user_id = p_user_id
  ) then
    raise exception 'This request is no longer pending.';
  end if;

  insert into public.stall_request_declines (user_id, reason)
  values (p_user_id, nullif(trim(p_reason), ''))
  on conflict (user_id) do nothing;
  if not found then
    raise exception 'This request has already been declined.';
  end if;
end;
$$;

create or replace function public.my_storefront_decline_reason()
returns text
language sql stable security definer
set search_path = ''
as $$
  select reason from public.stall_request_declines where user_id = auth.uid();
$$;

create or replace function public.submit_storefront_request_name(p_name text)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  applicant uuid := auth.uid();
begin
  if p_name is null or char_length(trim(p_name)) not between 1 and 80 then
    raise exception 'Enter a stall name of 1 to 80 characters.';
  end if;

  perform 1 from auth.users u
  where u.id = applicant
    and u.raw_app_meta_data ->> 'account_type' is distinct from 'admin'
    and (u.raw_user_meta_data ->> 'requested_account_type' = 'foodstall'
      or u.raw_app_meta_data ->> 'account_type' = 'foodstall')
  for update;
  if not found or exists (
    select 1 from public.food_stalls s where public.can_manage_storefront(s.id)
  ) then
    raise exception 'Only pending stall applicants can resubmit a request.';
  end if;

  update auth.users
  set raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb)
    || jsonb_build_object('requested_stall_name', trim(p_name))
  where id = applicant;
  delete from public.stall_request_declines where user_id = applicant;
end;
$$;

revoke all on function public.decline_storefront_request(uuid, text) from public, anon;
revoke all on function public.my_storefront_decline_reason() from public, anon;
revoke all on function public.submit_storefront_request_name(text) from public, anon;
grant execute on function public.decline_storefront_request(uuid, text) to authenticated;
grant execute on function public.my_storefront_decline_reason() to authenticated;
grant execute on function public.submit_storefront_request_name(text) to authenticated;

alter table public.food_stalls
  add column if not exists orders_paused boolean not null default false,
  add column if not exists opens_at time,
  add column if not exists closes_at time,
  add column if not exists pickup_minutes integer not null default 15
    check (pickup_minutes between 1 and 180);
grant update (orders_paused, opens_at, closes_at, pickup_minutes) on public.food_stalls to authenticated;

create or replace function public.accepts_pickup_orders(stall public.food_stalls)
returns boolean
language sql stable
set search_path = ''
as $$
  select not stall.orders_paused and (
    stall.opens_at is null or stall.closes_at is null
    or case when stall.opens_at < stall.closes_at then
      local_now >= stall.opens_at and local_now < stall.closes_at
    else
      local_now >= stall.opens_at or local_now < stall.closes_at
    end
  )
  from (select (now() at time zone 'Asia/Manila')::time as local_now) clock;
$$;

create or replace function public.place_food_order(
  p_items jsonb,
  p_payment_method text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_order_id uuid;
  v_item jsonb;
  v_food public.food_items%rowtype;
  v_purchase_type text;
  v_quantity integer;
  v_unit_price numeric(10, 2);
  v_total numeric(10, 2) := 0;
  v_item_count integer := 0;
begin
  if v_user_id is null then
    raise exception 'Sign in before placing an order.';
  end if;

  if p_payment_method is null
    or p_payment_method not in ('Cash on Pickup', 'Pay at Stall') then
    raise exception 'Choose a supported payment method.';
  end if;

  if p_items is null
    or jsonb_typeof(p_items) is distinct from 'array'
    or jsonb_array_length(p_items) = 0 then
    raise exception 'Add items to your cart before placing an order.';
  end if;

  -- Lock menu rows in the same order for every checkout. Inserting order
  -- items updates these rows' order counts, so take the write lock upfront.
  perform 1
  from public.food_items
  where id in (select value ->> 'food_id' from jsonb_array_elements(p_items))
  order by id
  for no key update;

  perform 1
  from public.food_stalls
  where id in (
    select stall_id from public.food_items
    where id in (select value ->> 'food_id' from jsonb_array_elements(p_items))
  )
  order by id
  for share;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    if coalesce(v_item ->> 'food_id', '') = '' then
      raise exception 'An order item is missing its food ID.';
    end if;

    v_purchase_type := v_item ->> 'purchase_type';
    if v_purchase_type is null
      or v_purchase_type not in ('solo', 'meal') then
      raise exception 'An order item has an invalid purchase type.';
    end if;

    begin
      v_quantity := (v_item ->> 'quantity')::integer;
    exception when invalid_text_representation then
      raise exception 'An order item has an invalid quantity.';
    end;

    if v_quantity is null or v_quantity < 1 or v_quantity > 99 then
      raise exception 'Order quantities must be between 1 and 99.';
    end if;

    select * into v_food
      from public.food_items
      where id = v_item ->> 'food_id';

    if not found or not v_food.is_available then
      raise exception 'An item in your cart is no longer available.';
    end if;

    if not exists (
      select 1 from public.food_stalls s
      where s.id = v_food.stall_id and public.accepts_pickup_orders(s)
    ) then
      raise exception 'A stall in your cart is closed or has paused orders.';
    end if;

    v_unit_price := case
      when v_purchase_type = 'meal' then v_food.meal_price
      else v_food.solo_price
    end;
    v_total := v_total + v_unit_price * v_quantity;
    v_item_count := v_item_count + v_quantity;
  end loop;

  insert into public.orders (user_id, payment_method, total)
    values (v_user_id, p_payment_method, v_total)
    returning id into v_order_id;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_purchase_type := v_item ->> 'purchase_type';
    v_quantity := (v_item ->> 'quantity')::integer;

    select * into v_food
      from public.food_items
      where id = v_item ->> 'food_id';

    v_unit_price := case
      when v_purchase_type = 'meal' then v_food.meal_price
      else v_food.solo_price
    end;

    insert into public.stall_orders (order_id, stall_id)
    values (v_order_id, v_food.stall_id)
    on conflict do nothing;

    insert into public.order_items (
      order_id, stall_id, food_item_id, food_name, purchase_type, quantity, unit_price
    )
    values (
      v_order_id, v_food.stall_id, v_food.id, v_food.name, v_purchase_type, v_quantity,
      v_unit_price
    );
  end loop;

  return jsonb_build_object(
    'order_id', v_order_id,
    'total', v_total,
    'item_count', v_item_count
  );
end;
$$;

create or replace function public.list_pickup_orders(p_stall_id text default null)
returns table (
  order_id uuid, stall_name text, created_at timestamptz,
  payment_method text, status text, items jsonb
)
language sql stable security definer
set search_path = ''
as $$
  select o.id, coalesce(s.name, 'Storefront unavailable'), o.created_at,
    o.payment_method, coalesce(so.status, o.status),
    jsonb_agg(jsonb_build_object(
      'name', i.food_name, 'food_id', i.food_item_id, 'type', i.purchase_type,
      'quantity', i.quantity, 'subtotal', i.quantity * i.unit_price
    ) order by i.food_name, i.purchase_type)
  from public.orders o
  join public.order_items i on i.order_id = o.id
  left join public.stall_orders so on so.order_id = o.id and so.stall_id = i.stall_id
  left join public.food_stalls s on s.id = i.stall_id
  where (p_stall_id is null and o.user_id = auth.uid())
    or (i.stall_id = p_stall_id and public.can_manage_storefront(p_stall_id))
  group by o.id, i.stall_id, s.name, so.status
  order by o.created_at desc, o.id, i.stall_id;
$$;

alter table public.stall_orders add column if not exists completed_at timestamptz;

create or replace function public.record_stall_order_completion()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if new.status = 'completed' and old.status is distinct from new.status then
    new.completed_at := now();
  end if;
  return new;
end;
$$;
drop trigger if exists record_stall_order_completion on public.stall_orders;
create trigger record_stall_order_completion
before update of status on public.stall_orders
for each row execute function public.record_stall_order_completion();

create or replace function public.get_daily_stall_sales(p_stall_id text)
returns jsonb language sql stable security definer set search_path = ''
as $$
  with sales as (
    select i.order_id, i.food_name, i.quantity, i.quantity * i.unit_price as amount
    from public.stall_orders o
    join public.order_items i on i.order_id = o.order_id and i.stall_id = o.stall_id
    where o.stall_id = p_stall_id and o.status = 'completed'
      and (o.completed_at at time zone 'Asia/Manila')::date = (now() at time zone 'Asia/Manila')::date
  ), top_items as (
    select food_name, sum(quantity) as units from sales
    group by food_name order by units desc, food_name limit 3
  )
  select jsonb_build_object(
    'orders', (select count(distinct order_id) from sales),
    'total', (select coalesce(sum(amount), 0) from sales),
    'items', coalesce((select jsonb_agg(to_jsonb(t) order by units desc, food_name) from top_items t), '[]')
  ) where public.can_manage_storefront(p_stall_id);
$$;
revoke all on function public.get_daily_stall_sales(text) from public, anon;
grant execute on function public.get_daily_stall_sales(text) to authenticated;

notify pgrst, 'reload schema';

commit;
