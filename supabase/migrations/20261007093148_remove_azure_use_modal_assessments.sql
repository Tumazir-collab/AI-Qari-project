-- Modal-only assessment rollout. User approved clearing development learning data.
begin;

create or replace function qari_private.is_assessment_provider(p_provider text)
returns boolean language sql immutable set search_path='' as $$
  select coalesce(p_provider='modal_ensemble',false)
$$;
revoke all on function qari_private.is_assessment_provider(text) from public,anon;
grant execute on function qari_private.is_assessment_provider(text) to authenticated,service_role;

create or replace function qari_private.model_sound_match(p_model jsonb)
returns boolean language sql immutable set search_path='' as $$
 select coalesce(
  p_model->>'verdict'='match' and coalesce(p_model->>'status','ok')='ok'
  and length(btrim(p_model->>'expected_phonemes'))>0
  and p_model->>'observed_phonemes'=p_model->>'expected_phonemes'
  and case when jsonb_typeof(p_model->'differences')='array'
    then jsonb_array_length(p_model->'differences')=0 else false end, false)
$$;
revoke all on function qari_private.model_sound_match(jsonb) from public,anon;
grant execute on function qari_private.model_sound_match(jsonb) to authenticated,service_role;

-- No fabricated scores for categorical model feedback.
alter table public.pronunciation_results
 alter column accuracy_score drop not null, alter column accuracy_score drop default,
 alter column fluency_score drop not null, alter column fluency_score drop default,
 alter column completeness_score drop not null, alter column completeness_score drop default,
 alter column pronunciation_score drop not null, alter column pronunciation_score drop default,
 alter column provider drop default;
alter table public.pronunciation_results add constraint modal_results_have_no_numeric_scores
 check (provider<>'modal_ensemble' or coalesce(
  accuracy_score is null and fluency_score is null and completeness_score is null and pronunciation_score is null
  and provider_payload->>'completion_policy'='either-model-match-v1',false));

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
  '{}'::text[],coalesce(p_assessment->>'feedback',''), 'modal_ensemble',v_raw)
 returning * into v_result;
 update public.recitation_attempts set status='assessed',assessed_at=now(),processing_token=null,
  processing_until=null,error_message=null where id=p_attempt_id;
 return to_jsonb(v_result)||jsonb_build_object('new_reward',
  (select jsonb_build_object('id',id,'stars',stars,'kind',kind) from public.learner_reward_events
    where result_id=v_result.id and kind='daily_effort'));
end $$;
revoke all on function public.finalize_recitation(uuid,uuid,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.finalize_recitation(uuid,uuid,jsonb,jsonb) to service_role;

-- Retire prior provider predicates in the existing progression routines. This updates existing bodies without replaying/rewriting old migrations.
do $$
declare v_function record; v_provider text; v_definition text;
begin
 for v_function in select p.oid from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where p.prokind='f' and n.nspname in ('public','qari_private') and p.proname in (
    'refresh_forecast','complete_lesson_item','start_lesson_session','learner_progress_summary',
    'learner_dashboard_summary','takhti_assessment_metrics','award_daily_effort') loop
  v_definition:=pg_get_functiondef(v_function.oid);
  for v_provider in select 'azure_speech'::text loop
   v_definition:=replace(v_definition,'r.provider='||quote_literal(v_provider),'qari_private.is_assessment_provider(r.provider)');
   v_definition:=replace(v_definition,'v_result.provider<>'||quote_literal(v_provider),'not qari_private.is_assessment_provider(v_result.provider)');
   v_definition:=replace(v_definition,'and provider='||quote_literal(v_provider),'and qari_private.is_assessment_provider(provider)');
  end loop;
  execute v_definition;
 end loop;
end $$;

do $$
declare v_definition text; v_provider text;
begin
 v_definition:=pg_get_viewdef('public.learner_revision_items'::regclass,true);
 for v_provider in select 'azure_speech'::text loop
  v_definition:=replace(v_definition,'r.provider = '||quote_literal(v_provider)||'::text','qari_private.is_assessment_provider(r.provider)');
 end loop;
 execute 'create or replace view public.learner_revision_items with(security_invoker=true) as '||v_definition;
end $$;

-- Append model feedback to owner-scoped history without exposing audio.
create or replace view public.learner_attempt_history with(security_invoker=true) as
 SELECT a.id,
    a.parent_id,
    a.child_id,
    a.study_plan_item_id,
    a.practice_item_id,
    a.created_at,
    a.status,
    a.error_message,
    p.takhti_number,
    COALESCE(c.display_text, a.expected_text) AS display_text,
    r.id AS result_id,
    r.provider,
    r.pronunciation_score,
    r.passed,
    r.feedback,
    r.weak_letters,
    a.practice_purpose,
    r.provider_payload->>'combined_verdict' as model_verdict,
    r.provider_payload->'matched_models' as matched_models
   FROM (((recitation_attempts a
     JOIN study_plan_items p ON ((p.id = a.study_plan_item_id)))
     LEFT JOIN qaida_practice_items c ON ((c.id = a.practice_item_id)))
     LEFT JOIN pronunciation_results r ON ((r.attempt_id = a.id)));

-- Development-only reset explicitly requested by the user. Accounts, learner
-- profile preferences, saved routines, catalog and bundled audio are retained.
delete from public.learner_reward_events;
delete from public.qaida_item_progress;
delete from public.takhti_completions;
delete from public.recitation_attempts;
delete from public.study_session_checklists;
delete from public.lesson_sessions;
delete from public.study_plan_items;
update public.children set current_takhti=1,learning_started=false;
update qari_private.reward_activation set activated_at=now();

-- Rebuild derived future schedules from the saved routines under each owner's
-- existing authorization context. The migration transaction restores claims.
do $$
declare v_child record; v_claims text:=current_setting('request.jwt.claims',true);
 v_today date:=(now() at time zone 'Asia/Karachi')::date;
begin
 for v_child in select c.id,c.parent_id from public.children c
  join public.child_study_routines r on r.child_id=c.id and r.parent_id=c.parent_id where c.is_active loop
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_child.parent_id,'role','authenticated')::text,true);
  perform qari_private.refresh_forecast(v_child.id,v_today,v_today+89);
 end loop;
 perform set_config('request.jwt.claims',coalesce(v_claims,''),true);
end $$;

commit;
