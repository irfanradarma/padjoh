begin;
alter table public.portal_assignments add column submission_mode text not null default 'individual'
  check(submission_mode in ('individual','team'));
create table public.portal_assignment_teams (
  id uuid primary key default gen_random_uuid(),
  assignment_id uuid not null references public.portal_assignments on delete cascade,
  class text not null,
  number integer not null check(number>0),
  variant smallint not null,
  unique(assignment_id,class,number),
  unique(id,assignment_id),
  foreign key(assignment_id,variant) references public.portal_assignment_cases
);
create table public.portal_assignment_team_members (
  team_id uuid not null,
  assignment_id uuid not null,
  npm text not null references public.npm_whitelist(npm) on delete cascade,
  primary key(assignment_id,npm),
  foreign key(team_id,assignment_id) references public.portal_assignment_teams(id,assignment_id) on delete cascade
);
create index on public.portal_assignment_team_members(team_id);
create table public.portal_assignment_team_submissions (
  id uuid primary key default gen_random_uuid(),
  team_id uuid not null unique references public.portal_assignment_teams on delete cascade,
  pdf_path text not null unique,
  pdf_name text not null,
  pdf_size bigint not null check(pdf_size between 5 and 20971520),
  excel_path text not null unique,
  excel_name text not null,
  excel_size bigint not null check(excel_size between 5 and 20971520),
  submitted_by uuid references auth.users(id) on delete set null,
  submitted_by_npm text not null,
  submitted_at timestamptz not null default now(),
  revision integer not null default 1 check(revision>0)
);
alter table public.portal_assignment_teams enable row level security;
alter table public.portal_assignment_team_members enable row level security;
alter table public.portal_assignment_team_submissions enable row level security;
revoke all on public.portal_assignment_teams,public.portal_assignment_team_members,public.portal_assignment_team_submissions from anon,authenticated;

create function public.portal_assignment_my_team(p_assignment_id uuid)
returns uuid language sql stable security definer set search_path=public,pg_temp as $$
  select t.id from portal_assignment_teams t
  join portal_assignment_team_members m on m.team_id=t.id
  join profiles p on p.npm=m.npm and p.id=auth.uid()
  join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm
  join npm_whitelist w on w.npm=p.npm and w.class=t.class
  where t.assignment_id=p_assignment_id and not coalesce(p.is_admin,false);
$$;
create function public.portal_assignment_team_access(p_team text,p_upload boolean default false)
returns boolean language sql stable security definer set search_path=public,pg_temp as $$
  select exists(select 1 from portal_assignment_teams t join portal_assignments a on a.id=t.assignment_id
    where t.id::text=p_team and a.submission_mode='team' and a.published and t.class=any(a.classes)
      and t.id=public.portal_assignment_my_team(a.id)
      and (not p_upload or a.due_at is null or statement_timestamp()<=a.due_at));
$$;
-- Internal JSON helpers return identity or files only through guarded RPCs.
create function public.portal_assignment_team_json(p_team uuid)
returns jsonb language sql stable security definer set search_path=public,pg_temp as $$
  select to_jsonb(x) from (select t.*, 'Kelompok '||lpad(t.number::text,2,'0') label,
    (select coalesce(jsonb_agg(jsonb_build_object('npm',m.npm,'name',coalesce(p.name,w.full_name)) order by m.npm),'[]'::jsonb)
      from portal_assignment_team_members m join npm_whitelist w on w.npm=m.npm
      left join profiles p on p.npm=m.npm where m.team_id=t.id) members
    from portal_assignment_teams t where t.id=p_team)x;
$$;
create function public.portal_assignment_team_submission_json(p_team uuid)
returns jsonb language sql stable security definer set search_path=public,pg_temp as $$
  select to_jsonb(s)||jsonb_build_object('storage_path',s.pdf_path,'file_name',s.pdf_name,'file_size',s.pdf_size)
    from portal_assignment_team_submissions s where s.team_id=p_team;
$$;
revoke all on function public.portal_assignment_team_json(uuid),public.portal_assignment_team_submission_json(uuid) from public,anon,authenticated;
revoke all on function public.portal_assignment_my_team(uuid),public.portal_assignment_team_access(text,boolean) from public,anon;
grant execute on function public.portal_assignment_my_team(uuid),public.portal_assignment_team_access(text,boolean) to authenticated;

create or replace function public.portal_assignment_can_submit(p_assignment text)
returns boolean language sql stable security definer set search_path=public,pg_temp as $$
  select auth.uid() is not null and exists(
    select 1 from portal_assignments a join profiles p on p.id=auth.uid()
    join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm
    join npm_whitelist w on w.npm=p.npm
    where a.id::text=p_assignment and a.submission_mode='individual' and a.published and w.class=any(a.classes)
      and not coalesce(p.is_admin,false) and (a.due_at is null or statement_timestamp()<=a.due_at));
$$;

create or replace function public.portal_assignment_list()
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_admin boolean:=public.portal_is_admin(); v_npm text; v_class text;
begin
  if auth.uid() is null then raise exception 'Silakan masuk terlebih dahulu'; end if;
  select p.npm,w.class into v_npm,v_class from profiles p join npm_whitelist w using(npm)
    join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm where p.id=auth.uid();
  if not v_admin and v_npm is null then raise exception 'Akun tidak terdaftar pada kelas'; end if;
  insert into portal_assignment_allocations(assignment_id,npm,variant)
    select a.id,v_npm,(1+mod(('x'||substr(md5(v_npm||a.id::text),1,8))::bit(32)::bigint,5))::smallint
    from portal_assignments a where not v_admin and a.published and a.submission_mode='individual' and v_class=any(a.classes)
      and (select count(*) from portal_assignment_cases c where c.assignment_id=a.id)=5 on conflict do nothing;
  return jsonb_build_object('is_admin',v_admin,'tasks',(
    select coalesce(jsonb_agg(to_jsonb(x) order by x.due_at nulls last,x.title),'[]'::jsonb) from (
      select a.*,case when a.submission_mode='team' then t.variant else al.variant end variant,
        public.portal_assignment_team_json(t.id) team,
        case when a.submission_mode='team' then public.portal_assignment_team_submission_json(t.id)
          else (select to_jsonb(s) from portal_assignment_submissions s where s.assignment_id=a.id and s.student_id=auth.uid()) end submission,
        (a.due_at is not null and statement_timestamp()>a.due_at) closed
      from portal_assignments a
      left join portal_assignment_allocations al on al.assignment_id=a.id and al.npm=v_npm
      left join portal_assignment_teams t on t.id=public.portal_assignment_my_team(a.id)
      where v_admin or (a.published and v_class=any(a.classes))
    )x));
end $$;

create or replace function public.portal_assignment_detail(p_assignment_id uuid,p_variant integer default null)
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
    if a.submission_mode='team' then
      select variant into v_variant from portal_assignment_teams where id=public.portal_assignment_my_team(a.id);
      if v_variant is null then raise exception 'Kelompok belum ditetapkan. Hubungi dosen.'; end if;
    else
      perform public.portal_assignment_list();
      select variant into v_variant from portal_assignment_allocations where assignment_id=a.id and npm=v_npm;
    end if;
  end if;
  select * into c from portal_assignment_cases where assignment_id=a.id and variant=v_variant;
  if c.assignment_id is null then raise exception 'Konteks organisasi belum tersedia'; end if;
  return jsonb_build_object('variant',c.variant,'title',c.title,'sections',c.sections);
end $$;

create function public.portal_assignment_team_submit(p_assignment_id uuid,p_team_id uuid,p_pdf_path text,p_pdf_name text,p_excel_path text,p_excel_name text,p_expected_revision integer)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare v_team uuid; v_npm text; v_pdf bigint; v_excel bigint; v_mime text;
  v_saved portal_assignment_team_submissions; v_old jsonb;
begin
  v_team:=public.portal_assignment_my_team(p_assignment_id);
  if v_team is null or v_team is distinct from p_team_id or not public.portal_assignment_team_access(v_team::text,false) then raise exception 'Unauthorized'; end if;
  perform pg_advisory_xact_lock(hashtextextended(v_team::text,0));
  select * into v_saved from portal_assignment_team_submissions where team_id=v_team;
  if v_saved.pdf_path=p_pdf_path and v_saved.excel_path=p_excel_path then
    return jsonb_build_object('submission',public.portal_assignment_team_submission_json(v_team),'old_paths','[]'::jsonb);
  end if;
  if not public.portal_assignment_team_access(v_team::text,true) then raise exception 'Batas waktu pengumpulan telah berakhir'; end if;
  if p_expected_revision is null or p_expected_revision<>coalesce(v_saved.revision,0) then
    raise exception 'Submission kelompok telah berubah. Muat ulang dan periksa file terakhir sebelum menggantinya.';
  end if;
  if p_pdf_path is null or p_excel_path is null or p_pdf_name is null or p_excel_name is null
    or p_pdf_path !~ ('^teams/'||v_team::text||'/[0-9a-f-]{36}\.pdf$')
    or p_excel_path !~ ('^teams/'||v_team::text||'/[0-9a-f-]{36}\.xlsx$')
    or char_length(p_pdf_name) not between 5 and 180 or p_pdf_name !~* '\.pdf$'
    or char_length(p_excel_name) not between 6 and 180 or p_excel_name !~* '\.xlsx$' then raise exception 'Unggah satu PDF dan satu Excel .xlsx yang valid'; end if;
  select (metadata->>'size')::bigint,metadata->>'mimetype' into v_pdf,v_mime from storage.objects where bucket_id='portal-assignment-reports' and name=p_pdf_path;
  if v_pdf is null or v_pdf not between 5 and 20971520 or v_mime is distinct from 'application/pdf' then raise exception 'PDF belum terunggah atau tidak valid (maksimal 20 MB)'; end if;
  select (metadata->>'size')::bigint,metadata->>'mimetype' into v_excel,v_mime from storage.objects where bucket_id='portal-assignment-reports' and name=p_excel_path;
  if v_excel is null or v_excel not between 5 and 20971520 or v_mime is distinct from 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' then raise exception 'Excel belum terunggah atau tidak valid (maksimal 20 MB)'; end if;
  select npm into v_npm from profiles where id=auth.uid();
  v_old:=case when v_saved.id is null then '[]'::jsonb else jsonb_build_array(v_saved.pdf_path,v_saved.excel_path) end;
  insert into portal_assignment_team_submissions(team_id,pdf_path,pdf_name,pdf_size,excel_path,excel_name,excel_size,submitted_by,submitted_by_npm)
    values(v_team,p_pdf_path,p_pdf_name,v_pdf,p_excel_path,p_excel_name,v_excel,auth.uid(),v_npm)
  on conflict(team_id) do update set pdf_path=excluded.pdf_path,pdf_name=excluded.pdf_name,pdf_size=excluded.pdf_size,
    excel_path=excluded.excel_path,excel_name=excluded.excel_name,excel_size=excluded.excel_size,
    submitted_by=excluded.submitted_by,submitted_by_npm=excluded.submitted_by_npm,submitted_at=now(),revision=portal_assignment_team_submissions.revision+1;
  return jsonb_build_object('submission',public.portal_assignment_team_submission_json(v_team),'old_paths',v_old);
end $$;
revoke all on function public.portal_assignment_team_submit(uuid,uuid,text,text,text,text,integer) from public,anon;
grant execute on function public.portal_assignment_team_submit(uuid,uuid,text,text,text,text,integer) to authenticated;

create or replace function public.admin_portal_assignment_progress(p_assignment_id uuid,p_class text default null)
returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare a portal_assignments;
begin
  if not public.portal_is_admin() then raise exception 'Unauthorized'; end if;
  select * into a from portal_assignments where id=p_assignment_id;
  if a.id is null then raise exception 'Tugas tidak ditemukan'; end if;
  return jsonb_build_object('classes',to_jsonb(a.classes),'teams',(
    select coalesce(jsonb_agg(public.portal_assignment_team_json(t.id)||jsonb_build_object('submission',public.portal_assignment_team_submission_json(t.id)) order by t.class,t.number),'[]'::jsonb)
    from portal_assignment_teams t where t.assignment_id=a.id and (p_class is null or t.class=p_class)),
    'students',(select coalesce(jsonb_agg(to_jsonb(x) order by x.class,x.name),'[]'::jsonb) from (
      select w.npm,coalesce(p.name,w.full_name) name,w.class,
        case when a.submission_mode='team' then t.variant else al.variant end variant,
        public.portal_assignment_team_json(t.id) team,
        case when a.submission_mode='team' then public.portal_assignment_team_submission_json(t.id)
          else (select to_jsonb(s) from portal_assignment_submissions s where s.assignment_id=a.id and s.npm=w.npm and s.class=w.class) end submission
      from npm_whitelist w left join profiles p on p.npm=w.npm
      left join portal_assignment_allocations al on al.npm=w.npm and al.assignment_id=a.id
      left join portal_assignment_team_members m on m.npm=w.npm and m.assignment_id=a.id
      left join portal_assignment_teams t on t.id=m.team_id
      where w.class=any(a.classes) and (p_class is null or w.class=p_class))x));
end $$;

update storage.buckets set allowed_mime_types=array['application/pdf','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'] where id='portal-assignment-reports';
create or replace function public.portal_assignment_file_referenced(p_path text)
returns boolean language sql stable security definer set search_path=public,pg_temp as $$
  select exists(select 1 from portal_assignment_submissions where storage_path=p_path)
    or exists(select 1 from portal_assignment_team_submissions where pdf_path=p_path or excel_path=p_path);
$$;
create policy "portal_reports_team_insert" on storage.objects for insert to authenticated
with check(bucket_id='portal-assignment-reports' and name~'^teams/[0-9a-f-]{36}/[0-9a-f-]{36}\.(pdf|xlsx)$'
  and public.portal_assignment_team_access((storage.foldername(name))[2],true));
create policy "portal_reports_team_read" on storage.objects for select to authenticated
using(bucket_id='portal-assignment-reports' and (public.portal_is_admin() or
  ((storage.foldername(name))[1]='teams' and public.portal_assignment_team_access((storage.foldername(name))[2],false))));
create policy "portal_reports_team_delete_unused" on storage.objects for delete to authenticated
using(bucket_id='portal-assignment-reports' and (storage.foldername(name))[1]='teams'
  and public.portal_assignment_team_access((storage.foldername(name))[2],false) and not public.portal_assignment_file_referenced(name));

-- One-time deterministic shuffle within each class. Persist teams; never reroll on login.
do $$
declare a uuid:='61213000-0000-4000-8000-000000000001'; r record; team uuid;
begin
  if exists(select 1 from portal_assignment_teams where assignment_id=a) then raise exception 'Teams already allocated'; end if;
  for r in
    with ranked as(select npm,class,row_number() over(partition by class order by md5(npm||a::text||'teams-2026'),npm) rn,
      count(*) over(partition by class) n from npm_whitelist where class in ('7-Sisfo-2','7-Sisfo-4')),
    grouped as(select *,case when mod(n,2)=1 and rn=n then (n/2)::int else ((rn+1)/2)::int end group_number from ranked)
    select class,group_number,array_agg(npm order by npm) members from grouped group by class,group_number order by class,group_number
  loop
    if array_length(r.members,1) not between 2 and 3 then raise exception 'Roster cannot be split into approved teams'; end if;
    insert into portal_assignment_teams(assignment_id,class,number,variant)
      values(a,r.class,r.group_number,1+mod(r.group_number-1,5)) returning id into team;
    insert into portal_assignment_team_members(team_id,assignment_id,npm) select team,a,unnest(r.members);
  end loop;
  update portal_assignments set submission_mode='team',description='Tugas kelompok: lima prioritas COBIT 2019, to-do-list perbaikan, PDF laporan dan Excel Design Toolkit.' where id=a;
end $$;
commit;
