-- Two temporary, user-requested acceptance rules. Keep historical grades intact.
begin;

create or replace function qari_private.pronunciation_exception(p_model jsonb,p_item_id text,p_secondary boolean default false)
returns text language sql immutable set search_path='' as $$
 select case when p_model->>'item_id'=p_item_id
   and p_model->>'verdict' in ('match','different','uncertain')
   and (p_model->>'status'='ok' or (not p_secondary and not (p_model ? 'status')))
   and jsonb_typeof(p_model->'expected_phonemes')='string'
   and jsonb_typeof(p_model->'observed_phonemes')='string'
   and length(p_model->>'expected_phonemes') between 1 and 2048
   and length(p_model->>'observed_phonemes') between 1 and 2048
   and p_model->>'expected_phonemes'<>p_model->>'observed_phonemes'
 then case
   when p_item_id='takhti-1-thaa-0' and p_model->>'expected_phonemes'='ثَاا'
     and p_model->>'observed_phonemes'='سَاا' then 'thaa-seen'
   when translate(p_model->>'expected_phonemes','یے','يي')=
     translate(p_model->>'observed_phonemes','یے','يي') then 'yeh-forms'
 end end
$$;
revoke all on function qari_private.pronunciation_exception(jsonb,text,boolean) from public,anon,authenticated;
grant execute on function qari_private.pronunciation_exception(jsonb,text,boolean) to service_role;

create or replace function qari_private.assessment_sound_score(p_raw jsonb)
returns numeric language sql immutable set search_path='' as $$
 select case when p_raw->'decision'->>'provider'='app_exception' then
   case when p_raw->'decision'->>'status'='ok'
     and p_raw->'decision'->>'rubric'='qaida-pronunciation-exceptions-v1'
     and jsonb_typeof(p_raw->'decision'->'score')='number'
   then case when (p_raw->'decision'->>'score')::numeric=70
     and (qari_private.pronunciation_exception(p_raw,p_raw->>'item_id',false)=p_raw->'decision'->>'rule'
       or qari_private.pronunciation_exception(p_raw->'zipformer',p_raw->>'item_id',true)=p_raw->'decision'->>'rule')
   then 70::numeric end end
 else qari_private.decision_sound_score(p_raw->'decision') end
$$;
revoke all on function qari_private.assessment_sound_score(jsonb) from public,anon,authenticated;
grant execute on function qari_private.assessment_sound_score(jsonb) to service_role;

alter table public.pronunciation_results drop constraint modal_results_have_supported_scoring;
alter table public.pronunciation_results add constraint modal_results_have_supported_scoring
 check (provider<>'modal_ensemble' or coalesce(
   accuracy_score is null and fluency_score is null and completeness_score is null and pronunciation_score is null
   and provider_payload->>'completion_policy' in ('either-model-match-v1','either-model-or-openai-score-v1','either-model-or-scored-match-v2'),false));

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
  or coalesce(v_raw->>'completion_policy','') not in ('either-model-match-v1','either-model-or-openai-score-v1','either-model-or-scored-match-v2') then
  raise exception 'Unsupported or mismatched model assessment.' using errcode='42501';
 end if;
 -- Exact sound matches retain their original independent OR policy.
 v_passed:=coalesce(qari_private.model_sound_match(v_raw) or (
  v_raw->'zipformer'->>'status'='ok'
  and v_raw->'zipformer'->>'item_id'=v_attempt.practice_item_id
  and qari_private.model_sound_match(v_raw->'zipformer')),false);
 if not v_passed and v_raw->>'completion_policy' in ('either-model-or-openai-score-v1','either-model-or-scored-match-v2') then
  v_score:=case when v_raw->>'completion_policy'='either-model-or-scored-match-v2'
    then qari_private.assessment_sound_score(v_raw)
    else qari_private.decision_sound_score(v_raw->'decision') end;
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

commit;
