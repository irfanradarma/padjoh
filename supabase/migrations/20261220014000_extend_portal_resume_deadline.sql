begin;
update public.portal_assignments
set due_at='2027-01-01 23:59:59.999+07'::timestamptz
where id='61220000-0000-4000-8000-000000000002' and kind='resume';
commit;
