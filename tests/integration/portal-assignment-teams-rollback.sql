-- Team RPC/RLS fixtures only; all changes rolled back, no real file binaries.
begin;
set local storage.allow_delete_query='true';
create temp table team_test_identity as select
  (select p.id from profiles p join npm_whitelist w using(npm) join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm where w.class='7-Sisfo-2' and not p.is_admin order by p.npm limit 1) a,
  (select p.id from profiles p join npm_whitelist w using(npm) join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm where w.class='7-Sisfo-2' and not p.is_admin order by p.npm offset 1 limit 1) b,
  (select p.id from profiles p join npm_whitelist w using(npm) join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm where w.class='7-Sisfo-2' and not p.is_admin order by p.npm offset 2 limit 1) outsider,
  (select p.id from profiles p join npm_whitelist w using(npm) where w.class='admin' and p.is_admin limit 1) admin;
grant select on team_test_identity to authenticated;
insert into portal_assignments(id,slug,title,description,classes,due_at,published,submission_mode)
values('61213000-0000-4000-8000-000000008888','__rollback_teams__','TEST','Rollback fixture',array['7-Sisfo-2'],now()+interval '1 day',true,'team');
insert into portal_assignment_cases select '61213000-0000-4000-8000-000000008888',variant,title,sections from portal_assignment_cases where assignment_id='61213000-0000-4000-8000-000000000001';
insert into portal_assignment_teams(id,assignment_id,class,number,variant) values
('61213000-0000-4000-8000-000000008881','61213000-0000-4000-8000-000000008888','7-Sisfo-2',1,2),
('61213000-0000-4000-8000-000000008882','61213000-0000-4000-8000-000000008888','7-Sisfo-2',2,4);
insert into portal_assignment_team_members(team_id,assignment_id,npm)
select case when p.id=i.outsider then '61213000-0000-4000-8000-000000008882'::uuid else '61213000-0000-4000-8000-000000008881'::uuid end,
'61213000-0000-4000-8000-000000008888',p.npm from profiles p cross join team_test_identity i where p.id in (i.a,i.b,i.outsider);
set local role authenticated;
do $$
declare ids record; fixture uuid:='61213000-0000-4000-8000-000000008888'; team uuid:='61213000-0000-4000-8000-000000008881';
 p1 text:= 'teams/'||team||'/00000000-0000-4000-8000-000000000001.pdf';
 x1 text:= 'teams/'||team||'/00000000-0000-4000-8000-000000000001.xlsx';
 p2 text:= 'teams/'||team||'/00000000-0000-4000-8000-000000000002.pdf';
 x2 text:= 'teams/'||team||'/00000000-0000-4000-8000-000000000002.xlsx';
 saved jsonb; task jsonb; count_rows int;
begin
 select * into ids from team_test_identity;
 if ids.a is null or ids.b is null or ids.outsider is null or ids.admin is null then raise exception 'Missing test identity'; end if;
 perform set_config('request.jwt.claim.sub',ids.a::text,true);
 select t into task from jsonb_array_elements(public.portal_assignment_list()->'tasks')t where t->>'id'=fixture::text;
 if task#>>'{team,id}'<>team::text or jsonb_array_length(task#>'{team,members}')<>2 then raise exception 'Incorrect team allocation'; end if;
 if public.portal_assignment_detail(fixture,5)->>'variant'<>'2' then raise exception 'Team case can change'; end if;
 if public.portal_assignment_can_submit(fixture::text) then raise exception 'Legacy upload path accepts team assignment'; end if;
 begin perform public.portal_assignment_team_json(team); raise exception 'Internal roster helper exposed'; exception when insufficient_privilege then null; end;
 insert into storage.objects(bucket_id,name,metadata) values('portal-assignment-reports',p1,'{"size":100,"mimetype":"application/pdf"}');
 begin perform public.portal_assignment_team_submit(fixture,team,p1,'report.pdf',x1,'toolkit.xlsx',0);raise exception 'PDF-only submission accepted'; exception when raise_exception then if sqlerrm not like 'Excel belum%' then raise; end if; end;
 select t into task from jsonb_array_elements(public.portal_assignment_list()->'tasks')t where t->>'id'=fixture::text;
 if task->'submission'<>'null'::jsonb then raise exception 'Incomplete package marked submitted'; end if;
 insert into storage.objects(bucket_id,name,metadata) values('portal-assignment-reports',x1,'{"size":200,"mimetype":"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"}');
 saved:=public.portal_assignment_team_submit(fixture,team,p1,'report.pdf',x1,'toolkit.xlsx',0);
 if saved#>>'{submission,revision}'<>'1' then raise exception 'Package not committed'; end if;
 perform set_config('request.jwt.claim.sub',ids.b::text,true);
 select t into task from jsonb_array_elements(public.portal_assignment_list()->'tasks')t where t->>'id'=fixture::text;
 if task#>>'{submission,pdf_path}'<>p1 or task#>>'{submission,excel_path}'<>x1 then raise exception 'Teammate cannot see full package'; end if;
 if public.portal_assignment_detail(fixture,null)->>'variant'<>'2' then raise exception 'Teammate sees different case'; end if;
 select count(*) into count_rows from storage.objects where bucket_id='portal-assignment-reports' and name in(p1,x1);
 if count_rows<>2 then raise exception 'Teammate cannot read both files'; end if;
 insert into storage.objects(bucket_id,name,metadata) values('portal-assignment-reports',p2,'{"size":100,"mimetype":"application/pdf"}'),('portal-assignment-reports',x2,'{"size":200,"mimetype":"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"}');
 begin perform public.portal_assignment_team_submit(fixture,team,p2,'replace.pdf',x2,'replace.xlsx',0);raise exception 'Stale revision overwrote team'; exception when raise_exception then if sqlerrm not like 'Submission kelompok telah berubah%' then raise; end if; end;
 saved:=public.portal_assignment_team_submit(fixture,team,p2,'replace.pdf',x2,'replace.xlsx',1);
 if saved#>>'{submission,revision}'<>'2' then raise exception 'Teammate cannot replace'; end if;
 if public.portal_assignment_team_submit(fixture,team,p2,'replace.pdf',x2,'replace.xlsx',1)#>>'{submission,revision}'<>'2' then raise exception 'Retry duplicated revision'; end if;
 delete from storage.objects where bucket_id='portal-assignment-reports' and name=x2;
 get diagnostics count_rows=row_count;if count_rows<>0 then raise exception 'Submitted workbook was deletable'; end if;
 delete from storage.objects where bucket_id='portal-assignment-reports' and name in(p1,x1);
 get diagnostics count_rows=row_count;if count_rows<>2 then raise exception 'Teammate cannot clean replaced files'; end if;
 perform set_config('request.jwt.claim.sub',ids.outsider::text,true);
 select count(*) into count_rows from storage.objects where bucket_id='portal-assignment-reports' and name in(p2,x2);
 if count_rows<>0 then raise exception 'Other group can read files'; end if;
 begin perform public.portal_assignment_team_submit(fixture,team,p2,'stolen.pdf',x2,'stolen.xlsx',2);raise exception 'Other group can submit'; exception when raise_exception then if sqlerrm<>'Unauthorized' then raise; end if; end;
 perform set_config('request.jwt.claim.sub',ids.admin::text,true);
 task:=public.admin_portal_assignment_progress(fixture,'7-Sisfo-2');
 if jsonb_array_length(task->'teams')<>2 then raise exception 'Admin groups missing'; end if;
 if (select count(*) from jsonb_array_elements(task->'students')s where s->'submission'<>'null'::jsonb)<>2 then raise exception 'Both students not represented for admin'; end if;
 perform public.admin_portal_assignment_settings(fixture,now()-interval '1 minute',true);
 perform set_config('request.jwt.claim.sub',ids.a::text,true);
 if public.portal_assignment_team_access(team::text,true) then raise exception 'Late uploads allowed'; end if;
 if public.portal_assignment_team_submit(fixture,team,p2,'replace.pdf',x2,'replace.xlsx',1)#>>'{submission,revision}'<>'2' then raise exception 'Late confirmation fails'; end if;
 if not public.portal_assignment_team_access(team::text,false) then raise exception 'Download after deadline denied'; end if;
end $$;
reset role;
select 'PASS: shared case, PDF+Excel atomic package, teammate files/status, cross-team privacy, stale-write protection, idempotency, shared replacement, server deadline; fixtures rolled back' result;
rollback;
