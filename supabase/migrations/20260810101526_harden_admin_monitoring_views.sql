-- Live deployment version: 20260810101526.
-- Keep the privileged cross-family read logic outside the exposed API schema.
-- Public views are security-invoker wrappers; the private views retain the
-- explicit private.is_admin() guard and expose only sanitized columns.

alter view public.admin_parent_profiles set schema private;
alter view public.admin_family_settings set schema private;
alter view public.admin_children set schema private;
alter view public.admin_child_study_routines set schema private;
alter view public.admin_study_plan_items set schema private;
alter view public.admin_lesson_sessions set schema private;
alter view public.admin_qaida_item_progress set schema private;
alter view public.admin_takhti_completions set schema private;
alter view public.admin_recitation_attempts set schema private;
alter view public.admin_pronunciation_results set schema private;
alter view public.admin_pronunciation_letter_results set schema private;
alter view public.admin_learning_activity set schema private;
alter view public.admin_assessment_activity set schema private;

create view public.admin_parent_profiles
with (security_invoker = true, security_barrier = true)
as select * from private.admin_parent_profiles;

create view public.admin_family_settings
with (security_invoker = true, security_barrier = true)
as select * from private.admin_family_settings;

create view public.admin_children
with (security_invoker = true, security_barrier = true)
as select * from private.admin_children;

create view public.admin_child_study_routines
with (security_invoker = true, security_barrier = true)
as select * from private.admin_child_study_routines;

create view public.admin_study_plan_items
with (security_invoker = true, security_barrier = true)
as select * from private.admin_study_plan_items;

create view public.admin_lesson_sessions
with (security_invoker = true, security_barrier = true)
as select * from private.admin_lesson_sessions;

create view public.admin_qaida_item_progress
with (security_invoker = true, security_barrier = true)
as select * from private.admin_qaida_item_progress;

create view public.admin_takhti_completions
with (security_invoker = true, security_barrier = true)
as select * from private.admin_takhti_completions;

create view public.admin_recitation_attempts
with (security_invoker = true, security_barrier = true)
as select * from private.admin_recitation_attempts;

create view public.admin_pronunciation_results
with (security_invoker = true, security_barrier = true)
as select * from private.admin_pronunciation_results;

create view public.admin_pronunciation_letter_results
with (security_invoker = true, security_barrier = true)
as select * from private.admin_pronunciation_letter_results;

create view public.admin_learning_activity
with (security_invoker = true, security_barrier = true)
as select * from private.admin_learning_activity;

create view public.admin_assessment_activity
with (security_invoker = true, security_barrier = true)
as select * from private.admin_assessment_activity;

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
    execute format('revoke all privileges on table private.%I from public', view_name);
    execute format('revoke all privileges on table private.%I from anon', view_name);
    execute format('revoke all privileges on table private.%I from authenticated', view_name);
    execute format('grant select on table private.%I to authenticated', view_name);

    execute format('revoke all privileges on table public.%I from public', view_name);
    execute format('revoke all privileges on table public.%I from anon', view_name);
    execute format('revoke all privileges on table public.%I from authenticated', view_name);
    execute format('grant select on table public.%I to authenticated', view_name);
  end loop;
end;
$$;

comment on schema private is
  'Unexposed authorization and sanitized monitoring implementation for AI.QARI.';
