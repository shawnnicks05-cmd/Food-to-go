begin;

alter table public.food_items
  alter column solo_price drop not null,
  alter column meal_price drop not null;
do $$
begin
  if not exists (
    select 1 from pg_catalog.pg_constraint
    where conrelid = 'public.food_items'::regclass
      and conname = 'food_items_has_purchase_option'
  ) then
    alter table public.food_items add constraint food_items_has_purchase_option
      check (solo_price is not null or meal_price is not null);
  end if;
end;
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
    if v_unit_price is null then
      raise exception 'An option in your cart is no longer offered. Update your cart and try again.';
    end if;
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
      'name', i.food_name, 'food_id', i.food_item_id, 'stall_id', i.stall_id, 'type', i.purchase_type,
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

notify pgrst, 'reload schema';

commit;
