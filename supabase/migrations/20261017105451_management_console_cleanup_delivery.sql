begin;
-- Keep artifact locations after learner deletion so a partial cleanup can resume.
alter table qari_private.audio_cleanup_jobs alter column child_id drop not null,
 add column export_paths jsonb not null default '[]',
 add column export_id uuid unique references qari_private.dataset_exports(id);
update qari_private.audio_cleanup_jobs set export_paths=qari_private.cleanup_manifest(child_id)->'export_paths';
create function qari_private.snapshot_cleanup_paths() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.child_id is not null then new.export_paths:=qari_private.cleanup_manifest(new.child_id)->'export_paths'; end if;
 return new;
end $$;
create trigger snapshot_audio_cleanup before insert on qari_private.audio_cleanup_jobs
 for each row execute function qari_private.snapshot_cleanup_paths();
create or replace function qari_private.claim_cleanup(p_token uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare job qari_private.audio_cleanup_jobs%rowtype;
begin
 insert into qari_private.audio_cleanup_jobs(export_id,reason,export_paths)
 select id,'export_expired',jsonb_build_array(object_path) from qari_private.dataset_exports
 where expires_at<=now() and object_path is not null on conflict(export_id) do nothing;
 select * into job from qari_private.audio_cleanup_jobs
 where status in ('pending','failed') or (status='running' and lease_until<now())
 order by updated_at for update skip locked limit 1;
 if not found then return null; end if;
 update qari_private.audio_cleanup_jobs set status='running',lease_token=p_token,lease_until=now()+interval '2 minutes',updated_at=now() where id=job.id;
 return jsonb_build_object('id',job.id,'child_id',job.child_id,'reason',job.reason,'export_paths',job.export_paths);
end $$;
create function qari_private.cleanup_status() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform qari_private.require_console('{}',false);
 return coalesce((select jsonb_agg(x) from (select id,reason,status,created_at,updated_at from qari_private.audio_cleanup_jobs order by created_at desc limit 50) x),'[]');
end $$;
create function public.admin_cleanup_status() returns jsonb language sql security invoker set search_path='' as $$ select qari_private.cleanup_status() $$;
revoke all on function qari_private.snapshot_cleanup_paths(),qari_private.cleanup_status(),public.admin_cleanup_status() from public,anon,authenticated;
grant execute on function qari_private.cleanup_status(),public.admin_cleanup_status() to authenticated;

-- Vault credentials are configured per environment, never committed or sent to clients.
create function qari_private.dispatch_audio_cleanup() returns bigint language plpgsql security definer set search_path='' as $$
declare endpoint text; credential text; request_id bigint;
begin
 select decrypted_secret into endpoint from vault.decrypted_secrets where name='console_supabase_url';
 select decrypted_secret into credential from vault.decrypted_secrets where name='console_service_role_key';
 if endpoint is null or credential is null then return null; end if;
 if endpoint !~ '^https://[a-z0-9]+[.]supabase[.]co$' then raise exception 'Invalid cleanup destination.'; end if;
 select net.http_post(url:=endpoint||'/functions/v1/audio-cleanup',
  headers:=jsonb_build_object('Authorization','Bearer '||credential,'Content-Type','application/json'),body:='{}'::jsonb,timeout_milliseconds:=30000) into request_id;
 return request_id;
end $$;
revoke all on function qari_private.dispatch_audio_cleanup() from public,anon,authenticated,service_role;
-- Re-earning corrected mastery restores only the previously compensated mastery stars.
create function qari_private.restore_reearned_mastery(p_child uuid,p_takhti integer,p_attempt uuid) returns void
language plpgsql security definer set search_path='' as $$
declare reward public.learner_reward_events%rowtype; adjustment integer; correction uuid;
begin
 if not exists(select 1 from public.takhti_completions where child_id=p_child and takhti_number=p_takhti and takhti_completed and evidence_source='assessment') then return; end if;
 select * into reward from public.learner_reward_events where child_id=p_child and takhti_number=p_takhti and kind='takhti_mastery';
 if reward.id is null then return; end if;
 select -coalesce(sum(stars),0) into adjustment from public.learner_reward_adjustments where reward_id=reward.id;
 if adjustment<=0 then return; end if;
 insert into qari_private.progress_corrections(child_id,action,reason,impact)
 values(p_child,'reearned_mastery','Accepted new evidence restored corrected mastery',jsonb_build_object('attempt_id',p_attempt,'takhti_number',p_takhti,'stars',adjustment)) returning id into correction;
 insert into public.learner_reward_adjustments(parent_id,child_id,reward_id,correction_id,stars)
 values(reward.parent_id,p_child,reward.id,correction,adjustment);
end $$;
revoke all on function qari_private.restore_reearned_mastery(uuid,integer,uuid) from public,anon,authenticated;
do $$ declare definition text;
begin
 select pg_get_functiondef('qari_private.apply_learning_credit(uuid)'::regprocedure) into definition;
 definition:=replace(definition,'return jsonb_build_object(''status'',''credited'',''credit_id'',v_credit);',
  'perform qari_private.restore_reearned_mastery(a.child_id,s.takhti_number,a.id); return jsonb_build_object(''status'',''credited'',''credit_id'',v_credit);');
 execute definition;
end $$;
create function qari_private.export_withdrawals(p_request uuid,p_reason text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_reason); prior jsonb; manifest jsonb;
begin
 prior:=qari_private.begin_admin_request(p_request,'export_withdrawals',payload,'{}');
 if prior is not null then return prior; end if;
 manifest:=qari_private.withdrawal_manifest();
 return qari_private.finish_admin_request(p_request,'export_withdrawals',payload,'dataset',p_reason,
  jsonb_build_object('generated_at',now()),manifest);
end $$;
create function public.admin_export_withdrawals(p_request_id uuid,p_reason text) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.export_withdrawals(p_request_id,p_reason) $$;
revoke all on function qari_private.withdrawal_manifest(),public.admin_withdrawal_manifest(),qari_private.export_withdrawals(uuid,text),public.admin_export_withdrawals(uuid,text) from public,anon,authenticated;
grant execute on function qari_private.export_withdrawals(uuid,text),public.admin_export_withdrawals(uuid,text) to authenticated;
commit;
