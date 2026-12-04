begin;
-- Keep the reminder flag truthful when a new student chooses the known default.
create or replace function public.portal_initial_password_status()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if exists(select 1 from auth.users u where u.id=new.id
    and u.encrypted_password=extensions.crypt('PKNstan2025!',u.encrypted_password)) then
    new.must_change_password:=true;
  end if;
  return new;
end $$;
revoke all on function public.portal_initial_password_status() from public,anon,authenticated;
drop trigger if exists portal_initial_password_status on public.profiles;
create trigger portal_initial_password_status before insert on public.profiles
for each row execute function public.portal_initial_password_status();

create or replace function public.portal_track_password_change()
returns trigger language plpgsql security definer set search_path=public,pg_temp as $$
declare is_default boolean;
begin
  is_default:=new.encrypted_password=extensions.crypt('PKNstan2025!',new.encrypted_password);
  update public.profiles set must_change_password=coalesce(is_default,false),
    password_changed_at=case when is_default then null else now() end where id=new.id;
  return new;
end $$;
revoke all on function public.portal_track_password_change() from public,anon,authenticated;

-- Flag existing default passwords without changing anyone's password.
update public.profiles p set must_change_password=true,password_changed_at=null
from auth.users u where u.id=p.id
  and u.encrypted_password=extensions.crypt('PKNstan2025!',u.encrypted_password);
commit;
