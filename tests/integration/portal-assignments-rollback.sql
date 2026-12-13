-- Applies only temporary fixtures inside a transaction. Always rolls back.
-- Requires an operator connection, NOT a student connection. No auth/account changes.
begin;
-- Storage API sets this transaction-local guard itself. Our metadata-only fixtures
-- simulate that guard to exercise RLS; no binary object is created or removed.
set local storage.allow_delete_query='true';
create temp table assignment_test_identity as
select
 (select p.id from public.profiles p join public.npm_whitelist w using(npm) join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm where w.class='7-Sisfo-2' and not p.is_admin order by p.npm limit 1) a,
 (select p.id from public.profiles p join public.npm_whitelist w using(npm) join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm where w.class='7-Sisfo-2' and not p.is_admin order by p.npm offset 1 limit 1) b,
 (select p.id from public.profiles p join public.npm_whitelist w using(npm) where w.class='admin' and p.is_admin limit 1) admin,
 (select p.id from public.profiles p join public.npm_whitelist w using(npm) join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm where w.class not in ('admin','7-Sisfo-2','7-Sisfo-4') and not p.is_admin limit 1) outsider;
do $$ begin if exists(select 1 from assignment_test_identity where a is null or b is null or admin is null or outsider is null) then raise exception 'Missing test identity; no fixture applied'; end if; end $$;
grant select on assignment_test_identity to authenticated;
insert into public.portal_assignments(id,slug,title,description,classes,due_at,published)
values('61213000-0000-4000-8000-000000009999','__rollback_assignment_test__','TEST ONLY','Rollback fixture',array['7-Sisfo-2'],now()+interval '1 day',true);
insert into public.portal_assignment_cases select '61213000-0000-4000-8000-000000009999',variant,title,sections from public.portal_assignment_cases where assignment_id='61213000-0000-4000-8000-000000000001';
set local role authenticated;
do $$
declare ids record; fixture uuid:='61213000-0000-4000-8000-000000009999'; detail jsonb; listed jsonb; saved jsonb;
 path1 text; path2 text; v_count int;
begin
  select * into ids from assignment_test_identity;
  perform set_config('request.jwt.claim.sub',ids.a::text,true);
  listed:=public.portal_assignment_list();
  if not exists(select 1 from jsonb_array_elements(listed->'tasks') t where t->>'id'=fixture::text) then raise exception 'Eligible task hidden'; end if;
  detail:=public.portal_assignment_detail(fixture,null);
  if jsonb_array_length(detail->'sections')<>6 then raise exception 'Incomplete case'; end if;
  if public.portal_assignment_detail(fixture,mod((detail->>'variant')::int,5)+1)<>detail then raise exception 'Student changed assigned variant'; end if;
  begin perform 1 from public.portal_assignment_cases; raise exception 'Direct case table exposed'; exception when insufficient_privilege then null; end;
  begin perform public.admin_portal_assignment_progress(fixture); raise exception 'Student became admin'; exception when raise_exception then if sqlerrm<>'Unauthorized' then raise; end if; end;
  path1:=ids.a::text||'/'||fixture::text||'/00000000-0000-4000-8000-000000000001.pdf';
  path2:=ids.a::text||'/'||fixture::text||'/00000000-0000-4000-8000-000000000002.pdf';
  begin perform public.portal_assignment_submit(fixture,path1,'missing.pdf'); raise exception 'Missing storage object accepted'; exception when raise_exception then if sqlerrm not like 'Unggah PDF%' then raise; end if; end;
  insert into storage.objects(bucket_id,name,metadata) values('portal-assignment-reports',path1,'{"size":100,"mimetype":"application/pdf"}');
  saved:=public.portal_assignment_submit(fixture,path1,'report.pdf');
  if saved#>>'{submission,revision}'<>'1' then raise exception 'First submission failed'; end if;
  if (public.portal_assignment_submit(fixture,path1,'report.pdf')#>>'{submission,revision}')<>'1' then raise exception 'Retry not idempotent'; end if;
  delete from storage.objects where bucket_id='portal-assignment-reports' and name=path1;
  get diagnostics v_count=row_count;if v_count<>0 then raise exception 'Submitted PDF was deletable'; end if;
  perform set_config('request.jwt.claim.sub',ids.b::text,true);
  select count(*) into v_count from storage.objects where bucket_id='portal-assignment-reports' and name=path1;
  if v_count<>0 then raise exception 'Peer PDF exposed'; end if;
  if exists(select 1 from jsonb_array_elements(public.portal_assignment_list()->'tasks') t where t->>'id'=fixture::text and t->'submission'<>'null'::jsonb) then raise exception 'Peer submission exposed'; end if;
  begin insert into storage.objects(bucket_id,name,metadata) values('portal-assignment-reports',path2,'{"size":100,"mimetype":"application/pdf"}'); raise exception 'Peer upload accepted'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claim.sub',ids.outsider::text,true);
  if exists(select 1 from jsonb_array_elements(public.portal_assignment_list()->'tasks') t where t->>'id'=fixture::text) then raise exception 'Cross-class task leaked'; end if;
  begin perform public.portal_assignment_detail(fixture,null); raise exception 'Cross-class case leaked'; exception when raise_exception then if sqlerrm<>'Unauthorized' then raise; end if; end;
  perform set_config('request.jwt.claim.sub',ids.admin::text,true);
  if (public.admin_portal_assignment_progress(fixture,'7-Sisfo-2')->'students') is null then raise exception 'Admin roster missing'; end if;
  select count(*) into v_count from storage.objects where bucket_id='portal-assignment-reports' and name=path1;
  if v_count<>1 then raise exception 'Admin cannot read PDF'; end if;
  perform public.admin_portal_assignment_settings(fixture,now()-interval '1 minute',true);
  perform set_config('request.jwt.claim.sub',ids.a::text,true);
  -- A request committed before the deadline can still be confirmed after it.
  if public.portal_assignment_submit(fixture,path1,'report.pdf')#>>'{submission,revision}'<>'1' then raise exception 'Late confirmation failed'; end if;
  begin insert into storage.objects(bucket_id,name,metadata) values('portal-assignment-reports',path2,'{"size":100,"mimetype":"application/pdf"}'); raise exception 'Late upload accepted'; exception when insufficient_privilege then null; end;
  begin perform public.portal_assignment_submit(fixture,path2,'late.pdf'); raise exception 'Late submission accepted'; exception when raise_exception then if sqlerrm not like 'Tugas tidak tersedia%' then raise; end if; end;
  perform set_config('request.jwt.claim.sub',ids.admin::text,true);
  perform public.admin_portal_assignment_settings(fixture,now()+interval '1 day',true);
  perform set_config('request.jwt.claim.sub',ids.a::text,true);
  insert into storage.objects(bucket_id,name,metadata) values('portal-assignment-reports',path2,'{"size":100,"mimetype":"application/pdf"}');
  saved:=public.portal_assignment_submit(fixture,path2,'replacement.pdf');
  if saved#>>'{submission,revision}'<>'2' or saved->>'old_path'<>path1 then raise exception 'Replacement failed'; end if;
  delete from storage.objects where bucket_id='portal-assignment-reports' and name=path1;
  get diagnostics v_count=row_count;if v_count<>1 then raise exception 'Old unused upload not removable'; end if;
end $$;
set local role anon;
do $$ begin
  begin perform public.portal_assignment_list(); raise exception 'Anonymous task access'; exception when insufficient_privilege then null; end;
end $$;
reset role;
select 'PASS: ownership, stable variant, PDF metadata, private storage, cross-class isolation, admin, replacement, idempotency, server deadline; all fixtures rolled back' result;
rollback;
