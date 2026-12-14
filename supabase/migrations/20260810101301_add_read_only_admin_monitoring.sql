-- Live deployment version: 20260810101301.
create schema if not exists private;

revoke all on schema private from public;
revoke all on schema private from anon;
grant usage on schema private to authenticated;

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (char_length(btrim(display_name)) between 2 and 120),
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

drop trigger if exists admin_users_set_updated_at on public.admin_users;
create trigger admin_users_set_updated_at
before update on public.admin_users
for each row
execute function public.set_updated_at();

alter table public.admin_users enable row level security;

drop policy if exists "Administrators can read own authorization" on public.admin_users;
create policy "Administrators can read own authorization"
on public.admin_users
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = user_id);

revoke all privileges on table public.admin_users from public;
revoke all privileges on table public.admin_users from anon;
revoke all privileges on table public.admin_users from authenticated;
grant select on table public.admin_users to authenticated;

create or replace function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    (select auth.uid()) is not null
    and exists (
      select 1
      from public.admin_users as admin_user
      where admin_user.user_id = (select auth.uid())
        and admin_user.is_active = true
    );
$$;

revoke execute on function private.is_admin() from public;
revoke execute on function private.is_admin() from anon;
revoke execute on function private.is_admin() from authenticated;
grant execute on function private.is_admin() to authenticated;

comment on function private.is_admin() is
  'Returns true only for an authenticated, active AI.QARI administrator.';

-- These security-barrier views are the only cross-family monitoring surface.
-- They deliberately omit phone numbers, birth years, recording paths, raw
-- provider payloads, and raw backend error messages.

create or replace view public.admin_parent_profiles
with (security_barrier = true)
as
select
  profile.id,
  profile.full_name,
  profile.email,
  lower(profile.full_name || ' ' || profile.email) as search_text,
  profile.created_at,
  profile.updated_at
from public.profiles as profile
where (select private.is_admin())
  and not exists (
    select 1
    from public.admin_users as admin_user
    where admin_user.user_id = profile.id
  );

create or replace view public.admin_family_settings
with (security_barrier = true)
as
select
  setting.parent_id,
  setting.study_days_per_week,
  setting.session_minutes,
  setting.repetitions_per_letter,
  setting.reminder_time,
  setting.created_at,
  setting.updated_at
from public.family_settings as setting
where (select private.is_admin());

create or replace view public.admin_children
with (security_barrier = true)
as
select
  child.id,
  child.parent_id,
  child.display_name,
  lower(child.display_name) as search_text,
  child.learning_pace,
  child.current_takhti,
  child.mastery_threshold,
  child.is_active,
  child.created_at,
  child.updated_at
from public.children as child
where (select private.is_admin());

create or replace view public.admin_child_study_routines
with (security_barrier = true)
as
select
  routine.id,
  routine.child_id,
  routine.parent_id,
  routine.study_days,
  routine.session_time,
  routine.session_minutes,
  routine.reminder_minutes_before,
  routine.is_active,
  routine.created_at,
  routine.updated_at
from public.child_study_routines as routine
where (select private.is_admin());

create or replace view public.admin_study_plan_items
with (security_barrier = true)
as
select
  plan.id,
  plan.routine_id,
  plan.child_id,
  plan.parent_id,
  plan.takhti_number,
  plan.lesson_date,
  plan.session_time,
  plan.session_minutes,
  plan.reminder_minutes_before,
  plan.status,
  plan.created_at,
  plan.updated_at
from public.study_plan_items as plan
where (select private.is_admin());

create or replace view public.admin_lesson_sessions
with (security_barrier = true)
as
select
  session.id,
  session.parent_id,
  session.child_id,
  session.study_plan_item_id,
  session.takhti_number,
  session.scheduled_date,
  session.scheduled_item_ids,
  session.completed_item_ids,
  session.current_item_id,
  session.status,
  session.created_at,
  session.updated_at
from public.lesson_sessions as session
where (select private.is_admin());

create or replace view public.admin_qaida_item_progress
with (security_barrier = true)
as
select
  progress.id,
  progress.parent_id,
  progress.child_id,
  progress.study_plan_item_id,
  progress.takhti_number,
  progress.item_id,
  progress.status,
  progress.pronunciation_score,
  progress.attempts_count,
  progress.completed_at,
  progress.created_at,
  progress.updated_at
from public.qaida_item_progress as progress
where (select private.is_admin());

create or replace view public.admin_takhti_completions
with (security_barrier = true)
as
select
  completion.id,
  completion.parent_id,
  completion.child_id,
  completion.study_plan_item_id,
  completion.takhti_number,
  completion.takhti_completed,
  completion.completed_items,
  completion.total_items,
  completion.total_attempts,
  completion.average_score,
  completion.weak_letters,
  completion.completed_at,
  completion.created_at,
  completion.updated_at
from public.takhti_completions as completion
where (select private.is_admin());

create or replace view public.admin_recitation_attempts
with (security_barrier = true)
as
select
  attempt.id,
  attempt.parent_id,
  attempt.child_id,
  attempt.study_plan_item_id,
  attempt.lesson_item_id,
  attempt.expected_text,
  attempt.status,
  case
    when attempt.status = 'failed' then 'Assessment failed. Review protected backend logs for details.'
    else null
  end as failure_summary,
  attempt.submitted_at,
  attempt.assessed_at,
  attempt.created_at,
  attempt.updated_at
from public.recitation_attempts as attempt
where (select private.is_admin());

create or replace view public.admin_pronunciation_results
with (security_barrier = true)
as
select
  result.id,
  result.attempt_id,
  result.parent_id,
  result.child_id,
  result.accuracy_score,
  result.fluency_score,
  result.completeness_score,
  result.pronunciation_score,
  result.passed,
  result.weak_letters,
  result.makharij_hints,
  result.feedback,
  result.provider,
  result.created_at,
  result.updated_at
from public.pronunciation_results as result
where (select private.is_admin());

create or replace view public.admin_pronunciation_letter_results
with (security_barrier = true)
as
select
  letter_result.id,
  letter_result.result_id,
  letter_result.parent_id,
  letter_result.child_id,
  letter_result.letter,
  letter_result.makharij_category,
  letter_result.letter_score,
  letter_result.hint,
  letter_result.needs_practice,
  letter_result.created_at,
  letter_result.updated_at
from public.pronunciation_letter_results as letter_result
where (select private.is_admin());

create or replace view public.admin_learning_activity
with (security_barrier = true)
as
select
  plan.id,
  plan.parent_id,
  parent.full_name as parent_name,
  parent.email as parent_email,
  plan.child_id,
  child.display_name as learner_name,
  lower(child.display_name || ' ' || parent.full_name || ' ' || parent.email) as search_text,
  plan.takhti_number,
  plan.lesson_date,
  plan.session_time,
  plan.session_minutes,
  plan.status as plan_status,
  session.status as lesson_session_status,
  session.current_item_id,
  cardinality(session.scheduled_item_ids) as scheduled_items,
  cardinality(session.completed_item_ids) as completed_items,
  plan.created_at,
  plan.updated_at
from public.study_plan_items as plan
join public.children as child on child.id = plan.child_id
join public.profiles as parent on parent.id = plan.parent_id
left join public.lesson_sessions as session
  on session.study_plan_item_id = plan.id
 and session.parent_id = plan.parent_id
where (select private.is_admin());

create or replace view public.admin_assessment_activity
with (security_barrier = true)
as
select
  attempt.id as attempt_id,
  attempt.parent_id,
  parent.full_name as parent_name,
  parent.email as parent_email,
  attempt.child_id,
  child.display_name as learner_name,
  lower(child.display_name || ' ' || parent.full_name || ' ' || parent.email) as search_text,
  attempt.study_plan_item_id,
  attempt.lesson_item_id,
  attempt.expected_text,
  attempt.status,
  case
    when attempt.status = 'failed' then 'Assessment failed. Review protected backend logs for details.'
    else null
  end as failure_summary,
  attempt.submitted_at,
  attempt.assessed_at,
  attempt.created_at,
  result.id as result_id,
  result.accuracy_score,
  result.fluency_score,
  result.completeness_score,
  result.pronunciation_score,
  result.passed,
  result.weak_letters,
  result.makharij_hints,
  result.feedback,
  result.provider
from public.recitation_attempts as attempt
join public.children as child on child.id = attempt.child_id
join public.profiles as parent on parent.id = attempt.parent_id
left join public.pronunciation_results as result on result.attempt_id = attempt.id
where (select private.is_admin());

do $$
declare
  view_name text;
begin
  foreach view_name in array array[
    'admin_parent_profiles',
    'admin_family_settings',
    'admin_children',
    'admin_child_study_routines',
    'admin_study_plan_items',
    'admin_lesson_sessions',
    'admin_qaida_item_progress',
    'admin_takhti_completions',
    'admin_recitation_attempts',
    'admin_pronunciation_results',
    'admin_pronunciation_letter_results',
    'admin_learning_activity',
    'admin_assessment_activity'
  ]
  loop
    execute format('revoke all privileges on table public.%I from public', view_name);
    execute format('revoke all privileges on table public.%I from anon', view_name);
    execute format('revoke all privileges on table public.%I from authenticated', view_name);
    execute format('grant select on table public.%I to authenticated', view_name);
  end loop;
end;
$$;

comment on table public.admin_users is
  'Pre-approved AI.QARI administrator identities. Provisioned only through trusted database tooling.';
