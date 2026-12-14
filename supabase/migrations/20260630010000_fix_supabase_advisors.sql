create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

alter function public.handle_new_user() set search_path = '';

revoke execute on function public.handle_new_user() from public;
revoke execute on function public.handle_new_user() from anon;
revoke execute on function public.handle_new_user() from authenticated;

alter policy "Users can read own profile"
on public.profiles
using ((select auth.uid()) = id);

alter policy "Users can insert own profile"
on public.profiles
with check ((select auth.uid()) = id);

alter policy "Users can update own profile"
on public.profiles
using ((select auth.uid()) = id)
with check ((select auth.uid()) = id);

create index if not exists learning_sessions_child_parent_fk_idx
on public.learning_sessions(child_id, parent_id);

create index if not exists study_plan_items_child_parent_fk_idx
on public.study_plan_items(child_id, parent_id);

create index if not exists study_plan_items_routine_id_fk_idx
on public.study_plan_items(routine_id);

create index if not exists child_checklist_items_child_parent_fk_idx
on public.child_checklist_items(child_id, parent_id);

create index if not exists study_session_checklists_child_parent_fk_idx
on public.study_session_checklists(child_id, parent_id);
