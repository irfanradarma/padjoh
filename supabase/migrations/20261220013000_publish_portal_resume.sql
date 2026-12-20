begin;
do $$
declare changed integer;
begin
 update public.portal_assignments set published=true
 where id='61220000-0000-4000-8000-000000000002' and kind='resume'
   and jsonb_array_length(resume_outline)=125
   and classes @> array['7-Sisfo-2','7-Sisfo-4'];
 get diagnostics changed=row_count;
 if changed<>1 then raise exception 'CISA resume assignment is not ready for publication'; end if;
end $$;
commit;
