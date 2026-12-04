begin;
alter table public.profiles add column if not exists password_changed_at timestamptz;
-- Self-registration already chooses a personal password. Admin-created/reset
-- accounts explicitly set this flag to true in their respective RPCs.
alter table public.profiles alter column must_change_password set default false;
create or replace function public.portal_is_admin()
returns boolean language sql stable security definer set search_path=public,pg_temp as $$
  select auth.uid() is not null and exists(
    select 1 from profiles p join npm_whitelist w using(npm)
    where p.id=auth.uid() and p.is_admin and w.class='admin'
  );
$$;
revoke all on function public.portal_is_admin() from public,anon;
grant execute on function public.portal_is_admin() to authenticated;

-- Guard the existing admin RPCs reused by both applications, including the
-- legacy password-reset overload. NULL auth.uid() must never pass an IF guard.
do $$ declare r record; definition text; begin
  for r in select oid,proname from pg_proc where pronamespace='public'::regnamespace
    and proname in ('admin_get_all_users','admin_get_login_logs','admin_create_user','admin_update_user','admin_delete_user','admin_reset_password') loop
    definition:=pg_get_functiondef(r.oid);
    if position('if not (select is_admin from public.profiles where id = auth.uid()) then' in definition)>0 then
      definition:=replace(definition,'if not (select is_admin from public.profiles where id = auth.uid()) then','if not public.portal_is_admin() then');
    elsif r.proname='admin_reset_password' and position('Unauthorized' in definition)=0 then
      definition:=replace(definition,'begin',E'begin\n  if not public.portal_is_admin() then raise exception ''Unauthorized''; end if;');
    end if;
    definition:=replace(definition,'if auth.uid() is null or not coalesce((select is_admin from public.profiles where id = auth.uid()),false) then','if not public.portal_is_admin() then');
    definition:=replace(definition,'if auth.uid() is null or not coalesce((select is_admin from public.profiles where id=auth.uid()),false) then','if not public.portal_is_admin() then');
    execute definition;
    execute format('revoke all on function %s from public, anon',r.oid::regprocedure);
    execute format('grant execute on function %s to authenticated',r.oid::regprocedure);
  end loop;
end $$;

create or replace function public.portal_track_password_change()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
  update public.profiles set password_changed_at=now(),must_change_password=false where id=new.id;
  return new;
end $$;
revoke all on function public.portal_track_password_change() from public,anon,authenticated;
create or replace function public.mark_password_changed()
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if auth.uid() is null then raise exception 'Unauthorized'; end if;
  if exists(select 1 from profiles where id=auth.uid() and must_change_password) then
    raise exception 'Ganti password terlebih dahulu';
  end if;
end $$;
revoke all on function public.mark_password_changed() from public,anon;
grant execute on function public.mark_password_changed() to authenticated;
drop trigger if exists portal_password_change on auth.users;
create trigger portal_password_change after update of encrypted_password on auth.users
for each row when (old.encrypted_password is distinct from new.encrypted_password)
execute function public.portal_track_password_change();

create or replace function public.admin_portal_users()
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if not public.portal_is_admin() then raise exception 'Unauthorized'; end if;
  return (select coalesce(jsonb_agg(to_jsonb(x) order by x.is_admin desc,x.class,x.name),'[]'::jsonb) from (
    select w.npm,coalesce(p.name,w.full_name) name,coalesce(p.class,w.class) class,p.id,
      coalesce(p.is_admin,w.class='admin',false) is_admin,
      p.id is not null registered,coalesce(p.must_change_password,false) must_change_password,
      p.password_changed_at,a.last_sign_in_at,
      (select count(*) from login_logs l where l.user_id=p.id) login_count
    from npm_whitelist w left join profiles p on p.npm=w.npm left join auth.users a on a.id=p.id
  ) x);
end $$;

create or replace function public.admin_portal_save_user(p_npm text,p_name text,p_class text,p_admin boolean default false)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid; begin
  if not public.portal_is_admin() then raise exception 'Unauthorized'; end if;
  if p_npm !~ '^[A-Za-z0-9._-]{1,64}$' or trim(p_name)='' or (not p_admin and (trim(p_class)='' or lower(trim(p_class))='admin')) then raise exception 'Nama, ID, dan kelas wajib valid'; end if;
  select id into v_uid from profiles where npm=p_npm;
  if v_uid=auth.uid() and not p_admin then raise exception 'Tidak dapat mencabut hak admin akun sendiri'; end if;
  insert into npm_whitelist(npm,full_name,class) values(p_npm,trim(p_name),case when p_admin then 'admin' else trim(p_class) end)
  on conflict(npm) do update set full_name=excluded.full_name,class=excluded.class;
  update profiles set name=trim(p_name),class=case when p_admin then 'admin' else trim(p_class) end,is_admin=p_admin where npm=p_npm;
end $$;

create or replace function public.admin_portal_reset_password(p_id uuid,p_password text)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if not public.portal_is_admin() then raise exception 'Unauthorized'; end if;
  if p_id=auth.uid() then raise exception 'Gunakan Ganti Password untuk akun sendiri'; end if;
  if length(p_password)<8 then raise exception 'Password minimal 8 karakter'; end if;
  if not exists(select 1 from profiles where id=p_id) then raise exception 'Pengguna tidak ditemukan'; end if;
  update auth.users set encrypted_password=extensions.crypt(p_password,extensions.gen_salt('bf',10)),updated_at=now() where id=p_id;
  update profiles set must_change_password=true,password_changed_at=null where id=p_id;
end $$;

create or replace function public.admin_portal_delete_user(p_npm text)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid; begin
  if not public.portal_is_admin() then raise exception 'Unauthorized'; end if;
  select id into v_uid from profiles where npm=p_npm;
  if v_uid=auth.uid() then raise exception 'Tidak dapat menghapus akun sendiri'; end if;
  if v_uid is not null then delete from auth.users where id=v_uid; end if;
  delete from npm_whitelist where npm=p_npm;
end $$;
revoke all on function public.admin_portal_users() from public,anon;
revoke all on function public.admin_portal_save_user(text,text,text,boolean) from public,anon;
revoke all on function public.admin_portal_reset_password(uuid,text) from public,anon;
revoke all on function public.admin_portal_delete_user(text) from public,anon;
grant execute on function public.admin_portal_users(),public.admin_portal_save_user(text,text,text,boolean),public.admin_portal_reset_password(uuid,text),public.admin_portal_delete_user(text) to authenticated;
commit;
