begin;

alter table public.student_feedback add column if not exists archived_at timestamptz;

drop policy if exists "Users read their own feedback" on public.student_feedback;
create policy "Users read their own feedback" on public.student_feedback
for select to authenticated using (user_id = (select auth.uid()) and archived_at is null);

-- The existing storefront update policy restricts this to the assigned owner.
grant update (image_url) on public.food_stalls to authenticated;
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
      where id = p_id and archived_at is null;
    when 'restore' then
      update public.student_feedback set archived_at = null
      where id = p_id and archived_at is not null;
    when 'delete' then
      delete from public.student_feedback where id = p_id and archived_at is not null;
    else
      raise exception 'Invalid ticket action.';
  end case;
  if not found then
    raise exception 'The ticket has already changed. Refresh and try again.';
  end if;
end;
$$;
revoke all on function public.manage_feedback_ticket(uuid, text) from public, anon;
grant execute on function public.manage_feedback_ticket(uuid, text) to authenticated;

notify pgrst, 'reload schema';

commit;
