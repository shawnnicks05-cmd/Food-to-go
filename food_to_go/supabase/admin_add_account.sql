-- Create and confirm the account in Supabase Authentication first.
-- Replace the example email, run this in the SQL Editor, then sign in again.
do $$
declare
  admin_email text := 'replace-me@example.com';
  account_id uuid;
begin
  select id into strict account_id
  from auth.users
  where lower(email) = lower(trim(admin_email));

  if exists (
    select 1 from auth.users
    where id = account_id and raw_app_meta_data ->> 'account_type' = 'foodstall'
  ) then
    raise exception 'Choose a separate account for administration.';
  end if;

  update auth.users
  set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
    || jsonb_build_object('account_type', 'admin')
  where id = account_id;
exception
  when no_data_found then raise exception 'No existing account matches that email.';
  when too_many_rows then raise exception 'More than one account matches that email.';
end;
$$;
