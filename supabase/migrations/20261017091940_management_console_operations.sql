begin;
alter table qari_private.admin_operations add column session_id uuid not null,
 add column required_roles text[] not null;
create function qari_private.prepare_operation(p_request uuid,p_action text,p_subject uuid,p_values jsonb,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare roles text[]; actor uuid; operation uuid; parameters jsonb; payload jsonb:=jsonb_build_array(p_action,p_subject,p_values,p_reason);
 prior qari_private.admin_requests%rowtype; a public.recitation_attempts%rowtype; profile public.profiles%rowtype;
begin
 roles:=case when p_action in ('playback','teacher_playback','retry_assessment') then array['reviewer']
   when p_action in ('password_recovery','parent_name','verify_catalog','upload_teacher') then array['manager']
   when p_action in ('suspend_account','reactivate_account','delete_learner','export_report','export_dataset','download_export') then '{}'::text[]
   else null end;
 if roles is null then raise exception 'Unsupported operation.' using errcode='22023'; end if;
 actor:=qari_private.require_console(roles,p_action not in ('playback','teacher_playback'));
 if p_request is null then raise exception 'Request ID is required.'; end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text||p_request::text,0));
 select * into prior from qari_private.admin_requests where actor_id=actor and request_id=p_request;
 if found then
  if prior.action<>p_action or prior.fingerprint<>md5(payload::text) then raise exception 'Request ID already used.' using errcode='22023'; end if;
  return prior.response;
 end if;
 if p_action in ('playback','teacher_playback','retry_assessment') then
   select * into a from public.recitation_attempts where id=p_subject;
   if not found then raise exception 'Assessment unavailable.'; end if;
   if p_action='teacher_playback' then
     select snapshot->'teacher_audio'->>'path' into a.storage_path from qari_private.target_versions where id=a.target_version;
   end if;
   if not exists(select 1 from storage.objects where bucket_id=case when p_action='teacher_playback' then 'teacher-recordings' else 'recitation-recordings' end and name=a.storage_path) then
     raise exception 'Recording is unavailable.';
   end if;
   if p_action='retry_assessment' and (a.status not in ('uploaded','failed','submitted') or a.processing_until>now()
     or exists(select 1 from public.pronunciation_results where attempt_id=a.id)
     or exists(select 1 from qari_private.assessment_reviews where attempt_id=a.id)) then
     raise exception 'This recording cannot be retried.';
   end if;
   parameters:=jsonb_build_object('attempt_id',a.id,'parent_id',a.parent_id,'storage_path',a.storage_path);
 elsif p_action in ('password_recovery','parent_name','suspend_account','reactivate_account') then
   select * into profile from public.profiles where id=p_subject for update;
   if not found or exists(select 1 from public.admin_users where user_id=p_subject) then raise exception 'Family unavailable.'; end if;
   if p_values->>'updated_at' is distinct from to_jsonb(profile)->>'updated_at' then
     raise exception 'Family changed. Reload before saving.' using errcode='40001';
   end if;
   parameters:=jsonb_build_object('user_id',profile.id,'email',profile.email);
   if p_action='parent_name' then
     if length(btrim(coalesce(p_values->>'full_name',''))) not between 2 and 120 then raise exception 'Enter a name of 2–120 characters.'; end if;
     parameters:=parameters||jsonb_build_object('full_name',btrim(p_values->>'full_name'));
   elsif p_action in ('suspend_account','reactivate_account') then
     insert into qari_private.account_restrictions(user_id,suspended) values(profile.id,true)
       on conflict(user_id) do update set suspended=true,revision=qari_private.account_restrictions.revision+1;
     delete from auth.sessions where user_id=profile.id;
   end if;
 elsif p_action='verify_catalog' then
   if not exists(select 1 from qari_private.catalog_releases where id=p_subject) then raise exception 'Catalog unavailable.'; end if;
   parameters:=jsonb_build_object('release_id',p_subject);
 elsif p_action='upload_teacher' then
   if coalesce(p_values->>'sha256','')!~'^[0-9a-f]{64}$' or coalesce((p_values->>'size_bytes')::integer,0) not between 45 and 2000000 then raise exception 'Invalid teacher recording.'; end if;
   parameters:=jsonb_build_object('sha256',p_values->>'sha256','size_bytes',(p_values->>'size_bytes')::integer);
 elsif p_action='delete_learner' then
   select jsonb_build_object('child_id',id,'parent_id',parent_id) into parameters from public.children where id=p_subject for update;
   if parameters is null then raise exception 'Learner unavailable.'; end if;
   update public.children set is_active=false where id=p_subject;
 else
   parameters:=p_values;
 end if;
 insert into qari_private.admin_operations(actor_id,session_id,required_roles,action,subject_id,parameters)
 values(actor,(auth.jwt()->>'session_id')::uuid,roles,p_action,p_subject,parameters) returning id into operation;
 return qari_private.finish_admin_request(p_request,p_action,payload,p_subject::text,p_reason,
   jsonb_build_object('operation_id',operation,'status','pending'),jsonb_build_object('operation_id',operation));
end $$;
create function public.admin_prepare_operation(p_request_id uuid,p_action text,p_subject_id uuid,p_values jsonb,p_reason text)
returns jsonb language sql security invoker set search_path='' as $$
 select qari_private.prepare_operation(p_request_id,p_action,p_subject_id,p_values,p_reason)
$$;
create function qari_private.claim_operation(p_operation uuid,p_token uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare op qari_private.admin_operations%rowtype; role text;
begin
 select * into op from qari_private.admin_operations where id=p_operation for update;
 if not found then raise exception 'Operation unavailable.'; end if;
 select a.role into role from public.admin_users a where a.user_id=op.actor_id and a.is_active
   and qari_private.account_active(a.user_id) and exists(select 1 from auth.sessions where id=op.session_id and user_id=a.user_id);
 if role is null or not(role='owner' or role=any(op.required_roles)) then raise exception 'Authorization expired.' using errcode='42501'; end if;
 if op.status='succeeded' and op.action not in ('playback','teacher_playback','download_export','export_report') then return jsonb_build_object('already_completed',true,'result',op.result); end if;
 if op.lease_until>now() and op.status='running' then raise exception 'Operation is already running.' using errcode='55000'; end if;
 update qari_private.admin_operations set status='running',lease_token=p_token,lease_until=now()+interval '2 minutes',
   revision=revision+1,updated_at=now() where id=op.id returning * into op;
 return to_jsonb(op);
end $$;
create function public.admin_claim_operation(p_operation_id uuid,p_token uuid) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.claim_operation(p_operation_id,p_token) $$;
create function qari_private.finish_operation(p_operation uuid,p_token uuid,p_success boolean,p_result jsonb) returns void
language plpgsql security definer set search_path='' as $$
declare op qari_private.admin_operations%rowtype;
begin
 select * into op from qari_private.admin_operations where id=p_operation and lease_token=p_token and status='running' for update;
 if not found then raise exception 'Operation lease expired.'; end if;
 if p_success and op.action='reactivate_account' then update qari_private.account_restrictions set suspended=false,revision=revision+1 where user_id=op.subject_id; end if;
 update qari_private.admin_operations set status=case when p_success then 'succeeded' else 'failed' end,
   result=case when p_success then p_result else null end,failure_code=case when p_success then null else 'operation_failed' end,
   lease_token=null,lease_until=null,revision=revision+1,updated_at=now() where id=op.id;
 insert into qari_private.admin_audit(actor_id,action,subject_id,request_id,reason,changes)
 values(op.actor_id,op.action||'_finished',op.subject_id::text,op.id,'External operation completed',
   jsonb_build_object('status',case when p_success then 'succeeded' else 'failed' end));
end $$;
create function public.admin_finish_operation(p_operation_id uuid,p_token uuid,p_success boolean,p_result jsonb) returns void
language sql security invoker set search_path='' as $$ select qari_private.finish_operation(p_operation_id,p_token,p_success,p_result) $$;

create function qari_private.sync_profile_name() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.raw_user_meta_data->>'full_name' is distinct from old.raw_user_meta_data->>'full_name' then
  update public.profiles set full_name=coalesce(nullif(btrim(new.raw_user_meta_data->>'full_name'),''),full_name) where id=new.id;
 end if;
 return new;
end $$;
create trigger console_sync_profile_name after update of raw_user_meta_data on auth.users
for each row execute function qari_private.sync_profile_name();

revoke all on function qari_private.prepare_operation(uuid,text,uuid,jsonb,text),qari_private.claim_operation(uuid,uuid),
 qari_private.finish_operation(uuid,uuid,boolean,jsonb),qari_private.sync_profile_name() from public,anon,authenticated;
grant execute on function qari_private.prepare_operation(uuid,text,uuid,jsonb,text) to authenticated;
grant execute on function qari_private.claim_operation(uuid,uuid),qari_private.finish_operation(uuid,uuid,boolean,jsonb) to service_role;
revoke all on function public.admin_prepare_operation(uuid,text,uuid,jsonb,text) from public,anon;
grant execute on function public.admin_prepare_operation(uuid,text,uuid,jsonb,text) to authenticated;
revoke all on function public.admin_claim_operation(uuid,uuid),public.admin_finish_operation(uuid,uuid,boolean,jsonb) from public,anon,authenticated;
grant execute on function public.admin_claim_operation(uuid,uuid),public.admin_finish_operation(uuid,uuid,boolean,jsonb) to service_role;
commit;
