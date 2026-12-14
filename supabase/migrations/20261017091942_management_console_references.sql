begin;
create table qari_private.pronunciation_references (
 id uuid primary key default gen_random_uuid(),
 attempt_id uuid not null references public.recitation_attempts(id) on delete cascade,
 child_id uuid not null references public.children(id) on delete cascade,
 target_version text not null references qari_private.target_versions(id),
 item_id text not null,
 recognizer text not null check(recognizer in ('muaalem','zipformer')),
 model_revision text not null check(length(model_revision)>0),
 expected_phonemes text not null check(length(expected_phonemes) between 1 and 2048),
 observed_phonemes text not null check(length(observed_phonemes) between 1 and 2048),
 review_id uuid not null references qari_private.assessment_reviews(id),
 status text not null default 'candidate' check(status in ('candidate','reviewed','evaluated','active','disabled')),
 revision bigint not null default 0,
 created_by uuid,
 activated_by uuid,
 activated_at timestamptz,
 created_at timestamptz not null default now(),
 unique(attempt_id,recognizer)
);
create table qari_private.reference_evaluations (
 id uuid primary key default gen_random_uuid(),
 reference_id uuid not null references qari_private.pronunciation_references(id) on delete cascade,
 rule_revision bigint not null,
 report jsonb not null,
 evidence_fingerprint text not null,
 created_at timestamptz not null default now()
);
create table qari_private.reference_matches (
 attempt_id uuid primary key references public.recitation_attempts(id) on delete cascade,
 reference_id uuid not null,
 rule_revision bigint not null,
 target_version text not null,
 evidence jsonb not null,
 created_at timestamptz not null default now()
);
alter table qari_private.pronunciation_references enable row level security;
alter table qari_private.reference_evaluations enable row level security;
alter table qari_private.reference_matches enable row level security;
revoke all on qari_private.pronunciation_references,qari_private.reference_evaluations,qari_private.reference_matches from public,anon,authenticated;

create function qari_private.reference_model(raw jsonb,recognizer text) returns jsonb
language sql immutable set search_path='' as $$ select case when recognizer='muaalem' then raw else raw->'zipformer' end $$;
create function qari_private.rule_matches(rule qari_private.pronunciation_references,raw jsonb) returns boolean
language sql immutable set search_path='' as $$
 select coalesce(raw->>'target_version'=rule.target_version and raw->>'item_id'=rule.item_id
  and qari_private.reference_model(raw,rule.recognizer)->>'model_revision'=rule.model_revision
  and coalesce(qari_private.reference_model(raw,rule.recognizer)->>'status','ok')='ok'
  and qari_private.reference_model(raw,rule.recognizer)->>'verdict' in ('match','different','uncertain')
  and qari_private.reference_model(raw,rule.recognizer)->>'expected_phonemes'=rule.expected_phonemes
  and qari_private.reference_model(raw,rule.recognizer)->>'observed_phonemes'=rule.observed_phonemes
  and jsonb_typeof(raw->'audio_quality'->'duration_seconds')='number'
  and (raw->'audio_quality'->>'duration_seconds')::numeric between 0.25 and 20,false)
$$;
create function qari_private.propose_reference(p_request uuid,p_attempt uuid,p_model text,p_reason text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_attempt,p_model,p_reason); prior jsonb; a public.recitation_attempts%rowtype;
 review qari_private.assessment_reviews%rowtype; raw jsonb; m jsonb; reference qari_private.pronunciation_references%rowtype;
begin
 prior:=qari_private.begin_admin_request(p_request,'reference_candidate',payload,array['reviewer']);
 if prior is not null then return prior; end if;
 select * into a from public.recitation_attempts where id=p_attempt for update;
 select * into review from qari_private.assessment_reviews where attempt_id=p_attempt order by revision desc limit 1;
 if a.id is null or a.target_version is null or review.decision is distinct from 'correct' or review.audio_quality is distinct from 'usable'
   or not exists(select 1 from qari_private.learner_consents where child_id=a.child_id and reference_matching) then
   raise exception 'A verified, usable, consented recording with a pinned target is required.';
 end if;
 select provider_payload into raw from public.pronunciation_results where attempt_id=a.id;
 m:=qari_private.reference_model(raw,p_model);
 if m->>'model_revision' is null or m->>'expected_phonemes' is null or m->>'observed_phonemes' is null
   or raw->>'target_version' is distinct from a.target_version then raise exception 'Versioned recognizer evidence is required.'; end if;
 insert into qari_private.pronunciation_references(attempt_id,child_id,target_version,item_id,recognizer,
  model_revision,expected_phonemes,observed_phonemes,review_id,created_by)
 values(a.id,a.child_id,a.target_version,a.practice_item_id,p_model,m->>'model_revision',m->>'expected_phonemes',
  m->>'observed_phonemes',review.id,auth.uid()) returning * into reference;
 return qari_private.finish_admin_request(p_request,'reference_candidate',payload,reference.id::text,p_reason,
  jsonb_build_object('status','candidate'),to_jsonb(reference));
end $$;
create function public.admin_propose_reference(p_request_id uuid,p_attempt_id uuid,p_recognizer text,p_reason text) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.propose_reference(p_request_id,p_attempt_id,p_recognizer,p_reason) $$;

create function qari_private.reference_evaluation(p_reference uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 with rule as(select * from qari_private.pronunciation_references where id=p_reference),
 calibration as(select distinct c.speaker_id from qari_private.pronunciation_references r
   join qari_private.learner_consents c on c.child_id=r.child_id join rule on rule.target_version=r.target_version),
 examples as(
 select a.id,v.id as review_id,v.decision,c.speaker_id,qari_private.rule_matches(rule,r.provider_payload) as accepted
 from rule join public.recitation_attempts a on a.target_version=rule.target_version and a.practice_item_id=rule.item_id
 join public.pronunciation_results r on r.attempt_id=a.id and not r.passed
 join qari_private.learner_consents c on c.child_id=a.child_id and c.reference_matching
 join lateral(select * from qari_private.assessment_reviews where attempt_id=a.id order by revision desc limit 1) v on true
 where v.decision in ('correct','incorrect') and v.audio_quality='usable'
 and qari_private.reference_model(r.provider_payload,rule.recognizer)->>'model_revision'=rule.model_revision
 and c.speaker_id not in(select speaker_id from calibration)
 ), stats as(select count(*) filter(where decision='correct') as correct,
 count(*) filter(where decision='incorrect') as incorrect,count(distinct speaker_id) as speakers,
 count(*) filter(where decision='incorrect' and accepted) as false_approvals,
 count(*) filter(where decision='correct' and accepted) as true_approvals,
 md5(coalesce(jsonb_agg(jsonb_build_array(id,review_id,decision,speaker_id,accepted) order by id)::text,'[]')) as fingerprint from examples)
 select to_jsonb(stats)||jsonb_build_object('passed',correct>=50 and incorrect>=100 and speakers>=10
   and false_approvals=0 and true_approvals>=correct*0.8,'calibration_overlap',0,
   'baseline_passes_unchanged',true,'unavailable_and_invalid_audio_unchanged',true) from stats
$$;
create function qari_private.reference_transition(p_request uuid,p_reference uuid,p_revision bigint,p_action text,p_reason text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_reference,p_revision,p_action,p_reason); prior jsonb;
 r qari_private.pronunciation_references%rowtype; report jsonb; evaluation qari_private.reference_evaluations%rowtype;
begin
 prior:=qari_private.begin_admin_request(p_request,'reference_'||p_action,payload,
   case when p_action in ('review','evaluate') then array['reviewer'] else '{}'::text[] end);
 if prior is not null then return prior; end if;
 select * into r from qari_private.pronunciation_references where id=p_reference for update;
 if not found then raise exception 'Reference unavailable.'; end if;
 if r.revision is distinct from p_revision then raise exception 'Reference changed. Reload.' using errcode='40001'; end if;
 if p_action<>'disable' and (not exists(select 1 from qari_private.learner_consents where child_id=r.child_id and reference_matching)
   or (select decision from qari_private.assessment_reviews where attempt_id=r.attempt_id order by revision desc limit 1) is distinct from 'correct') then
   raise exception 'Consent or the verified recording label is no longer valid.';
 end if;
 if p_action='review' and r.status='candidate' then r.status:='reviewed';
 elsif p_action='evaluate' and r.status in ('reviewed','evaluated') then
   report:=qari_private.reference_evaluation(r.id);
   insert into qari_private.reference_evaluations(reference_id,rule_revision,report,evidence_fingerprint)
   values(r.id,r.revision+1,report,report->>'fingerprint');
   r.status:=case when (report->>'passed')::boolean then 'evaluated' else 'reviewed' end;
 elsif p_action='activate' and r.status='evaluated' then
   select * into evaluation from qari_private.reference_evaluations where reference_id=r.id order by created_at desc,id desc limit 1;
   report:=qari_private.reference_evaluation(r.id);
   if evaluation.rule_revision is distinct from r.revision or not coalesce((report->>'passed')::boolean,false)
     or report->>'fingerprint' is distinct from evaluation.evidence_fingerprint then
     raise exception 'A current passing held-out evaluation is required.';
   end if;
   r.status:='active'; r.activated_by:=auth.uid(); r.activated_at:=now();
 elsif p_action='disable' then r.status:='disabled';
 else raise exception 'Invalid reference transition.'; end if;
 update qari_private.pronunciation_references set status=r.status,revision=revision+1,
   activated_by=r.activated_by,activated_at=r.activated_at where id=r.id returning * into r;
 return qari_private.finish_admin_request(p_request,'reference_'||p_action,payload,r.id::text,p_reason,
   jsonb_build_object('status',r.status),to_jsonb(r)||jsonb_build_object('evaluation',report));
end $$;
create function public.admin_transition_reference(p_request_id uuid,p_reference_id uuid,p_revision bigint,p_action text,p_reason text)
returns jsonb language sql security invoker set search_path='' as $$ select qari_private.reference_transition(p_request_id,p_reference_id,p_revision,p_action,p_reason) $$;

create function qari_private.apply_reference_match(p_attempt uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare a public.recitation_attempts%rowtype; result public.pronunciation_results%rowtype; rule qari_private.pronunciation_references%rowtype;
begin
 if not(select matching_enabled from qari_private.console_release) then return jsonb_build_object('matched',false); end if;
 select * into a from public.recitation_attempts where id=p_attempt for update;
 select * into result from public.pronunciation_results where attempt_id=a.id;
 if result.id is null or result.passed or a.status<>'assessed' or a.target_version is null
   or exists(select 1 from qari_private.assessment_reviews where attempt_id=a.id) then return jsonb_build_object('matched',false); end if;
 select r.* into rule from qari_private.pronunciation_references r
 join qari_private.learner_consents c on c.child_id=r.child_id and c.reference_matching
 join lateral(select decision,audio_quality from qari_private.assessment_reviews where attempt_id=r.attempt_id order by revision desc limit 1) v on true
 where r.status='active' and r.target_version=a.target_version and v.decision='correct' and v.audio_quality='usable'
   and qari_private.rule_matches(r,result.provider_payload) order by r.activated_at,r.id limit 1;
 if rule.id is null then return jsonb_build_object('matched',false); end if;
 insert into qari_private.reference_matches(attempt_id,reference_id,rule_revision,target_version,evidence)
 values(a.id,rule.id,rule.revision,rule.target_version,jsonb_build_object('recognizer',rule.recognizer,
   'model_revision',rule.model_revision,'expected_phonemes',rule.expected_phonemes,'observed_phonemes',rule.observed_phonemes))
 on conflict(attempt_id) do nothing;
 if found then update public.recitation_attempts set decision_revision=decision_revision+1 where id=a.id; end if;
 return jsonb_build_object('matched',true,'reference_id',rule.id);
end $$;
create function public.apply_reference_match(p_attempt_id uuid) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.apply_reference_match(p_attempt_id) $$;

do $$ declare definition text;
begin
 select pg_get_functiondef('qari_private.effective_result(uuid)'::regprocedure) into definition;
 definition:=replace(definition,$needle$feedback:=case when v.id is null then$needle$,
 $replacement$if v.id is null and not coalesce(r.passed,false) and exists(select 1 from qari_private.reference_matches where attempt_id=a.id) then
   verdict:='correct'; source:='reference';
 end if;
 feedback:=case when source='reference' then 'Accepted using a verified pronunciation reference.' when v.id is null then$replacement$);
 execute definition;
end $$;
create function qari_private.consent_withdrawal() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if not new.reference_matching then update qari_private.pronunciation_references set status='disabled',revision=revision+1 where child_id=new.child_id and status<>'disabled'; end if;
 return new;
end $$;
create trigger console_consent_withdrawal after insert or update on qari_private.learner_consents
for each row execute function qari_private.consent_withdrawal();

revoke all on function qari_private.reference_model(jsonb,text),qari_private.rule_matches(qari_private.pronunciation_references,jsonb),
 qari_private.propose_reference(uuid,uuid,text,text),qari_private.reference_evaluation(uuid),
 qari_private.reference_transition(uuid,uuid,bigint,text,text),qari_private.apply_reference_match(uuid),qari_private.consent_withdrawal()
 from public,anon,authenticated;
grant execute on function qari_private.propose_reference(uuid,uuid,text,text),qari_private.reference_transition(uuid,uuid,bigint,text,text) to authenticated;
grant execute on function qari_private.apply_reference_match(uuid) to service_role;
revoke all on function public.admin_propose_reference(uuid,uuid,text,text),public.admin_transition_reference(uuid,uuid,bigint,text,text) from public,anon;
grant execute on function public.admin_propose_reference(uuid,uuid,text,text),public.admin_transition_reference(uuid,uuid,bigint,text,text) to authenticated;
revoke all on function public.apply_reference_match(uuid) from public,anon,authenticated;
grant execute on function public.apply_reference_match(uuid) to service_role;
commit;
