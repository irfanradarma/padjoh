begin;
-- Resume assignments must not accept files through the legacy PDF-only Storage route.
create or replace function public.portal_assignment_can_submit(p_assignment text)
returns boolean language sql stable security definer set search_path=public,pg_temp as $$
 select auth.uid() is not null and exists(
  select 1 from portal_assignments a join profiles p on p.id=auth.uid()
  join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm
  join npm_whitelist w on w.npm=p.npm
  where a.id::text=p_assignment and a.kind='report' and a.submission_mode='individual'
    and a.published and w.class=any(a.classes) and not coalesce(p.is_admin,false)
    and (a.due_at is null or statement_timestamp()<=a.due_at));
$$;
commit;
