begin;

-- Realtime only sends rows that the signed-in owner can read.
grant select on public.stall_orders to authenticated;
drop policy if exists "stall owners can watch their orders" on public.stall_orders;
create policy "stall owners can watch their orders"
on public.stall_orders
for select
to authenticated
using (public.can_manage_storefront(stall_id));

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
    and not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'stall_orders'
    )
  then
    alter publication supabase_realtime add table public.stall_orders;
  end if;
end;
$$;

commit;
