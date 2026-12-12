begin;

-- Use a separate RPC so older signup scripts cannot restore the unfiltered list.
create or replace function public.list_open_storefront_requests()
returns table (
  user_id uuid, email text, created_at timestamptz, needs_review boolean,
  requested_name text
)
language sql stable security definer set search_path = ''
as $$
  select r.user_id, r.email, r.created_at, r.needs_review,
    nullif(trim(u.raw_user_meta_data ->> 'requested_stall_name'), '')
  from public.list_storefront_requests() r
  join auth.users u on u.id = r.user_id
  where public.is_food_to_go_admin()
    and not exists (
      select 1 from public.stall_request_declines d where d.user_id = r.user_id
    )
  order by r.created_at, r.user_id;
$$;

create or replace function public.decline_storefront_request(p_user_id uuid, p_reason text)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_food_to_go_admin() then
    raise exception 'Administrator access is required.';
  end if;
  if p_reason is null or char_length(trim(p_reason)) not between 1 and 500 then
    raise exception 'Enter a reason for declining.';
  end if;

  perform 1 from auth.users where id = p_user_id for update;
  if exists (select 1 from public.stall_request_declines where user_id = p_user_id) then
    return;
  end if;
  if not exists (
    select 1 from public.list_storefront_requests() r where r.user_id = p_user_id
  ) then
    raise exception 'This request is no longer pending.';
  end if;

  insert into public.stall_request_declines (user_id, reason)
  values (p_user_id, trim(p_reason))
  on conflict (user_id) do nothing;
end;
$$;

-- Archiving organizes the admin queue. Submitters can still see the outcome.
drop policy if exists "Users read their own feedback" on public.student_feedback;
create policy "Users read their own feedback" on public.student_feedback
for select to authenticated using (user_id = (select auth.uid()));

create or replace function public.manage_feedback_ticket(p_id uuid, p_action text)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.is_food_to_go_admin() then
    raise exception 'Administrator access is required.';
  end if;
  case p_action
    when 'archive' then
      update public.student_feedback set archived_at = now()
      where id = p_id and status = 'Resolved' and archived_at is null;
    when 'delete' then
      delete from public.student_feedback where id = p_id and archived_at is not null;
    else
      raise exception 'Invalid feedback action.';
  end case;
  if not found then
    raise exception 'This item changed. Refresh and try again.';
  end if;
end;
$$;

revoke all on function public.list_open_storefront_requests() from public, anon;
grant execute on function public.list_open_storefront_requests() to authenticated;

notify pgrst, 'reload schema';
commit;
