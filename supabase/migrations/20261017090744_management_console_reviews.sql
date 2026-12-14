begin;
create table qari_private.assessment_reviews (
 id uuid primary key default gen_random_uuid(),
 attempt_id uuid not null references public.recitation_attempts(id) on delete cascade,
 reviewer_id uuid,
 revision bigint not null,
 decision text not null check(decision in ('correct','incorrect','cannot_judge')),
 audio_quality text not null check(audio_quality in ('usable','noisy','unusable')),
 reason text not null check(length(btrim(reason)) between 3 and 1000),
 supersedes uuid references qari_private.assessment_reviews(id),
 created_at timestamptz not null default now(),
 unique(attempt_id,revision)
);
create table qari_private.learning_credits (
 id uuid primary key default gen_random_uuid(),
 child_id uuid not null references public.children(id) on delete cascade,
 item_id text not null references public.qaida_practice_items(id),
 attempt_id uuid not null references public.recitation_attempts(id) on delete cascade,
 review_id uuid references qari_private.assessment_reviews(id),
 source text not null check(source in ('model','admin_review','reference')),
 target_version text references qari_private.target_versions(id),
 revoked boolean not null default false,
 revoked_at timestamptz,
 created_at timestamptz not null default now(),
 unique(child_id,item_id)
);
create index on qari_private.assessment_reviews(attempt_id,revision desc);
alter table qari_private.assessment_reviews enable row level security;
alter table qari_private.learning_credits enable row level security;
revoke all on qari_private.assessment_reviews,qari_private.learning_credits from public,anon,authenticated;

-- Import only previously credited real passes. This does not fire reward triggers.
insert into qari_private.learning_credits(child_id,item_id,attempt_id,source,created_at)
select distinct on(p.child_id,p.item_id) p.child_id,p.item_id,a.id,'model',coalesce(p.completed_at,a.created_at)
from public.qaida_item_progress p join public.pronunciation_results r on r.id=p.result_id
join public.recitation_attempts a on a.id=r.attempt_id
where p.status='completed' and r.passed and qari_private.is_assessment_provider(r.provider)
order by p.child_id,p.item_id,p.completed_at,a.created_at;

create function qari_private.effective_result(p_attempt uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare a public.recitation_attempts%rowtype; r public.pronunciation_results%rowtype;
 v qari_private.assessment_reviews%rowtype; verdict text; source text; feedback text;
begin
 select * into a from public.recitation_attempts where id=p_attempt;
 if not found then return null; end if;
 select * into r from public.pronunciation_results where attempt_id=a.id;
 select * into v from qari_private.assessment_reviews where attempt_id=a.id order by revision desc limit 1;
 verdict:=case when v.id is not null then v.decision
   when r.passed and qari_private.is_assessment_provider(r.provider) then 'correct'
   when r.id is not null and r.provider_payload->>'combined_verdict'='different' then 'incorrect'
   when r.id is not null then 'cannot_judge' else 'unavailable' end;
 source:=case when v.id is not null then 'admin_review' else 'model' end;
 feedback:=case when v.id is null then coalesce(r.feedback,'Assessment unavailable.')
   when verdict='correct' then 'Reviewed and accepted.'
   when verdict='incorrect' then 'Reviewed. Listen to the example and practise again.'
   else 'Please record again so your pronunciation can be reviewed.' end;
 return (case when r.id is null then jsonb_build_object('id',a.id,'attempt_id',a.id,
   'parent_id',a.parent_id,'child_id',a.child_id,'provider','admin_review','passed',false,
   'created_at',a.created_at,'provider_payload','{}'::jsonb) else to_jsonb(r) end)
   || jsonb_build_object('model_result',case when r.id is not null then to_jsonb(r)-'provider_payload' else null end,
     'effective_verdict',verdict,'effective_source',source,'decision_version',a.decision_revision,
     'reviewed_at',v.created_at,'learner_feedback',feedback,'target_version',a.target_version,
     'progress_application_status',case
       when exists(select 1 from qari_private.learning_credits c where c.child_id=a.child_id and c.item_id=a.practice_item_id and not c.revoked) then 'credited'
       when a.practice_purpose='revision' then 'revision_only'
       when verdict='correct' then 'eligible' else 'not_eligible' end);
end $$;
create function qari_private.parent_effective_result(p_attempt uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if not qari_private.current_session_active() or not exists(select 1 from public.recitation_attempts
   where id=p_attempt and parent_id=auth.uid()) then raise exception 'Assessment unavailable.' using errcode='42501'; end if;
 return qari_private.effective_result(p_attempt);
end $$;
create function public.assessment_effective_result(p_attempt_id uuid) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.parent_effective_result(p_attempt_id) $$;

create function qari_private.credited_items(p_child uuid,p_takhti integer) returns text[]
language sql stable security definer set search_path='' as $$
 select coalesce(array_agg(c.item_id order by i.item_order),'{}')
 from qari_private.learning_credits c join public.qaida_practice_items i on i.id=c.item_id
 where c.child_id=p_child and i.takhti_number=p_takhti and not c.revoked
$$;
create function qari_private.apply_learning_credit(p_attempt uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare a public.recitation_attempts%rowtype; s public.lesson_sessions%rowtype; e jsonb;
 v_credit uuid; v_review uuid; v_done text[]; v_total integer; v_next text;
begin
 select * into a from public.recitation_attempts where id=p_attempt;
 if not found then raise exception 'Assessment unavailable.'; end if;
 perform 1 from public.children where id=a.child_id and parent_id=a.parent_id and is_active for update;
 if not found then return jsonb_build_object('status','learner_archived'); end if;
 e:=qari_private.effective_result(a.id);
 if e->>'effective_verdict'<>'correct' then raise exception 'An accepted result is required.' using errcode='42501'; end if;
 if a.practice_purpose<>'lesson' then return jsonb_build_object('status','revision_only'); end if;
 if exists(select 1 from qari_private.learning_credits where child_id=a.child_id and item_id=a.practice_item_id
   and (not revoked or revoked_at is null or a.created_at<=revoked_at)) then
   return jsonb_build_object('status','already_recorded');
 end if;
 select * into s from public.lesson_sessions where study_plan_item_id=a.study_plan_item_id
   and child_id=a.child_id and parent_id=a.parent_id for update;
 if not found or not(a.practice_item_id=any(s.scheduled_item_ids)) then
   return jsonb_build_object('status','session_mismatch');
 end if;
 if not exists(select 1 from qari_private.target_versions where id=a.target_version and item_id=a.practice_item_id
   and snapshot->>'reference_text'=a.expected_text and (snapshot->>'takhti_number')::integer=s.takhti_number) then
   return jsonb_build_object('status','target_changed');
 end if;
 select id into v_review from qari_private.assessment_reviews where attempt_id=a.id order by revision desc limit 1;
 insert into qari_private.learning_credits(child_id,item_id,attempt_id,review_id,source,target_version)
 values(a.child_id,a.practice_item_id,a.id,v_review,e->>'effective_source',a.target_version)
 on conflict(child_id,item_id) do update set attempt_id=excluded.attempt_id,review_id=excluded.review_id,
 source=excluded.source,target_version=excluded.target_version,revoked=false,revoked_at=null,created_at=now() returning id into v_credit;
 insert into public.qaida_item_progress(parent_id,child_id,study_plan_item_id,takhti_number,item_id,
   status,pronunciation_score,attempts_count,completed_at,result_id)
 values(a.parent_id,a.child_id,a.study_plan_item_id,s.takhti_number,a.practice_item_id,'completed',null,
   (select count(*) from public.recitation_attempts x where x.study_plan_item_id=a.study_plan_item_id
    and x.practice_item_id=a.practice_item_id and qari_private.effective_result(x.id)->>'effective_verdict' in ('correct','incorrect')),
   now(),(select id from public.pronunciation_results where attempt_id=a.id))
 on conflict(study_plan_item_id,item_id,parent_id) do update set status='completed',
   result_id=excluded.result_id,completed_at=excluded.completed_at,attempts_count=excluded.attempts_count;
 v_done:=qari_private.credited_items(a.child_id,s.takhti_number);
 -- Skip timestamps remain as history; the live skip view excludes earned credit.
 update public.lesson_sessions set skipped_item_ids=array_remove(skipped_item_ids,a.practice_item_id)
   where child_id=a.child_id and parent_id=a.parent_id and takhti_number=s.takhti_number;
 with next_items as (
   select x.id,(select i from unnest(x.scheduled_item_ids) with ordinality q(i,ord)
     where not(i=any(v_done)) and not(i=any(x.skipped_item_ids)) order by ord limit 1) as next_id
   from public.lesson_sessions x where x.child_id=a.child_id and x.parent_id=a.parent_id
     and x.takhti_number=s.takhti_number and (x.id=s.id or x.status='in_progress')
 ), changed as (
   update public.lesson_sessions x set completed_item_ids=v_done,current_item_id=n.next_id,
     status=case when n.next_id is null then 'completed' else 'in_progress' end,
     completed_at=case when n.next_id is null then coalesce(x.completed_at,now()) else null end
   from next_items n where x.id=n.id returning x.study_plan_item_id,x.status
 ) update public.study_plan_items p set status='completed' from changed x where p.id=x.study_plan_item_id and x.status='completed';
 select count(*) into v_total from public.qaida_practice_items where takhti_number=s.takhti_number;
 if v_total>0 and cardinality(v_done)=v_total then
   insert into public.takhti_completions(parent_id,child_id,study_plan_item_id,takhti_number,
     completed_items,total_items,total_attempts,average_score,evidence_source)
   values(a.parent_id,a.child_id,a.study_plan_item_id,s.takhti_number,v_total,v_total,
     (select count(*) from public.recitation_attempts x join public.qaida_practice_items i on i.id=x.practice_item_id
       where x.child_id=a.child_id and i.takhti_number=s.takhti_number
       and qari_private.effective_result(x.id)->>'effective_verdict' in ('correct','incorrect')),null,'assessment')
   on conflict(study_plan_item_id,parent_id) do update set evidence_source='assessment',takhti_completed=true,
     completed_items=excluded.completed_items,total_items=excluded.total_items,total_attempts=excluded.total_attempts;
   update public.children set current_takhti=least(10,current_takhti+1)
     where id=a.child_id and current_takhti=s.takhti_number;
 end if;
 return jsonb_build_object('status','credited','credit_id',v_credit);
end $$;

create function qari_private.review_assessment(p_request uuid,p_attempt uuid,p_revision bigint,
 p_decision text,p_quality text,p_reason text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_payload jsonb:=jsonb_build_array(p_attempt,p_revision,p_decision,p_quality,p_reason);
 v_prior jsonb; a public.recitation_attempts%rowtype; v_review uuid; v_progress jsonb;
begin
 v_prior:=qari_private.begin_admin_request(p_request,'review_assessment',v_payload,array['reviewer']);
 if v_prior is not null then return v_prior; end if;
 -- All learning mutations take the learner lock first, including another device.
 perform 1 from public.children where id=(select child_id from public.recitation_attempts where id=p_attempt) for update;
 select * into a from public.recitation_attempts where id=p_attempt for update;
 if not found then raise exception 'Assessment unavailable.'; end if;
 if a.decision_revision is distinct from p_revision then raise exception 'This review changed. Reload.' using errcode='40001'; end if;
 if a.processing_until>now() and a.status='submitted' then raise exception 'Assessment is still processing.' using errcode='55000'; end if;
 if p_decision in ('correct','incorrect') and (p_quality='unusable' or not exists(
   select 1 from storage.objects where bucket_id='recitation-recordings' and name=a.storage_path)) then
   raise exception 'A usable recording is required.' using errcode='22023';
 end if;
 insert into qari_private.assessment_reviews(attempt_id,reviewer_id,revision,decision,audio_quality,reason,supersedes)
 values(a.id,auth.uid(),p_revision+1,p_decision,p_quality,p_reason,
   (select id from qari_private.assessment_reviews where attempt_id=a.id order by revision desc limit 1)) returning id into v_review;
 update public.recitation_attempts set decision_revision=decision_revision+1 where id=a.id;
 if p_decision='correct' then v_progress:=qari_private.apply_learning_credit(a.id); end if;
 return qari_private.finish_admin_request(p_request,'review_assessment',v_payload,a.id::text,p_reason,
   jsonb_build_object('decision',p_decision,'review_id',v_review,'progress',v_progress),
   qari_private.effective_result(a.id)||jsonb_build_object('progress_application',v_progress));
end $$;
create function public.admin_review_assessment(p_request_id uuid,p_attempt_id uuid,p_revision bigint,
 p_decision text,p_audio_quality text,p_reason text) returns jsonb
language sql security invoker set search_path='' as $$
 select qari_private.review_assessment(p_request_id,p_attempt_id,p_revision,p_decision,p_audio_quality,p_reason)
$$;

create function qari_private.review_evidence(p_model jsonb) returns jsonb
language sql immutable set search_path='' as $$
 select jsonb_build_object('model',p_model->'model','model_revision',p_model->'model_revision',
 'status',p_model->'status','verdict',p_model->'verdict','expected_phonemes',p_model->'expected_phonemes',
 'observed_phonemes',p_model->'observed_phonemes','audio_quality',p_model->'audio_quality')
$$;
create function qari_private.assessment_detail(p_attempt uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare a public.recitation_attempts%rowtype; raw jsonb;
begin
 perform qari_private.require_console(array['reviewer'],false);
 select * into a from public.recitation_attempts where id=p_attempt;
 if not found then return null; end if;
 select provider_payload into raw from public.pronunciation_results where attempt_id=a.id;
 return jsonb_build_object('attempt',to_jsonb(a)-'storage_path'-'processing_token'-'error_message',
  'learner_name',(select display_name from public.children where id=a.child_id),
  'result',qari_private.effective_result(a.id)-'provider_payload',
  'muaalem',qari_private.review_evidence(raw),'zipformer',qari_private.review_evidence(raw->'zipformer'),
  'sound_match',raw->'decision'->'score',
  'teacher_audio_available',exists(select 1 from qari_private.target_versions t join storage.objects o on o.bucket_id='teacher-recordings' and o.name=t.snapshot->'teacher_audio'->>'path' where t.id=a.target_version),
  'reviews',coalesce((select jsonb_agg(to_jsonb(v) order by revision desc) from qari_private.assessment_reviews v where attempt_id=a.id),'[]'),
  'audio_available',exists(select 1 from storage.objects where bucket_id='recitation-recordings' and name=a.storage_path));
end $$;
create function public.admin_assessment_detail(p_attempt_id uuid) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.assessment_detail(p_attempt_id) $$;

create or replace function qari_private.complete_lesson_item(p_session_id uuid,p_item_id text,p_result_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare a public.recitation_attempts%rowtype; s public.lesson_sessions%rowtype; previous_rewards uuid[];
begin
 if not qari_private.current_session_active() then raise exception 'Sign in again.' using errcode='42501'; end if;
 select * into s from public.lesson_sessions where id=p_session_id and parent_id=auth.uid();
 select x.* into a from public.recitation_attempts x left join public.pronunciation_results r on r.attempt_id=x.id
   where (r.id=p_result_id or (r.id is null and x.id=p_result_id)) and x.parent_id=auth.uid()
     and x.study_plan_item_id=s.study_plan_item_id and x.practice_item_id=p_item_id;
 if a.id is null then raise exception 'Assessment does not match this lesson.' using errcode='42501'; end if;
 select coalesce(array_agg(id),'{}') into previous_rewards from public.learner_reward_events where child_id=a.child_id;
 perform qari_private.apply_learning_credit(a.id);
 select * into s from public.lesson_sessions where id=p_session_id;
 return qari_private.lesson_session_payload(s)||jsonb_build_object('new_reward',
  (select jsonb_build_object('id',id,'stars',stars,'kind',kind) from public.learner_reward_events
   where child_id=a.child_id and kind='takhti_mastery' and not(id=any(previous_rewards)) order by created_at desc limit 1));
end $$;

create function qari_private.judged_attempt_count(p_attempt uuid) returns integer
language plpgsql stable security definer set search_path='' as $$
declare a public.recitation_attempts%rowtype;
begin
 perform qari_private.parent_effective_result(p_attempt);
 select * into a from public.recitation_attempts where id=p_attempt;
 return (select count(*) from public.recitation_attempts x where x.parent_id=a.parent_id
   and x.child_id=a.child_id and x.study_plan_item_id=a.study_plan_item_id
   and x.practice_item_id=a.practice_item_id and x.practice_purpose=a.practice_purpose
   and x.expected_text=a.expected_text and x.created_at<=a.created_at
   and qari_private.effective_result(x.id)->>'effective_verdict' in ('correct','incorrect'));
end $$;
create function public.assessment_judged_attempt_count(p_attempt_id uuid) returns integer
language sql security invoker set search_path='' as $$ select qari_private.judged_attempt_count(p_attempt_id) $$;

revoke all on function qari_private.effective_result(uuid),qari_private.parent_effective_result(uuid),
 qari_private.credited_items(uuid,integer),qari_private.apply_learning_credit(uuid),
 qari_private.review_assessment(uuid,uuid,bigint,text,text,text),qari_private.review_evidence(jsonb),
 qari_private.assessment_detail(uuid),qari_private.judged_attempt_count(uuid) from public,anon,authenticated;
grant execute on function qari_private.parent_effective_result(uuid),qari_private.review_assessment(uuid,uuid,bigint,text,text,text),
 qari_private.assessment_detail(uuid),qari_private.judged_attempt_count(uuid) to authenticated;
revoke all on function public.assessment_effective_result(uuid),public.admin_assessment_detail(uuid),
 public.admin_review_assessment(uuid,uuid,bigint,text,text,text),public.assessment_judged_attempt_count(uuid) from public,anon;
grant execute on function public.assessment_effective_result(uuid),public.admin_assessment_detail(uuid),
 public.admin_review_assessment(uuid,uuid,bigint,text,text,text),public.assessment_judged_attempt_count(uuid) to authenticated;
commit;
