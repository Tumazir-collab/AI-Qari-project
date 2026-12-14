-- Experimental text-based Decisions score. No history reset or reward changes.
begin;

create or replace function qari_private.decision_sound_score(p_decision jsonb)
returns numeric language sql immutable set search_path='' as $$
 select case when p_decision->>'status'='ok'
   and p_decision->>'provider'='openai_decisions'
   and p_decision->>'model'='gpt-6-luna'
   and p_decision->>'rubric'='qaida-phonetic-match-v1'
   and jsonb_typeof(p_decision->'score')='number'
 then case when (p_decision->>'score')::numeric between 0 and 100
   then (p_decision->>'score')::numeric end end
$$;
revoke all on function qari_private.decision_sound_score(jsonb) from public,anon,authenticated;
grant execute on function qari_private.decision_sound_score(jsonb) to service_role;

-- Preserve the original score columns: Decisions is a separate similarity estimate.
alter table public.pronunciation_results drop constraint modal_results_have_no_numeric_scores;
alter table public.pronunciation_results add constraint modal_results_have_supported_scoring
 check (provider<>'modal_ensemble' or coalesce(
   accuracy_score is null and fluency_score is null and completeness_score is null and pronunciation_score is null
   and provider_payload->>'completion_policy' in ('either-model-match-v1','either-model-or-openai-score-v1'),false));

create or replace function public.finalize_recitation(p_attempt_id uuid,p_token uuid,p_assessment jsonb,p_letters jsonb)
returns jsonb language plpgsql set search_path='' as $$
declare v_attempt public.recitation_attempts%rowtype; v_result public.pronunciation_results%rowtype;
 v_raw jsonb:=p_assessment->'raw'; v_passed boolean; v_score numeric;
begin
 select * into v_attempt from public.recitation_attempts where id=p_attempt_id
  and processing_token=p_token and status='submitted' for update;
 if not found then raise exception 'Assessment processing lease no longer belongs to this request.'; end if;
 if p_assessment->>'provider' is distinct from 'modal_ensemble'
  or v_raw->>'item_id' is distinct from v_attempt.practice_item_id
  or coalesce(v_raw->>'completion_policy','') not in ('either-model-match-v1','either-model-or-openai-score-v1') then
  raise exception 'Unsupported or mismatched model assessment.' using errcode='42501';
 end if;
 -- Exact sound matches retain their original independent OR policy.
 v_passed:=coalesce(qari_private.model_sound_match(v_raw) or (
  v_raw->'zipformer'->>'status'='ok'
  and v_raw->'zipformer'->>'item_id'=v_attempt.practice_item_id
  and qari_private.model_sound_match(v_raw->'zipformer')),false);
 if not v_passed and v_raw->>'completion_policy'='either-model-or-openai-score-v1' then
  v_score:=qari_private.decision_sound_score(v_raw->'decision');
  if v_raw->'decision'->>'status'='ok' and v_score is null then
    raise exception 'Invalid decision score.' using errcode='42501';
  end if;
  v_passed:=coalesce(v_score>=70,false);
  v_raw:=v_raw||jsonb_build_object('combined_verdict',case
    when v_passed then 'match' when v_score is not null then 'different'
    when v_raw->'decision'->>'status'='unavailable' then 'uncertain'
    else coalesce(v_raw->>'combined_verdict','uncertain') end);
 end if;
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

-- Include the optional decision in the existing compact parent summary.
create or replace function public.learner_dashboard_summary(p_child_id uuid,p_today date)
returns jsonb language sql security invoker set search_path='' as $$
 select jsonb_build_object(
    'scheduled_count',(select count(*) from public.study_plan_items where child_id=p_child_id and parent_id=auth.uid() and status in ('scheduled','rescheduled')),
    'completed_count',(select count(*) from public.study_plan_items where child_id=p_child_id and parent_id=auth.uid() and status='completed'),
    'missed_count',(select count(*) from public.study_plan_items where child_id=p_child_id and parent_id=auth.uid() and status='missed'),
    'progress',public.learner_progress_summary(p_child_id,null),
    'latest_result',(select (to_jsonb(r)-'provider_payload') || jsonb_build_object('provider_payload',jsonb_build_object(
      'combined_verdict',r.provider_payload->>'combined_verdict','decision',r.provider_payload->'decision')) from public.pronunciation_results r
      join public.recitation_attempts a on a.id=r.attempt_id
      where r.child_id=p_child_id and r.parent_id=auth.uid() and qari_private.is_assessment_provider(r.provider) and a.status='assessed'
      order by r.created_at desc,r.id desc limit 1),
    'next_plan_item',(select to_jsonb(p) from public.study_plan_items p
      left join public.lesson_sessions s on s.study_plan_item_id=p.id
      where p.child_id=p_child_id and p.parent_id=auth.uid() and p.takhti_number<=10 and (s.status='in_progress' or p.status in ('scheduled','rescheduled'))
      order by (s.status='in_progress') desc nulls last,(p.lesson_date>=p_today) desc,p.lesson_date,p.session_time,p.id limit 1))
  || jsonb_build_object('curriculum_completed',exists(select 1 from public.takhti_completions where child_id=p_child_id and parent_id=auth.uid() and takhti_number=10 and takhti_completed and evidence_source='assessment'))
$$;

commit;
