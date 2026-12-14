-- Preserve existing progress and rewards. Add rule-mapped guidance and separate uncertainty.
begin;

create or replace function public.finalize_recitation(p_attempt_id uuid,p_token uuid,p_assessment jsonb,p_letters jsonb)
returns jsonb language plpgsql set search_path='' as $$
declare v_attempt public.recitation_attempts%rowtype; v_result public.pronunciation_results%rowtype;
 v_raw jsonb:=p_assessment->'raw'; v_passed boolean;
begin
 select * into v_attempt from public.recitation_attempts where id=p_attempt_id
  and processing_token=p_token and status='submitted' for update;
 if not found then raise exception 'Assessment processing lease no longer belongs to this request.'; end if;
 if p_assessment->>'provider' is distinct from 'modal_ensemble'
  or v_raw->>'item_id' is distinct from v_attempt.practice_item_id
  or v_raw->>'completion_policy' is distinct from 'either-model-match-v1' then
  raise exception 'Unsupported or mismatched model assessment.' using errcode='42501';
 end if;
 -- Independently enforce the user-approved OR policy on trusted model evidence.
 v_passed:=qari_private.model_sound_match(v_raw) or (
  v_raw->'zipformer'->>'status'='ok'
  and v_raw->'zipformer'->>'item_id'=v_attempt.practice_item_id
  and qari_private.model_sound_match(v_raw->'zipformer'));
 v_passed:=coalesce(v_passed,false);
 insert into public.pronunciation_results(attempt_id,parent_id,child_id,accuracy_score,fluency_score,
  completeness_score,pronunciation_score,passed,weak_letters,makharij_hints,feedback,provider,provider_payload)
 values(v_attempt.id,v_attempt.parent_id,v_attempt.child_id,null,null,null,null,v_passed,
  case when v_passed then '{}'::text[] else array(select jsonb_array_elements_text(p_assessment->'weak_letters')) end,
  array(select jsonb_array_elements_text(coalesce(p_assessment->'makharij_hints','[]'::jsonb))),coalesce(p_assessment->>'feedback',''), 'modal_ensemble',v_raw)
 returning * into v_result;
 insert into public.pronunciation_letter_results
  (result_id,parent_id,child_id,letter,makharij_category,letter_score,detail_source,hint,needs_practice)
 select v_result.id,v_attempt.parent_id,v_attempt.child_id,x.letter,x.makharij_category,
   null,'rule_mapped',x.hint,coalesce(x.needs_practice,false)
 from jsonb_to_recordset(coalesce(p_letters,'[]'::jsonb))
   as x(letter text,makharij_category text,hint text,needs_practice boolean)
 where not v_passed;
 update public.recitation_attempts set status='assessed',assessed_at=now(),processing_token=null,
  processing_until=null,error_message=null where id=p_attempt_id;
 return to_jsonb(v_result)||jsonb_build_object('new_reward',
  (select jsonb_build_object('id',id,'stars',stars,'kind',kind) from public.learner_reward_events
    where result_id=v_result.id and kind='daily_effort'));
end $$;
revoke all on function public.finalize_recitation(uuid,uuid,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.finalize_recitation(uuid,uuid,jsonb,jsonb) to service_role;


create or replace function public.learner_progress_summary(p_child_id uuid,p_since timestamptz default null)
returns jsonb language sql security invoker set search_path='' as $$
  with results as (
    select r.*,a.assessed_at from public.pronunciation_results r
      join public.recitation_attempts a on a.id=r.attempt_id
    where r.parent_id=auth.uid() and r.child_id=p_child_id and qari_private.is_assessment_provider(r.provider)
      and a.status='assessed' and (p_since is null or a.assessed_at>=p_since)
  ), daily as (
    select (assessed_at at time zone 'Asia/Karachi')::date as day,avg(pronunciation_score) as average,count(*) as samples
    from results group by 1 order by 1
  ), suggestions as (select distinct unnest(weak_letters) as letter from results)
  select jsonb_build_object(
    'assessed_attempts',(select count(*) from results),
    'passed_attempts',(select count(*) from results where passed),
    'retry_attempts',(select count(*) from results where not passed and provider_payload->>'combined_verdict'='different'),
    'uncertain_attempts',(select count(*) from results where not passed and coalesce(provider_payload->>'combined_verdict','uncertain')<>'different'),
    'average_score',(select avg(pronunciation_score) from results),
    'completed_sessions',(select count(*) from public.lesson_sessions where parent_id=auth.uid() and child_id=p_child_id and status='completed' and (p_since is null or coalesce(completed_at,scheduled_date::timestamp at time zone 'Asia/Karachi')>=p_since)),
    'mastered_takhtis',(select count(distinct takhti_number) from public.takhti_completions where parent_id=auth.uid() and child_id=p_child_id and evidence_source='assessment' and (p_since is null or completed_at>=p_since)),
    'legacy_completions',(select count(*) from public.takhti_completions where parent_id=auth.uid() and child_id=p_child_id and evidence_source='legacy' and (p_since is null or completed_at>=p_since)),
    'daily',coalesce((select jsonb_agg(to_jsonb(daily)) from daily),'[]'::jsonb),
    'suggested_letters',coalesce((select jsonb_agg(letter order by letter) from suggestions),'[]'::jsonb))
$$;
revoke all on function public.learner_progress_summary(uuid,timestamptz) from public,anon;
grant execute on function public.learner_progress_summary(uuid,timestamptz) to authenticated;


create or replace function public.learner_dashboard_summary(p_child_id uuid,p_today date)
returns jsonb language sql security invoker set search_path='' as $$
  select jsonb_build_object(
    'scheduled_count',(select count(*) from public.study_plan_items where child_id=p_child_id and parent_id=auth.uid() and status in ('scheduled','rescheduled')),
    'completed_count',(select count(*) from public.study_plan_items where child_id=p_child_id and parent_id=auth.uid() and status='completed'),
    'missed_count',(select count(*) from public.study_plan_items where child_id=p_child_id and parent_id=auth.uid() and status='missed'),
    'progress',public.learner_progress_summary(p_child_id,null),
    'latest_result',(select (to_jsonb(r)-'provider_payload') || jsonb_build_object('provider_payload',jsonb_build_object('combined_verdict',r.provider_payload->>'combined_verdict')) from public.pronunciation_results r
      join public.recitation_attempts a on a.id=r.attempt_id
      where r.child_id=p_child_id and r.parent_id=auth.uid() and qari_private.is_assessment_provider(r.provider) and a.status='assessed'
      order by r.created_at desc,r.id desc limit 1),
    'next_plan_item',(select to_jsonb(p) from public.study_plan_items p
      left join public.lesson_sessions s on s.study_plan_item_id=p.id
      where p.child_id=p_child_id and p.parent_id=auth.uid() and p.takhti_number <= 10 and (s.status='in_progress' or p.status in ('scheduled','rescheduled'))
      order by (s.status='in_progress') desc nulls last,(p.lesson_date>=p_today) desc,p.lesson_date,p.session_time,p.id limit 1))
  || jsonb_build_object('curriculum_completed',exists(select 1 from public.takhti_completions where child_id=p_child_id and parent_id=auth.uid() and takhti_number=10 and takhti_completed and evidence_source='assessment'))
$$;

create or replace function public.takhti_assessment_metrics(p_child_id uuid,p_takhti integer,p_plan_id uuid)
returns jsonb language sql security invoker set search_path='' as $$
  with results as (
    select r.pronunciation_score,r.passed,r.weak_letters,r.provider_payload,a.study_plan_item_id from public.pronunciation_results r
      join public.recitation_attempts a on a.id=r.attempt_id
      join public.study_plan_items p on p.id=a.study_plan_item_id
    where r.parent_id=auth.uid() and r.child_id=p_child_id and p.takhti_number=p_takhti
      and a.status='assessed' and qari_private.is_assessment_provider(r.provider)
  ) select jsonb_build_object('total_attempts',count(*),'average_score',avg(pronunciation_score),
    'current_plan_average_score',avg(pronunciation_score) filter(where study_plan_item_id=p_plan_id),
    'current_plan_retry_count',count(*) filter(where study_plan_item_id=p_plan_id and not passed and provider_payload->>'combined_verdict'='different'),
    'weak_letters',coalesce((select jsonb_agg(letter order by letter) from (select distinct unnest(weak_letters) as letter from results) letters),'[]'::jsonb))
  from results
$$;

commit;
