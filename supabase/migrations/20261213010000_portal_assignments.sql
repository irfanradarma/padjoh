begin;

create table public.portal_assignments (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title text not null,
  description text not null,
  semester text not null default 'ganjil2026',
  classes text[] not null,
  due_at timestamptz,
  published boolean not null default false,
  created_at timestamptz not null default now()
);
create table public.portal_assignment_cases (
  assignment_id uuid not null references public.portal_assignments on delete cascade,
  variant smallint not null check(variant between 1 and 5),
  title text not null,
  sections jsonb not null check(jsonb_typeof(sections)='array'),
  primary key(assignment_id,variant)
);
create table public.portal_assignment_allocations (
  assignment_id uuid not null,
  npm text not null references public.npm_whitelist(npm) on delete cascade,
  variant smallint not null,
  primary key(assignment_id,npm),
  foreign key(assignment_id,variant) references public.portal_assignment_cases
);
create table public.portal_assignment_submissions (
  id uuid primary key default gen_random_uuid(),
  assignment_id uuid not null references public.portal_assignments,
  student_id uuid not null references auth.users(id),
  npm text not null,
  class text not null,
  variant smallint not null,
  storage_path text not null unique,
  file_name text not null,
  file_size bigint not null check(file_size between 5 and 20971520),
  revision integer not null default 1,
  submitted_at timestamptz not null default now(),
  unique(assignment_id,student_id),
  foreign key(assignment_id,variant) references public.portal_assignment_cases
);
create index on public.portal_assignment_submissions(assignment_id,class);
alter table public.portal_assignments enable row level security;
alter table public.portal_assignment_cases enable row level security;
alter table public.portal_assignment_allocations enable row level security;
alter table public.portal_assignment_submissions enable row level security;
revoke all on public.portal_assignments,public.portal_assignment_cases,public.portal_assignment_allocations,public.portal_assignment_submissions from anon,authenticated;

-- Eligibility is resolved from the whitelist and verified account, never client class/NPM.
create function public.portal_assignment_can_submit(p_assignment text)
returns boolean language sql stable security definer set search_path=public,pg_temp as $$
  select auth.uid() is not null and exists(
    select 1 from portal_assignments a join profiles p on p.id=auth.uid()
    join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm
    join npm_whitelist w on w.npm=p.npm
    where a.id::text=p_assignment and a.published and w.class=any(a.classes)
      and not coalesce(p.is_admin,false) and (a.due_at is null or statement_timestamp()<=a.due_at)
  );
$$;

create function public.portal_assignment_list()
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_admin boolean:=public.portal_is_admin(); v_npm text; v_class text;
begin
  if auth.uid() is null then raise exception 'Silakan masuk terlebih dahulu'; end if;
  select p.npm,w.class into v_npm,v_class from profiles p join npm_whitelist w using(npm)
    join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm where p.id=auth.uid();
  if not v_admin and v_npm is null then raise exception 'Akun tidak terdaftar pada kelas'; end if;
  -- Initial allocations are seeded by roster. New entrants get a stable fallback.
  insert into portal_assignment_allocations(assignment_id,npm,variant)
    select a.id,v_npm,(1+mod(('x'||substr(md5(v_npm||a.id::text),1,8))::bit(32)::bigint,5))::smallint
    from portal_assignments a where not v_admin and a.published and v_class=any(a.classes)
      and (select count(*) from portal_assignment_cases c where c.assignment_id=a.id)=5
    on conflict do nothing;
  return jsonb_build_object('is_admin',v_admin,'tasks',(
    select coalesce(jsonb_agg(to_jsonb(x) order by x.due_at nulls last,x.title),'[]'::jsonb) from (
      select a.*,al.variant,
        (select to_jsonb(s) from portal_assignment_submissions s where s.assignment_id=a.id and s.student_id=auth.uid()) submission,
        (a.due_at is not null and statement_timestamp()>a.due_at) closed
      from portal_assignments a left join portal_assignment_allocations al on al.assignment_id=a.id and al.npm=v_npm
      where v_admin or (a.published and v_class=any(a.classes))
    )x));
end $$;

create function public.portal_assignment_detail(p_assignment_id uuid,p_variant integer default null)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare a portal_assignments; c portal_assignment_cases; v_npm text; v_class text; v_variant integer;
begin
  if auth.uid() is null then raise exception 'Unauthorized'; end if;
  select * into a from portal_assignments where id=p_assignment_id;
  if a.id is null then raise exception 'Tugas tidak ditemukan'; end if;
  if public.portal_is_admin() then v_variant:=coalesce(p_variant,1);
  else
    select p.npm,w.class into v_npm,v_class from profiles p join npm_whitelist w using(npm)
      join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm where p.id=auth.uid();
    if not a.published or v_class is null or not(v_class=any(a.classes)) then raise exception 'Unauthorized'; end if;
    select variant into v_variant from portal_assignment_allocations where assignment_id=a.id and npm=v_npm;
    if v_variant is null then perform public.portal_assignment_list();
      select variant into v_variant from portal_assignment_allocations where assignment_id=a.id and npm=v_npm;
    end if;
  end if;
  select * into c from portal_assignment_cases where assignment_id=a.id and variant=v_variant;
  if c.assignment_id is null then raise exception 'Konteks organisasi belum tersedia'; end if;
  return jsonb_build_object('variant',c.variant,'title',c.title,'sections',c.sections);
end $$;

create function public.portal_assignment_submit(p_assignment_id uuid,p_path text,p_file_name text)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_npm text; v_class text; v_variant smallint; v_size bigint; v_mime text;
  v_old text; v_saved portal_assignment_submissions;
begin
  if auth.uid() is null then raise exception 'Unauthorized'; end if;
  perform pg_advisory_xact_lock(hashtextextended(p_assignment_id::text||auth.uid()::text,0));
  select * into v_saved from portal_assignment_submissions where assignment_id=p_assignment_id and student_id=auth.uid();
  -- Retrying a committed request after a network failure must not create another version.
  if v_saved.storage_path=p_path then return jsonb_build_object('submission',to_jsonb(v_saved),'old_path',null); end if;
  if not public.portal_assignment_can_submit(p_assignment_id::text) then raise exception 'Tugas tidak tersedia atau batas waktu pengumpulan telah berakhir'; end if;
  if p_path !~ ('^'||auth.uid()::text||'/'||p_assignment_id::text||'/[0-9a-f-]{36}\.pdf$')
    or char_length(p_file_name) not between 5 and 180 or p_file_name !~* '\.pdf$' then raise exception 'File PDF tidak valid'; end if;
  select (metadata->>'size')::bigint,metadata->>'mimetype' into v_size,v_mime
    from storage.objects where bucket_id='portal-assignment-reports' and name=p_path;
  if v_size is null or v_size not between 5 and 20971520 or v_mime is distinct from 'application/pdf' then raise exception 'Unggah PDF yang valid (maksimal 20 MB) terlebih dahulu'; end if;
  select p.npm,w.class into v_npm,v_class from profiles p join npm_whitelist w using(npm) where p.id=auth.uid();
  select variant into v_variant from portal_assignment_allocations where assignment_id=p_assignment_id and npm=v_npm;
  if v_variant is null then perform public.portal_assignment_list();
    select variant into v_variant from portal_assignment_allocations where assignment_id=p_assignment_id and npm=v_npm;
  end if;
  v_old:=v_saved.storage_path;
  insert into portal_assignment_submissions(assignment_id,student_id,npm,class,variant,storage_path,file_name,file_size)
    values(p_assignment_id,auth.uid(),v_npm,v_class,v_variant,p_path,p_file_name,v_size)
  on conflict(assignment_id,student_id) do update set
    npm=excluded.npm,class=excluded.class,variant=excluded.variant,storage_path=excluded.storage_path,
    file_name=excluded.file_name,file_size=excluded.file_size,revision=portal_assignment_submissions.revision+1,submitted_at=now()
  returning * into v_saved;
  return jsonb_build_object('submission',to_jsonb(v_saved),'old_path',v_old);
end $$;

create function public.admin_portal_assignment_progress(p_assignment_id uuid,p_class text default null)
returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare a portal_assignments;
begin
  if not public.portal_is_admin() then raise exception 'Unauthorized'; end if;
  select * into a from portal_assignments where id=p_assignment_id;
  if a.id is null then raise exception 'Tugas tidak ditemukan'; end if;
  return jsonb_build_object('classes',to_jsonb(a.classes),'students',(
    select coalesce(jsonb_agg(to_jsonb(x) order by x.class,x.name),'[]'::jsonb) from (
      select w.npm,coalesce(p.name,w.full_name) name,w.class,al.variant,
        (select to_jsonb(s) from portal_assignment_submissions s where s.assignment_id=a.id and s.npm=w.npm and s.class=w.class) submission
      from npm_whitelist w left join profiles p on p.npm=w.npm
      left join portal_assignment_allocations al on al.npm=w.npm and al.assignment_id=a.id
      where w.class=any(a.classes) and (p_class is null or w.class=p_class)
    )x));
end $$;

create function public.admin_portal_assignment_settings(p_assignment_id uuid,p_due_at timestamptz,p_published boolean)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
begin
  if not public.portal_is_admin() then raise exception 'Unauthorized'; end if;
  if p_published is null then raise exception 'Status publikasi wajib diisi'; end if;
  update portal_assignments set due_at=p_due_at,published=p_published where id=p_assignment_id;
  if not found then raise exception 'Tugas tidak ditemukan'; end if;
end $$;

revoke all on function public.portal_assignment_can_submit(text),public.portal_assignment_list(),public.portal_assignment_detail(uuid,integer),public.portal_assignment_submit(uuid,text,text),public.admin_portal_assignment_progress(uuid,text),public.admin_portal_assignment_settings(uuid,timestamptz,boolean) from public,anon;
grant execute on function public.portal_assignment_can_submit(text),public.portal_assignment_list(),public.portal_assignment_detail(uuid,integer),public.portal_assignment_submit(uuid,text,text),public.admin_portal_assignment_progress(uuid,text),public.admin_portal_assignment_settings(uuid,timestamptz,boolean) to authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('portal-assignment-reports','portal-assignment-reports',false,20971520,array['application/pdf']);
create policy "portal_reports_insert_own" on storage.objects for insert to authenticated
with check(bucket_id='portal-assignment-reports' and (storage.foldername(name))[1]=auth.uid()::text
  and name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f-]{36}\.pdf$'
  and public.portal_assignment_can_submit((storage.foldername(name))[2]));
create policy "portal_reports_read_own_or_admin" on storage.objects for select to authenticated
using(bucket_id='portal-assignment-reports' and ((storage.foldername(name))[1]=auth.uid()::text or public.portal_is_admin()));
-- Storage policies cannot read a table with RPC-only grants directly.
create function public.portal_assignment_file_referenced(p_path text)
returns boolean language sql stable security definer set search_path=public,pg_temp as $$
  select exists(select 1 from portal_assignment_submissions where storage_path=p_path);
$$;
revoke all on function public.portal_assignment_file_referenced(text) from public,anon;
grant execute on function public.portal_assignment_file_referenced(text) to authenticated;
create policy "portal_reports_delete_unreferenced_own" on storage.objects for delete to authenticated
using(bucket_id='portal-assignment-reports' and (storage.foldername(name))[1]=auth.uid()::text
  and not public.portal_assignment_file_referenced(name));

insert into public.portal_assignments(id,slug,title,description,classes,due_at,published)
values('61213000-0000-4000-8000-000000000001','it-governance-improvement',
  'Designing to-do-list for IT Governance Improvement',
  'Tugas individu: terjemahkan konteks organisasi menjadi lima prioritas COBIT 2019 dan rencana perbaikan yang dapat dilaksanakan.',
  array['7-Sisfo-2','7-Sisfo-4'],'2026-12-18 23:59:59+07',false);
commit;
