begin;
-- Preserve the existing admin account-deletion workflow after a student submits.
-- Storage binaries are not deleted by database cascades; admin storage maintenance
-- can remove unreferenced objects separately through the Storage API.
alter table public.portal_assignment_submissions
  drop constraint portal_assignment_submissions_student_id_fkey,
  add constraint portal_assignment_submissions_student_id_fkey
    foreign key(student_id) references auth.users(id) on delete cascade;
-- Deleting a draft/test assignment can cascade through its case allocations.
alter table public.portal_assignment_allocations
  drop constraint portal_assignment_allocations_assignment_id_variant_fkey,
  add constraint portal_assignment_allocations_assignment_id_variant_fkey
    foreign key(assignment_id,variant) references public.portal_assignment_cases on delete cascade;
commit;
