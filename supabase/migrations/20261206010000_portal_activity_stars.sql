begin;
-- Separate the new semester from the old Jurnal stars. NPM supports awards before signup.
create table public.portal_meeting_stars (
  semester text not null check (semester='ganjil2026'),
  class text not null,
  npm text not null references public.npm_whitelist(npm) on delete cascade,
  meeting smallint not null check (meeting between 1 and 16),
  stars smallint not null check (stars between 1 and 3),
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now(),
  primary key(semester,class,npm,meeting)
);
alter table public.portal_meeting_stars enable row level security;
revoke all on public.portal_meeting_stars from anon,authenticated;

create function public.admin_portal_activity(p_class text default null)
returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
  if not public.portal_is_admin() then raise exception 'Unauthorized'; end if;
  return jsonb_build_object(
    'classes',(select coalesce(jsonb_agg(c order by c),'[]'::jsonb) from
      (select distinct class c from npm_whitelist where class is not null and class<>'admin' and class<>'') x),
    'students',(select coalesce(jsonb_agg(to_jsonb(x) order by x.name,x.npm),'[]'::jsonb) from (
      select w.npm,coalesce(p.name,w.full_name) name,p.id is not null registered,
        coalesce((select jsonb_object_agg(s.meeting,s.stars) from portal_meeting_stars s
          where s.npm=w.npm and s.class=w.class and s.semester='ganjil2026'),'{}'::jsonb) stars
      from npm_whitelist w left join profiles p on p.npm=w.npm
      where w.class=p_class and w.class<>'admin'
    ) x)
  );
end $$;

create function public.admin_portal_set_stars(p_class text,p_npm text,p_meeting integer,p_stars integer)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if not public.portal_is_admin() then raise exception 'Unauthorized'; end if;
  if p_meeting is null or p_meeting not between 1 and 16 or p_stars is null or p_stars not between 0 and 3 then
    raise exception 'Pertemuan harus 1–16 dan bintang harus 0–3';
  end if;
  if not exists(select 1 from npm_whitelist where npm=p_npm and class=p_class and class<>'admin') then
    raise exception 'Mahasiswa tidak terdaftar pada kelas ini';
  end if;
  if p_stars=0 then
    delete from portal_meeting_stars where semester='ganjil2026' and class=p_class and npm=p_npm and meeting=p_meeting;
  else
    insert into portal_meeting_stars(semester,class,npm,meeting,stars,updated_by)
      values('ganjil2026',p_class,p_npm,p_meeting,p_stars,auth.uid())
    on conflict(semester,class,npm,meeting) do update
      set stars=excluded.stars,updated_by=excluded.updated_by,updated_at=now();
  end if;
end $$;

create function public.portal_my_stars()
returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
  if auth.uid() is null then raise exception 'Unauthorized'; end if;
  return (select coalesce(jsonb_object_agg(s.meeting,s.stars),'{}'::jsonb)
    from portal_meeting_stars s join profiles p on p.npm=s.npm
    join auth.users u on u.id=p.id and split_part(u.email,'@',1)=s.npm
    join npm_whitelist w on w.npm=p.npm and w.class=s.class
    where p.id=auth.uid() and s.semester='ganjil2026');
end $$;
revoke all on function public.admin_portal_activity(text),public.admin_portal_set_stars(text,text,integer,integer),public.portal_my_stars() from public,anon;
grant execute on function public.admin_portal_activity(text),public.admin_portal_set_stars(text,text,integer,integer),public.portal_my_stars() to authenticated;
commit;
