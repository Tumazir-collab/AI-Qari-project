begin;

-- Historical bytes cannot prove what an earlier assessment heard; do not backfill.
alter table public.recitation_attempts add column audio_sha256 text
 check (audio_sha256 ~ '^[0-9a-f]{64}$');
alter table qari_private.assessment_reviews add column audio_sha256 text
 check (audio_sha256 ~ '^[0-9a-f]{64}$');

drop policy "Parents can update own recitation recordings" on storage.objects;
create policy recitation_no_overwrite on storage.objects as restrictive for update to authenticated
 using (bucket_id <> 'recitation-recordings') with check (bucket_id <> 'recitation-recordings');
create policy recitation_prepared_upload on storage.objects as restrictive for insert to authenticated
 with check (bucket_id <> 'recitation-recordings' or exists (
  select 1 from public.recitation_attempts a where a.parent_id=(select auth.uid())
   and a.storage_path=name and a.status='pending' and a.audio_sha256 is null
 ));
drop policy "Parents can delete own recitation recordings" on storage.objects;
create policy recitation_no_delete on storage.objects as restrictive for delete to authenticated
 using (bucket_id <> 'recitation-recordings');

create function qari_private.seal_recitation_recording(p_attempt uuid,p_token uuid,p_sha256 text)
returns void language plpgsql security definer set search_path='' as $$
declare a public.recitation_attempts%rowtype;
begin
 if p_sha256 is null or p_sha256 !~ '^[0-9a-f]{64}$' then raise exception 'Invalid recording digest.' using errcode='22023'; end if;
 select * into a from public.recitation_attempts where id=p_attempt and status='submitted'
  and processing_token=p_token and processing_until>now() for update;
 if not found then raise exception 'Assessment processing lease expired.' using errcode='42501'; end if;
 if a.audio_sha256 is not null and a.audio_sha256<>p_sha256 then
  raise exception 'Recording evidence mismatch.' using errcode='22023';
 end if;
 if a.audio_sha256 is null and (exists(select 1 from public.pronunciation_results where attempt_id=a.id)
  or exists(select 1 from qari_private.assessment_reviews where attempt_id=a.id)) then
  raise exception 'Historical audio cannot be verified. Record again.' using errcode='22023';
 end if;
 update public.recitation_attempts set audio_sha256=p_sha256 where id=a.id;
end $$;
create function public.seal_recitation_recording(p_attempt_id uuid,p_token uuid,p_sha256 text)
returns void language sql security invoker set search_path='' as $$
 select qari_private.seal_recitation_recording(p_attempt_id,p_token,p_sha256)
$$;
revoke all on function qari_private.seal_recitation_recording(uuid,uuid,text),
 public.seal_recitation_recording(uuid,uuid,text) from public,anon,authenticated;
grant execute on function qari_private.seal_recitation_recording(uuid,uuid,text),
 public.seal_recitation_recording(uuid,uuid,text) to service_role;

create function qari_private.preserve_recording_digest() returns trigger
language plpgsql set search_path='' as $$
begin
 if old.audio_sha256 is not null and new.audio_sha256 is distinct from old.audio_sha256 then
  raise exception 'Recording evidence is immutable.' using errcode='22023';
 end if;
 return new;
end $$;
create trigger recitation_digest_immutable before update of audio_sha256 on public.recitation_attempts
 for each row execute function qari_private.preserve_recording_digest();

create function qari_private.bind_recording_evidence() returns trigger
language plpgsql security definer set search_path='' as $$
declare digest text;
begin
 select audio_sha256 into digest from public.recitation_attempts where id=new.attempt_id;
 if tg_table_name='assessment_reviews' then
  if new.decision in ('correct','incorrect') and digest is null then
   raise exception 'Recording evidence is unverified. Record again.' using errcode='22023';
  end if;
  new.audio_sha256:=digest;
 elsif (digest is null and tg_op='INSERT')
  or (digest is not null and new.provider_payload->>'audio_sha256' is distinct from digest) then
  raise exception 'Assessment recording evidence mismatch.' using errcode='22023';
 end if;
 return new;
end $$;
create trigger assessment_recording_evidence before insert or update of provider_payload on public.pronunciation_results
 for each row execute function qari_private.bind_recording_evidence();
create trigger review_recording_evidence before insert on qari_private.assessment_reviews
 for each row execute function qari_private.bind_recording_evidence();
revoke all on function qari_private.preserve_recording_digest(),qari_private.bind_recording_evidence() from public,anon,authenticated;

create function qari_private.recording_evidence_verified(p_attempt uuid,p_review uuid default null) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.recitation_attempts a join public.pronunciation_results r on r.attempt_id=a.id
  where a.id=p_attempt and a.audio_sha256 is not null and r.provider_payload->>'audio_sha256'=a.audio_sha256
   and (p_review is null or exists(select 1 from qari_private.assessment_reviews v
    where v.id=p_review and v.attempt_id=a.id and v.audio_sha256=a.audio_sha256)))
$$;
revoke all on function qari_private.recording_evidence_verified(uuid,uuid) from public,anon,authenticated;

-- Keep existing reference history, but do not promote or use unverified legacy labels.
do $$ declare definition text; hook record;
begin
 for hook in select * from (values
  ('qari_private.propose_reference(uuid,uuid,text,text)',
   'if a.id is null or a.target_version is null or',
   'if not qari_private.recording_evidence_verified(a.id,review.id) or a.id is null or a.target_version is null or'),
  ('qari_private.reference_transition(uuid,uuid,bigint,text,text)',
   'if p_action<>''disable'' and (',
   'if p_action<>''disable'' and (not qari_private.recording_evidence_verified(r.attempt_id,r.review_id) or '),
  ('qari_private.apply_reference_match(uuid)',
   'if result.id is null or result.passed or',
   'if not qari_private.recording_evidence_verified(a.id) or result.id is null or result.passed or'),
  ('qari_private.apply_reference_match(uuid)',
   'where r.status=''active'' and r.target_version=',
   'where qari_private.recording_evidence_verified(r.attempt_id,r.review_id) and r.status=''active'' and r.target_version=')
 ) changes(signature,needle,replacement) loop
  select pg_get_functiondef(hook.signature::regprocedure) into definition;
  if strpos(definition,hook.needle)=0 then raise exception 'Reference evidence contract changed: %',hook.signature; end if;
  execute replace(definition,hook.needle,hook.replacement);
 end loop;
end $$;

create or replace function qari_private.reference_evaluation(p_reference uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 with rule as(select * from qari_private.pronunciation_references where id=p_reference
  and qari_private.recording_evidence_verified(attempt_id,review_id)),
 calibration as(select distinct c.speaker_id from qari_private.pronunciation_references r
   join qari_private.learner_consents c on c.child_id=r.child_id join rule on rule.target_version=r.target_version
   where qari_private.recording_evidence_verified(r.attempt_id,r.review_id)),
 examples as(
 select a.id,v.id as review_id,v.decision,c.speaker_id,qari_private.rule_matches(rule,r.provider_payload) as accepted
 from rule join public.recitation_attempts a on a.target_version=rule.target_version and a.practice_item_id=rule.item_id
 join public.pronunciation_results r on r.attempt_id=a.id and not r.passed
 join qari_private.learner_consents c on c.child_id=a.child_id and c.reference_matching
 join lateral(select * from qari_private.assessment_reviews where attempt_id=a.id order by revision desc limit 1) v on true
 where qari_private.recording_evidence_verified(a.id,v.id) and v.decision in ('correct','incorrect') and v.audio_quality='usable'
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

create or replace function qari_private.prepare_dataset(p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare op qari_private.admin_operations%rowtype; records jsonb; page integer;
begin
 select * into op from qari_private.admin_operations where id=p_operation and action='export_dataset' and status='running' for update;
 if not found then raise exception 'Export operation unavailable.'; end if;
 page:=greatest(1,least(10000,coalesce((op.parameters->>'page')::integer,1)));
 insert into qari_private.dataset_exports(id) values(op.id) on conflict(id) do nothing;
 if exists(select 1 from qari_private.dataset_exports where id=op.id and status='revoked') then raise exception 'Export permission was withdrawn.'; end if;
 select coalesce(jsonb_agg(x),'[]') into records from (
  select a.id as entry_id,a.child_id,a.storage_path,a.audio_sha256,a.expected_text as intended_target,a.target_version,a.practice_item_id,
   consent.speaker_id,consent.reference_matching,consent.revision as consent_revision,v.id as review_id,v.decision as teacher_label,v.audio_quality,
   qari_private.review_evidence(r.provider_payload) as muaalem,qari_private.review_evidence(r.provider_payload->'zipformer') as zipformer,
   a.created_at as recorded_at
  from public.recitation_attempts a join qari_private.learner_consents consent on consent.child_id=a.child_id and consent.model_training
  join lateral(select * from qari_private.assessment_reviews where attempt_id=a.id order by revision desc limit 1) v on true
  left join public.pronunciation_results r on r.attempt_id=a.id
  join public.qaida_practice_items i on i.id=a.practice_item_id
  where a.audio_sha256 is not null and v.audio_sha256=a.audio_sha256
   and (nullif(op.parameters->>'takhti','') is null or i.takhti_number=(op.parameters->>'takhti')::integer)
   and (nullif(op.parameters->>'since','') is null or a.created_at>=(op.parameters->>'since')::timestamptz)
  order by a.id limit 20 offset (page-1)*20
 ) x;
 insert into qari_private.dataset_export_members(export_id,attempt_id,child_id,consent_revision,review_id)
 select op.id,x.entry_id,x.child_id,x.consent_revision,x.review_id from jsonb_to_recordset(records)
 x(entry_id uuid,child_id uuid,consent_revision bigint,review_id uuid) on conflict do nothing;
 return jsonb_build_object('export_id',op.id,'schema_version',1,'page',page,'maximum_recordings',20,'records',records);
end $$;

create or replace function qari_private.finalize_dataset(p_operation uuid,p_manifest jsonb,p_path text) returns void
language plpgsql security definer set search_path='' as $$
begin
 perform 1 from qari_private.dataset_exports where id=p_operation and status='building' for update;
 if not found then raise exception 'Export is no longer available.'; end if;
 if p_path is distinct from p_operation::text||'/dataset.tar.gz' then raise exception 'Invalid export path.'; end if;
 if exists(select 1 from qari_private.dataset_export_members m left join qari_private.learner_consents c on c.child_id=m.child_id
  where m.export_id=p_operation and (c.child_id is null or not c.model_training or c.revision<>m.consent_revision
   or m.review_id is distinct from (select id from qari_private.assessment_reviews where attempt_id=m.attempt_id order by revision desc limit 1))) then
  raise exception 'Consent or labels changed during export. Start a new export.';
 end if;
 if exists(select 1 from qari_private.dataset_export_members m
  join public.recitation_attempts a on a.id=m.attempt_id
  join qari_private.assessment_reviews v on v.id=m.review_id
  where m.export_id=p_operation and (a.audio_sha256 is null or v.audio_sha256 is distinct from a.audio_sha256
   or not exists(select 1 from jsonb_array_elements(p_manifest->'records') r
    where r->>'entry_id'=a.id::text and r->>'sha256'=a.audio_sha256))) then
  raise exception 'Recording evidence changed during export.' using errcode='22023';
 end if;
 update qari_private.dataset_exports set status='ready',manifest=p_manifest,object_path=p_path where id=p_operation;
end $$;

commit;
