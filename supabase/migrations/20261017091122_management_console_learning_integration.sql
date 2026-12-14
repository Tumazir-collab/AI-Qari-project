begin;
create view qari_private.parent_learning_credits with(security_barrier=true) as
 select c.*,a.parent_id,a.study_plan_item_id from qari_private.learning_credits c
 join public.recitation_attempts a on a.id=c.attempt_id
 where a.parent_id=auth.uid() and qari_private.current_session_active() and not c.revoked;
grant select on qari_private.parent_learning_credits to authenticated;
create view public.learner_item_credits with(security_invoker=true,security_barrier=true) as
 select * from qari_private.parent_learning_credits;
grant select on public.learner_item_credits to authenticated;
create or replace view public.learner_revision_items with(security_invoker=true) as
select cr.parent_id,cr.child_id,cr.item_id,c.lesson_item_id,c.takhti_number,c.item_order,
 c.display_text,c.reference_text,cr.study_plan_item_id,s.id as session_id,plan.routine_id,
 plan.lesson_date,plan.session_time,plan.session_minutes,plan.reminder_minutes_before,
 plan.status,cr.created_at as completed_at
from public.learner_item_credits cr
join public.children ch on ch.id=cr.child_id and ch.is_active
join public.qaida_practice_items c on c.id=cr.item_id
join public.lesson_sessions s on s.study_plan_item_id=cr.study_plan_item_id and s.parent_id=cr.parent_id
join public.study_plan_items plan on plan.id=cr.study_plan_item_id;

create function qari_private.assert_parent_session() returns void
language plpgsql security definer set search_path='' as $$
begin
 if not qari_private.current_session_active() then raise exception 'Sign in again.' using errcode='42501'; end if;
end $$;
revoke all on function qari_private.assert_parent_session() from public,anon,authenticated;

-- Keep the established session preparation/skip rules and add the live session
-- guard. Replace only the exact model-only credit query in session creation.
do $$ declare v_name text; v_def text; v_old text;
begin
 foreach v_name in array array['start_lesson_session','prepare_recitation','mark_recitation_uploaded',
   'skip_lesson_item','save_study_routine','refresh_forecast'] loop
   select pg_get_functiondef(p.oid) into v_def from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='qari_private' and p.proname=v_name;
   if v_def is null then raise exception 'Missing learning function: %',v_name; end if;
   v_def:=regexp_replace(v_def,'\mbegin\M',E'begin\n  perform qari_private.assert_parent_session();','i');
   if v_name='start_lesson_session' then
     v_old:=$query$select coalesce(array_agg(distinct p.item_id), '{}') into v_done
  from public.qaida_item_progress p join public.pronunciation_results r on r.id=p.result_id
  where p.child_id=v_child.id and p.takhti_number=v_child.current_takhti
    and p.status='completed' and qari_private.is_assessment_provider(r.provider) and r.passed;$query$;
     if strpos(v_def,v_old)=0 then raise exception 'Session credit query drifted; inspect before migration.'; end if;
     v_def:=replace(v_def,v_old,'v_done:=qari_private.credited_items(v_child.id,v_child.current_takhti);');
   end if;
   execute v_def;
 end loop;
end $$;

create or replace function public.learner_progress_summary(p_child_id uuid,p_since timestamptz default null)
returns jsonb language sql security invoker set search_path='' as $$
 with results as (
   select a.*,public.assessment_effective_result(a.id) as effective
   from public.recitation_attempts a where a.child_id=p_child_id and a.parent_id=auth.uid()
    and (p_since is null or a.created_at>=p_since)
 ), judged as (select * from results where effective->>'effective_verdict' in ('correct','incorrect'))
 select jsonb_build_object('assessed_attempts',(select count(*) from judged),
  'passed_attempts',(select count(*) from judged where effective->>'effective_verdict'='correct'),
  'retry_attempts',(select count(*) from judged where effective->>'effective_verdict'='incorrect'),
  'uncertain_attempts',(select count(*) from results where effective->>'effective_verdict'='cannot_judge'),
   'average_score',(select avg(r.pronunciation_score) from public.pronunciation_results r join results a on a.id=r.attempt_id),
  'completed_sessions',(select count(*) from public.lesson_sessions where parent_id=auth.uid() and child_id=p_child_id and status='completed' and (p_since is null or completed_at>=p_since)),
  'daily',coalesce((select jsonb_agg(d) from (select (a.created_at at time zone 'Asia/Karachi')::date as day,
    avg(r.pronunciation_score) as average,count(*) as samples from judged a
    left join public.pronunciation_results r on r.attempt_id=a.id group by 1 order by 1) d),'[]'::jsonb),
  'suggested_letters',coalesce((select jsonb_agg(letter order by letter) from
    (select distinct unnest(r.weak_letters) as letter from public.pronunciation_results r
     join judged a on a.id=r.attempt_id where a.effective->>'effective_verdict'='incorrect') suggestions),'[]'::jsonb),
  'mastered_takhtis',(select count(distinct takhti_number) from public.takhti_completions
    where child_id=p_child_id and evidence_source='assessment' and takhti_completed),
  'legacy_completions',(select count(*) from public.takhti_completions where child_id=p_child_id and evidence_source='legacy'))
$$;
create or replace function public.learner_dashboard_summary(p_child_id uuid,p_today date)
returns jsonb language sql security invoker set search_path='' as $$
 select jsonb_build_object(
  'scheduled_count',(select count(*) from public.study_plan_items where child_id=p_child_id and status in ('scheduled','rescheduled')),
  'completed_count',(select count(*) from public.study_plan_items where child_id=p_child_id and status='completed'),
  'missed_count',(select count(*) from public.study_plan_items where child_id=p_child_id and status='missed'),
  'progress',public.learner_progress_summary(p_child_id,null),
  'latest_result',(select public.assessment_effective_result(a.id) from public.recitation_attempts a
    where a.child_id=p_child_id and a.parent_id=auth.uid()
    and public.assessment_effective_result(a.id)->>'effective_verdict'<>'unavailable'
    order by a.created_at desc,a.id desc limit 1),
  'next_plan_item',(select to_jsonb(p) from public.study_plan_items p
    left join public.lesson_sessions s on s.study_plan_item_id=p.id
    where p.child_id=p_child_id and p.parent_id=auth.uid() and p.takhti_number<=10
    and (s.status='in_progress' or p.status in ('scheduled','rescheduled'))
    order by (s.status='in_progress') desc nulls last,(p.lesson_date>=p_today) desc,p.lesson_date,p.session_time,p.id limit 1),
  'curriculum_completed',exists(select 1 from public.takhti_completions where child_id=p_child_id
    and takhti_number=10 and takhti_completed and evidence_source='assessment'))
$$;
create or replace view public.learner_attempt_history with(security_invoker=true) as
select a.id,a.parent_id,a.child_id,a.study_plan_item_id,a.practice_item_id,a.created_at,a.status,a.error_message,
 p.takhti_number,coalesce(c.display_text,a.expected_text) as display_text,
 r.id as result_id,r.provider,r.pronunciation_score,r.passed,r.feedback,r.weak_letters,a.practice_purpose,
 r.provider_payload->>'combined_verdict' as model_verdict,r.provider_payload->'matched_models' as matched_models,
 public.assessment_effective_result(a.id)->>'effective_verdict' as effective_verdict,
 public.assessment_effective_result(a.id)->>'effective_source' as effective_source,
 public.assessment_effective_result(a.id)->>'learner_feedback' as learner_feedback
from public.recitation_attempts a join public.study_plan_items p on p.id=a.study_plan_item_id
left join public.qaida_practice_items c on c.id=a.practice_item_id
left join public.pronunciation_results r on r.attempt_id=a.id;
commit;
