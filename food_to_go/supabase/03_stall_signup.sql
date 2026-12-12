begin;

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

revoke all on function public.list_named_storefront_requests() from public, anon;
revoke all on function public.approve_requested_storefront(uuid, text) from public, anon;
grant execute on function public.list_named_storefront_requests() to authenticated;
grant execute on function public.approve_requested_storefront(uuid, text) to authenticated;

commit;
