begin;

create table qari_private.progress_corrections (
 id uuid primary key default gen_random_uuid(),child_id uuid references public.children(id) on delete cascade,
 credit_id uuid references qari_private.learning_credits(id) on delete cascade,
 actor_id uuid,action text not null,reason text not null,impact jsonb not null,created_at timestamptz not null default now()
);
create table public.learner_reward_adjustments (
 id uuid primary key default gen_random_uuid(),parent_id uuid not null references public.profiles(id) on delete cascade,
 child_id uuid not null references public.children(id) on delete cascade,
 reward_id uuid references public.learner_reward_events(id) on delete cascade,
 correction_id uuid not null references qari_private.progress_corrections(id) on delete cascade,
 stars integer not null check(stars between -100 and 100 and stars<>0),created_at timestamptz not null default now()
);
alter table public.learner_reward_adjustments enable row level security;
create policy parent_reward_adjustments on public.learner_reward_adjustments for select to authenticated
 using(parent_id=auth.uid() and qari_private.current_session_active());
revoke all on public.learner_reward_adjustments from public,anon,authenticated;
grant select on public.learner_reward_adjustments to authenticated;

-- A reward earned on another device also invalidates a correction preview.
do $$ declare definition text;
begin
 select pg_get_functiondef('qari_private.learning_revision(uuid)'::regprocedure) into definition;
 definition:=replace(definition,')::text)',', (select jsonb_agg(to_jsonb(e) order by id) from public.learner_reward_events e where child_id=p_child), (select jsonb_agg(to_jsonb(a) order by id) from public.learner_reward_adjustments a where child_id=p_child) )::text)');
 execute definition;
end $$;

create function qari_private.correction_preview(p_child uuid,p_credit uuid,p_action text,p_stars integer) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare c qari_private.learning_credits%rowtype; takhti integer; count_items integer; mastered boolean; balance integer;
begin
 perform qari_private.require_console('{}',false);
 if p_action not in ('revoke_credit','restore_credit','reward_adjustment') then raise exception 'Unknown correction.'; end if;
 if p_action<>'reward_adjustment' then
  select * into c from qari_private.learning_credits where id=p_credit and child_id=p_child;
  if not found then raise exception 'Credit unavailable.'; end if;
  if (p_action='revoke_credit' and c.revoked) or (p_action='restore_credit' and not c.revoked) then raise exception 'This credit already has the requested state.'; end if;
  select takhti_number into takhti from public.qaida_practice_items where id=c.item_id;
  select count(*) into count_items from public.qaida_practice_items where takhti_number=takhti;
  mastered:=cardinality(qari_private.credited_items(p_child,takhti)) + case when p_action='restore_credit' then 1 else -1 end=count_items;
 else
  if p_stars is null or p_stars=0 or p_stars not between -100 and 100 then raise exception 'Choose a correction between -100 and 100 stars.'; end if;
 end if;
 select coalesce((select sum(stars) from public.learner_reward_events where child_id=p_child),0)
  +coalesce((select sum(stars) from public.learner_reward_adjustments where child_id=p_child),0) into balance;
 if p_action='reward_adjustment' and balance+p_stars<0 then raise exception 'A correction cannot make the star balance negative.'; end if;
 return jsonb_build_object('revision',qari_private.learning_revision(p_child),'credit_id',p_credit,'action',p_action,
  'item_id',c.item_id,'takhti_number',takhti,'takhti_mastered_after',mastered,'stars_before',balance,
  'star_adjustment',case when p_action='reward_adjustment' then p_stars else
    coalesce((select (case when mastered then e.stars else 0 end)-e.stars-
      coalesce((select sum(a.stars) from public.learner_reward_adjustments a where a.reward_id=e.id),0)
      from public.learner_reward_events e where e.child_id=p_child and e.kind='takhti_mastery' and e.takhti_number=takhti),0) end,
  'active_sessions',(select count(*) from public.lesson_sessions where child_id=p_child and status='in_progress'),
  'upcoming_plans',(select count(*) from public.study_plan_items where child_id=p_child and status in ('scheduled','rescheduled')),
  'current_takhti_before',(select current_takhti from public.children where id=p_child),
  'current_takhti_after',(select case when p_action='revoke_credit' then least(current_takhti,takhti) when p_action='restore_credit' and mastered and current_takhti=takhti then least(10,current_takhti+1) else current_takhti end from public.children where id=p_child),
  'unresolved_skips_before',(select count(*) from public.qaida_item_progress p where p.child_id=p_child and p.status='skipped' and not exists(select 1 from qari_private.learning_credits earned where earned.child_id=p.child_id and earned.item_id=p.item_id and not earned.revoked)),
  'forecast_will_refresh',p_action<>'reward_adjustment');
end $$;
create function public.admin_preview_correction(p_child_id uuid,p_credit_id uuid,p_action text,p_stars integer default 0) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.correction_preview(p_child_id,p_credit_id,p_action,p_stars) $$;
create function qari_private.commit_correction(p_request uuid,p_child uuid,p_credit uuid,p_action text,p_stars integer,p_revision text,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_child,p_credit,p_action,p_stars,p_revision,p_reason); prior jsonb;
 impact jsonb; correction uuid; parent uuid; takhti integer; credit qari_private.learning_credits%rowtype;
begin
 prior:=qari_private.begin_admin_request(p_request,'owner_correction',payload,'{}');
 if prior is not null then return prior; end if;
 select parent_id into parent from public.children where id=p_child for update;
 if not found then raise exception 'Learner unavailable.'; end if;
 impact:=qari_private.correction_preview(p_child,p_credit,p_action,p_stars);
 if impact->>'revision' is distinct from p_revision then raise exception 'Learning state changed. Preview again.' using errcode='40001'; end if;
 if p_action<>'reward_adjustment' and (impact->>'active_sessions')::integer>0 then
   raise exception 'Finish the active lesson before changing earned progress.';
 end if;
 insert into qari_private.progress_corrections(child_id,credit_id,actor_id,action,reason,impact)
 values(p_child,p_credit,auth.uid(),p_action,p_reason,impact) returning id into correction;
 if p_action<>'reward_adjustment' then
  select * into credit from qari_private.learning_credits where id=p_credit;
  takhti:=(impact->>'takhti_number')::integer;
  update qari_private.learning_credits set revoked=p_action='revoke_credit',
   revoked_at=case when p_action='revoke_credit' then now() else null end where id=p_credit;
  update public.qaida_item_progress set status=case when p_action='revoke_credit' then 'scheduledNext' else 'completed' end
   where child_id=p_child and item_id=credit.item_id;
  update public.takhti_completions set takhti_completed=(impact->>'takhti_mastered_after')::boolean,
   completed_items=cardinality(qari_private.credited_items(p_child,takhti)) where child_id=p_child and takhti_number=takhti and evidence_source='assessment';
  if p_action='revoke_credit' then update public.children set current_takhti=least(current_takhti,takhti) where id=p_child;
  elsif (impact->>'takhti_mastered_after')::boolean then
   update public.children set current_takhti=least(10,current_takhti+1) where id=p_child and current_takhti=takhti;
  end if;
  perform qari_private.refresh_learner_forecast(p_child,(now() at time zone 'Asia/Karachi')::date);
 end if;
 if (impact->>'star_adjustment')::integer<>0 then
  insert into public.learner_reward_adjustments(parent_id,child_id,reward_id,correction_id,stars)
  values(parent,p_child,case when p_action='reward_adjustment' then null else
   (select id from public.learner_reward_events where child_id=p_child and kind='takhti_mastery' and takhti_number=takhti) end,
   correction,(impact->>'star_adjustment')::integer);
 end if;
 return qari_private.finish_admin_request(p_request,'owner_correction',payload,p_child::text,p_reason,impact,jsonb_build_object('saved',true,'correction_id',correction));
end $$;
create function public.admin_commit_correction(p_request_id uuid,p_child_id uuid,p_credit_id uuid,p_action text,p_stars integer,p_revision text,p_reason text)
returns jsonb language sql security invoker set search_path='' as $$ select qari_private.commit_correction(p_request_id,p_child_id,p_credit_id,p_action,p_stars,p_revision,p_reason) $$;

create table qari_private.dataset_exports (
 id uuid primary key references qari_private.admin_operations(id),
 status text not null default 'building' check(status in ('building','ready','revoked','failed')),
 manifest jsonb,object_path text,created_at timestamptz not null default now(),expires_at timestamptz not null default now()+interval '24 hours'
);
create table qari_private.dataset_export_members (
 export_id uuid references qari_private.dataset_exports(id) on delete cascade,
 attempt_id uuid references public.recitation_attempts(id) on delete set null,
 child_id uuid references public.children(id) on delete set null,
 consent_revision bigint not null,review_id uuid,primary key(export_id,review_id)
);
create table qari_private.audio_cleanup_jobs (
 id uuid primary key default gen_random_uuid(),child_id uuid not null,reason text not null,
 status text not null default 'pending' check(status in ('pending','running','done','failed')),
 lease_token uuid,lease_until timestamptz,created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
 values('console-exports','console-exports',false,20000000,array['application/gzip','application/json','text/csv']) on conflict(id) do nothing;

create function qari_private.prepare_dataset(p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare op qari_private.admin_operations%rowtype; records jsonb; page integer;
begin
 select * into op from qari_private.admin_operations where id=p_operation and action='export_dataset' and status='running' for update;
 if not found then raise exception 'Export operation unavailable.'; end if;
 page:=greatest(1,least(10000,coalesce((op.parameters->>'page')::integer,1)));
 insert into qari_private.dataset_exports(id) values(op.id) on conflict(id) do nothing;
 if exists(select 1 from qari_private.dataset_exports where id=op.id and status='revoked') then raise exception 'Export permission was withdrawn.'; end if;
 select coalesce(jsonb_agg(x),'[]') into records from (
  select a.id as entry_id,a.child_id,a.storage_path,a.expected_text as intended_target,a.target_version,a.practice_item_id,
   consent.speaker_id,consent.reference_matching,consent.revision as consent_revision,v.id as review_id,v.decision as teacher_label,v.audio_quality,
   qari_private.review_evidence(r.provider_payload) as muaalem,qari_private.review_evidence(r.provider_payload->'zipformer') as zipformer,
   a.created_at as recorded_at
  from public.recitation_attempts a join qari_private.learner_consents consent on consent.child_id=a.child_id and consent.model_training
  join lateral(select * from qari_private.assessment_reviews where attempt_id=a.id order by revision desc limit 1) v on true
  left join public.pronunciation_results r on r.attempt_id=a.id
  join public.qaida_practice_items i on i.id=a.practice_item_id
  where (nullif(op.parameters->>'takhti','') is null or i.takhti_number=(op.parameters->>'takhti')::integer)
   and (nullif(op.parameters->>'since','') is null or a.created_at>=(op.parameters->>'since')::timestamptz)
  order by a.id limit 20 offset (page-1)*20
 ) x;
 insert into qari_private.dataset_export_members(export_id,attempt_id,child_id,consent_revision,review_id)
 select op.id,x.entry_id,x.child_id,x.consent_revision,x.review_id from jsonb_to_recordset(records)
 x(entry_id uuid,child_id uuid,consent_revision bigint,review_id uuid) on conflict do nothing;
 return jsonb_build_object('export_id',op.id,'schema_version',1,'page',page,'maximum_recordings',20,'records',records);
end $$;
create function public.admin_prepare_dataset(p_operation_id uuid) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.prepare_dataset(p_operation_id) $$;
create function qari_private.finalize_dataset(p_operation uuid,p_manifest jsonb,p_path text) returns void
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
 update qari_private.dataset_exports set status='ready',manifest=p_manifest,object_path=p_path where id=p_operation;
end $$;
create function public.admin_finalize_dataset(p_operation_id uuid,p_manifest jsonb,p_object_path text) returns void
language sql security invoker set search_path='' as $$ select qari_private.finalize_dataset(p_operation_id,p_manifest,p_object_path) $$;

create or replace function qari_private.consent_withdrawal() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if not new.reference_matching then update qari_private.pronunciation_references set status='disabled',revision=revision+1 where child_id=new.child_id and status<>'disabled'; end if;
 if not new.model_training then
   update qari_private.dataset_exports set status='revoked' where id in(select export_id from qari_private.dataset_export_members where child_id=new.child_id);
   insert into qari_private.audio_cleanup_jobs(child_id,reason) values(new.child_id,'training_permission_withdrawn');
 end if;
 return new;
end $$;
create function qari_private.cleanup_manifest(p_child uuid) returns jsonb
language sql security definer set search_path='' as $$
 select jsonb_build_object('export_paths',coalesce((select jsonb_agg(distinct e.object_path) from qari_private.dataset_exports e
  join qari_private.dataset_export_members m on m.export_id=e.id where m.child_id=p_child and e.object_path is not null),'[]'),
 'attempts',coalesce((select jsonb_agg(jsonb_build_object('id',id,'parent_id',parent_id)) from public.recitation_attempts where child_id=p_child),'[]'))
$$;
create function qari_private.cleanup_learner(p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare child uuid;
begin
 select subject_id into child from qari_private.admin_operations where id=p_operation and action='delete_learner' and status='running';
 if child is null then raise exception 'Deletion operation unavailable.'; end if;
 update qari_private.dataset_exports set status='revoked' where id in(select export_id from qari_private.dataset_export_members where child_id=child);
 return qari_private.cleanup_manifest(child);
end $$;
create function public.admin_cleanup_learner_artifacts(p_operation_id uuid) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.cleanup_learner(p_operation_id) $$;
create function qari_private.claim_cleanup(p_token uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare job qari_private.audio_cleanup_jobs%rowtype;
begin
 select * into job from qari_private.audio_cleanup_jobs where status in ('pending','failed') or (status='running' and lease_until<now())
 order by created_at for update skip locked limit 1;
 if not found then return null; end if;
 update qari_private.audio_cleanup_jobs set status='running',lease_token=p_token,lease_until=now()+interval '2 minutes',updated_at=now() where id=job.id;
 return jsonb_build_object('id',job.id,'child_id',job.child_id,'reason',job.reason)||qari_private.cleanup_manifest(job.child_id);
end $$;
create function public.claim_audio_cleanup(p_token uuid) returns jsonb language sql security invoker set search_path='' as $$ select qari_private.claim_cleanup(p_token) $$;
create function qari_private.finish_cleanup(p_job uuid,p_token uuid,p_success boolean) returns void
language sql security definer set search_path='' as $$
 update qari_private.audio_cleanup_jobs set status=case when p_success then 'done' else 'failed' end,
 lease_token=null,lease_until=null,updated_at=now() where id=p_job and lease_token=p_token
$$;
create function public.finish_audio_cleanup(p_job_id uuid,p_token uuid,p_success boolean) returns void
language sql security invoker set search_path='' as $$ select qari_private.finish_cleanup(p_job_id,p_token,p_success) $$;

do $$ declare definition text;
begin
 select pg_get_functiondef('public.learner_rewards_summary(uuid)'::regprocedure) into definition;
 definition:=replace(definition,'COALESCE(sum(stars), (0)::bigint)',
  'COALESCE(sum(stars), (0)::bigint) + coalesce((select sum(a.stars) from public.learner_reward_adjustments a where a.child_id=p_child_id and a.parent_id=auth.uid()),0)');
 -- pg_get_functiondef preserves SQL source on this server; cover its authored spelling too.
 definition:=replace(definition,'coalesce(sum(stars),0)',
  'coalesce(sum(stars),0) + coalesce((select sum(a.stars) from public.learner_reward_adjustments a where a.child_id=p_child_id and a.parent_id=auth.uid()),0)');
 execute definition;
end $$;
do $$ declare t text;
begin
 foreach t in array array['progress_corrections','dataset_exports','dataset_export_members','audio_cleanup_jobs'] loop
 execute format('alter table qari_private.%I enable row level security',t);
 execute format('revoke all on qari_private.%I from public,anon,authenticated',t);
 end loop;
end $$;
revoke all on function qari_private.correction_preview(uuid,uuid,text,integer),qari_private.commit_correction(uuid,uuid,uuid,text,integer,text,text),
 qari_private.prepare_dataset(uuid),qari_private.finalize_dataset(uuid,jsonb,text),qari_private.cleanup_manifest(uuid),qari_private.cleanup_learner(uuid),
 qari_private.claim_cleanup(uuid),qari_private.finish_cleanup(uuid,uuid,boolean) from public,anon,authenticated;
grant execute on function qari_private.correction_preview(uuid,uuid,text,integer),qari_private.commit_correction(uuid,uuid,uuid,text,integer,text,text) to authenticated;
grant execute on function qari_private.prepare_dataset(uuid),qari_private.finalize_dataset(uuid,jsonb,text),qari_private.cleanup_learner(uuid),
 qari_private.claim_cleanup(uuid),qari_private.finish_cleanup(uuid,uuid,boolean) to service_role;
revoke all on function public.admin_preview_correction(uuid,uuid,text,integer),public.admin_commit_correction(uuid,uuid,uuid,text,integer,text,text) from public,anon;
grant execute on function public.admin_preview_correction(uuid,uuid,text,integer),public.admin_commit_correction(uuid,uuid,uuid,text,integer,text,text) to authenticated;
revoke all on function public.admin_prepare_dataset(uuid),public.admin_finalize_dataset(uuid,jsonb,text),public.admin_cleanup_learner_artifacts(uuid),
 public.claim_audio_cleanup(uuid),public.finish_audio_cleanup(uuid,uuid,boolean) from public,anon,authenticated;
grant execute on function public.admin_prepare_dataset(uuid),public.admin_finalize_dataset(uuid,jsonb,text),public.admin_cleanup_learner_artifacts(uuid),
 public.claim_audio_cleanup(uuid),public.finish_audio_cleanup(uuid,uuid,boolean) to service_role;
commit;
