begin;
alter table public.portal_assignments add column kind text not null default 'report' check(kind in ('report','resume'));
alter table public.portal_assignments add column resume_outline jsonb;
create table public.portal_resume_documents (
 assignment_id uuid not null references public.portal_assignments on delete cascade,
 student_id uuid not null references auth.users on delete cascade,
 npm text not null, class text not null, sections jsonb not null default '{}',
 revision integer not null default 1, mutation_id uuid not null,
 saved_at timestamptz not null default clock_timestamp(), primary key(assignment_id,student_id)
);
create table public.portal_resume_images (
 assignment_id uuid not null,student_id uuid not null,image_id text not null,
 mime text not null check(mime in ('image/png','image/jpeg','image/webp')),
 bytes integer not null check(bytes between 1 and 1000000),data_url text not null,
 primary key(assignment_id,student_id,image_id),
 foreign key(assignment_id,student_id) references public.portal_resume_documents on delete cascade
);
alter table public.portal_resume_documents enable row level security;
alter table public.portal_resume_images enable row level security;
revoke all on public.portal_resume_documents,public.portal_resume_images from public,anon,authenticated;

-- Keep the existing report/team implementation unchanged behind a guarded wrapper.
alter function public.portal_assignment_list() rename to portal_assignment_list_reports;
revoke all on function public.portal_assignment_list_reports() from public,anon,authenticated;
create function public.portal_assignment_list() returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare result jsonb;
begin
 result:=public.portal_assignment_list_reports();
 return jsonb_set(result,'{tasks}',coalesce((select jsonb_agg(case when item->>'kind'='resume' then
  item||jsonb_build_object('submission',(select jsonb_build_object('revision',d.revision,'submitted_at',d.saved_at,
    'filled',(select count(*) from jsonb_each(d.sections)s where btrim(s.value->>'text')<>'' or s.value->>'html' like '%data-image-id%'),
    'total',jsonb_array_length(item->'resume_outline')) from portal_resume_documents d where d.assignment_id=(item->>'id')::uuid and d.student_id=auth.uid()))
  else item end order by item->>'due_at',item->>'title') from jsonb_array_elements(result->'tasks')item),'[]'::jsonb));
end $$;
revoke all on function public.portal_assignment_list() from public,anon;
grant execute on function public.portal_assignment_list() to authenticated;

create function public.portal_resume_load(p_assignment_id uuid,p_student_id uuid default null,p_include_images boolean default true)
returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare a portal_assignments; student uuid:=coalesce(p_student_id,auth.uid()); who record; doc portal_resume_documents;
begin
 if auth.uid() is null or (student<>auth.uid() and not public.portal_is_admin()) then raise exception 'Unauthorized'; end if;
 select * into a from portal_assignments where id=p_assignment_id and kind='resume';
 if a.id is null or (not a.published and not public.portal_is_admin()) then raise exception 'Tugas tidak tersedia'; end if;
 select p.id,p.npm,coalesce(p.name,w.full_name) name,w.class into who from profiles p
 join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm join npm_whitelist w using(npm)
 where p.id=student and w.class=any(a.classes) and not coalesce(p.is_admin,false);
 if who.id is null then raise exception 'Mahasiswa tidak terdaftar pada kelas tugas'; end if;
 select * into doc from portal_resume_documents where assignment_id=a.id and student_id=student;
 return jsonb_build_object('assignment',to_jsonb(a),'student',to_jsonb(who),'server_time',clock_timestamp(),
  'read_only',student<>auth.uid() or public.portal_is_admin() or (a.due_at is not null and clock_timestamp()>a.due_at),
  'revision',coalesce(doc.revision,0),'saved_at',doc.saved_at,'mutation_id',doc.mutation_id,'schema','cisa-resume-prototype/v2',
  'image_ids',coalesce((select jsonb_agg(image_id) from portal_resume_images where assignment_id=a.id and student_id=student),'[]'::jsonb),
  'sections',case when p_include_images then coalesce(doc.sections,'{}'::jsonb) else '{}'::jsonb end,
  'images',case when p_include_images then coalesce((select jsonb_object_agg(image_id,jsonb_build_object('mime',mime,'bytes',bytes,'dataUrl',data_url)) from portal_resume_images where assignment_id=a.id and student_id=student),'{}'::jsonb) else '{}'::jsonb end);
end $$;
revoke all on function public.portal_resume_load(uuid,uuid,boolean) from public,anon;
grant execute on function public.portal_resume_load(uuid,uuid,boolean) to authenticated;

-- Only the Edge Function can call this after authentication and HTML/character validation.
create function public.portal_resume_save_internal(p_assignment_id uuid,p_student_id uuid,p_revision integer,p_mutation uuid,p_sections jsonb,p_images jsonb,p_used_images jsonb)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare a portal_assignments; who record; doc portal_resume_documents; item record; raw bytea; size integer; total bigint;
begin
 select * into a from portal_assignments where id=p_assignment_id and kind='resume' and published;
 select p.npm,w.class into who from profiles p join auth.users u on u.id=p.id and split_part(u.email,'@',1)=p.npm
 join npm_whitelist w using(npm) where p.id=p_student_id and not coalesce(p.is_admin,false) and w.class=any(a.classes);
 if a.id is null or who.npm is null then raise exception 'Unauthorized'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_assignment_id::text||p_student_id::text,0));
 select * into doc from portal_resume_documents where assignment_id=a.id and student_id=p_student_id;
 if doc.mutation_id=p_mutation then return jsonb_build_object('revision',doc.revision,'saved_at',doc.saved_at,'image_ids',(select coalesce(jsonb_agg(image_id),'[]') from portal_resume_images where assignment_id=a.id and student_id=p_student_id)); end if;
 if a.due_at is not null and clock_timestamp()>a.due_at then raise exception 'DEADLINE: Batas waktu pengumpulan telah berakhir'; end if;
 if p_revision is null or p_revision<>coalesce(doc.revision,0) then raise exception 'CONFLICT: Resume berubah di tab/perangkat lain. Backup draft lalu muat ulang.'; end if;
 if p_mutation is null or jsonb_typeof(p_sections)<>'object' or jsonb_typeof(p_images)<>'object' or jsonb_typeof(p_used_images)<>'array'
 or pg_column_size(p_sections)>2000000 or pg_column_size(p_images)>4500000 or jsonb_array_length(p_used_images)>500 then raise exception 'Format dokumen tidak sesuai'; end if;
 for item in select * from jsonb_each(p_sections) loop
  if not(a.resume_outline ? item.key) or jsonb_typeof(item.value)<>'object' or char_length(item.value->>'html')>20000
   or item.value->>'html' is null or item.value->>'text' is null or char_length(item.value->>'text')>8000 then raise exception 'Subbab tidak valid'; end if;
 end loop;
 insert into portal_resume_documents(assignment_id,student_id,npm,class,sections,revision,mutation_id)
 values(a.id,p_student_id,who.npm,who.class,p_sections,coalesce(doc.revision,0)+1,p_mutation)
 on conflict(assignment_id,student_id) do update set sections=excluded.sections,revision=excluded.revision,mutation_id=excluded.mutation_id,npm=excluded.npm,class=excluded.class,saved_at=clock_timestamp();
 for item in select * from jsonb_each(p_images) loop
  if item.key !~ '^[a-zA-Z0-9-]{1,80}$' or not(p_used_images ? item.key) or item.value->>'mime' not in ('image/png','image/jpeg','image/webp')
   or item.value->>'dataUrl' !~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/]+={0,2}$' then raise exception 'Gambar tidak valid'; end if;
  raw:=decode(split_part(item.value->>'dataUrl',',',2),'base64');size:=octet_length(raw);
  if size not between 1 and 1000000 or size<>(item.value->>'bytes')::integer then raise exception 'Gambar maksimal 1 MB'; end if;
  if exists(select 1 from portal_resume_images where assignment_id=a.id and student_id=p_student_id and image_id=item.key and data_url<>item.value->>'dataUrl') then raise exception 'ID gambar telah dipakai'; end if;
  insert into portal_resume_images values(a.id,p_student_id,item.key,item.value->>'mime',size,item.value->>'dataUrl') on conflict do nothing;
 end loop;
 if exists(select 1 from jsonb_array_elements_text(p_used_images)id where not exists(select 1 from portal_resume_images i where i.assignment_id=a.id and i.student_id=p_student_id and i.image_id=id)) then raise exception 'Data gambar belum tersimpan. Coba simpan lagi.'; end if;
 delete from portal_resume_images where assignment_id=a.id and student_id=p_student_id and not(p_used_images ? image_id);
 select coalesce(sum(bytes),0) into total from portal_resume_images where assignment_id=a.id and student_id=p_student_id;
 if total>3000000 then raise exception 'Total gambar per mahasiswa maksimal 3 MB'; end if;
 select * into doc from portal_resume_documents where assignment_id=a.id and student_id=p_student_id;
 return jsonb_build_object('revision',doc.revision,'saved_at',doc.saved_at,'image_ids',p_used_images);
end $$;
revoke all on function public.portal_resume_save_internal(uuid,uuid,integer,uuid,jsonb,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.portal_resume_save_internal(uuid,uuid,integer,uuid,jsonb,jsonb,jsonb) to service_role;

create function public.admin_portal_resume_progress(p_assignment_id uuid,p_class text default null)
returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare a portal_assignments;
begin
 if not public.portal_is_admin() then raise exception 'Unauthorized'; end if;
 select * into a from portal_assignments where id=p_assignment_id and kind='resume';
 if a.id is null then raise exception 'Tugas tidak ditemukan'; end if;
 return jsonb_build_object('classes',a.classes,'total',jsonb_array_length(a.resume_outline),'students',(
  select coalesce(jsonb_agg(to_jsonb(x) order by x.class,x.name),'[]') from (
   select w.npm,w.full_name name,w.class,p.id student_id,d.revision,d.saved_at,
    (select count(*) from jsonb_each(coalesce(d.sections,'{}'))s where btrim(s.value->>'text')<>'' or s.value->>'html' like '%data-image-id%') filled,
    (select coalesce(sum(i.bytes),0) from portal_resume_images i where i.assignment_id=a.id and i.student_id=p.id) image_bytes
   from npm_whitelist w left join profiles p using(npm) left join portal_resume_documents d on d.student_id=p.id and d.assignment_id=a.id
   where w.class=any(a.classes) and (p_class is null or w.class=p_class))x));
end $$;
revoke all on function public.admin_portal_resume_progress(uuid,text) from public,anon;
grant execute on function public.admin_portal_resume_progress(uuid,text) to authenticated;

-- Publication is a separate final step after deployment/tests.
insert into public.portal_assignments(id,slug,title,description,classes,due_at,published,kind,submission_mode,resume_outline)
values('61220000-0000-4000-8000-000000000002','cisa-domain-1-3-resume','Tugas 2 — Resume CISA Review Manual Domain 1–3',
 'Resume individu maksimal 1.000 karakter per subbab. Isi langsung atau impor Excel. Tersimpan otomatis; versi terakhir sebelum deadline menjadi submission dan referensi kuis.',
 array['7-Sisfo-2','7-Sisfo-4'],'2026-12-25 23:59:59.999+07',false,'resume','individual','[]');
notify pgrst,'reload schema';
commit;
