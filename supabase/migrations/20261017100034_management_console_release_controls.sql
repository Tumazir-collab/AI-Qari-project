begin;
-- New clients identify the exact pinned catalog; older clients may use only the baseline.
drop function public.prepare_recitation(uuid,uuid,text,text);
create function qari_private.prepare_versioned_recitation(p_attempt uuid,p_plan uuid,p_item text,p_purpose text,p_catalog uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare release uuid;
begin
 perform qari_private.assert_parent_session();
 select catalog_release_id into release from public.lesson_sessions where study_plan_item_id=p_plan and parent_id=auth.uid();
 if release is null or (p_catalog is not null and release<>p_catalog) or (p_catalog is null and
   release<>(select id from qari_private.catalog_releases order by created_at,id limit 1)) then
   raise exception 'Update the app and reopen this lesson to use its curriculum version.' using errcode='22023';
 end if;
 return qari_private.prepare_recitation(p_attempt,p_plan,p_item,p_purpose);
end $$;
create function public.prepare_recitation(p_attempt_id uuid,p_plan_id uuid,p_item_id text,p_purpose text default 'lesson',p_catalog_release_id uuid default null)
returns jsonb language sql security invoker set search_path='' as $$ select qari_private.prepare_versioned_recitation(p_attempt_id,p_plan_id,p_item_id,p_purpose,p_catalog_release_id) $$;

-- Keep reliable historical targets reviewable, but never invent recognizer versions.
insert into qari_private.target_versions(id,item_id,snapshot)
select distinct encode(sha256(convert_to(to_jsonb(i)::text,'UTF8')),'hex'),i.id,to_jsonb(i)
from public.recitation_attempts a join public.qaida_practice_items i on i.id=a.practice_item_id and i.reference_text=a.expected_text
where a.target_version is null on conflict do nothing;
update public.recitation_attempts a set target_version=t.id from qari_private.target_versions t
where a.target_version is null and a.practice_item_id=t.item_id and a.expected_text=t.snapshot->>'reference_text';

create function qari_private.teacher_asset_allowed(p_path text) returns boolean language sql stable security definer set search_path='' as $$
 select qari_private.current_session_active() and exists(select 1 from qari_private.catalog_releases r,
 lateral jsonb_array_elements(r.manifest->'items') i where i->'teacher_audio'->>'path'=p_path
 and (r.status in ('published','retired') or qari_private.console_role() in ('owner','manager')))
$$;
create policy published_teacher_audio on storage.objects for select to authenticated
 using(bucket_id='teacher-recordings' and qari_private.teacher_asset_allowed(name));

create function qari_private.save_policy(p_request uuid,p_id uuid,p_revision bigint,p_title text,p_values jsonb,p_publish boolean,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_id,p_revision,p_title,p_values,p_publish,p_reason); prior jsonb; policy qari_private.assessment_policies%rowtype;
begin
 prior:=qari_private.begin_admin_request(p_request,'policy',payload,'{}'); if prior is not null then return prior; end if;
 perform 1 from qari_private.published_configuration for update;
 if p_id is not null then
  select * into policy from qari_private.assessment_policies where id=p_id for update;
  if not found or policy.status<>'draft' then raise exception 'Only policy drafts can change.'; end if;
  if policy.revision is distinct from p_revision then raise exception 'Policy changed. Reload.' using errcode='40001'; end if;
 else policy.id:=gen_random_uuid(); policy.revision:=0; end if;
 if length(btrim(p_title)) not between 3 and 120 or p_values is null
  or not(p_values ?& array['repetitions_per_letter','session_minutes','study_days_per_week','reference_matching'])
  or jsonb_typeof(p_values->'repetitions_per_letter')<>'number' or jsonb_typeof(p_values->'session_minutes')<>'number' or jsonb_typeof(p_values->'study_days_per_week')<>'number'
  or (p_values->>'repetitions_per_letter')::integer not between 3 and 10
  or (p_values->>'session_minutes')::integer not between 15 and 60
  or (p_values->>'study_days_per_week')::integer not between 4 and 6
  or jsonb_typeof(p_values->'reference_matching')<>'boolean' then raise exception 'Invalid supported defaults.'; end if;
 if p_publish and (p_values->>'reference_matching')::boolean and not exists(
  select 1 from qari_private.pronunciation_references r join qari_private.learner_consents c on c.child_id=r.child_id and c.reference_matching
  where r.status='active') then raise exception 'Activate an evaluated reference before enabling matching.'; end if;
 -- Acceptance thresholds are fixed to the established policy in this release.
 p_values:=jsonb_build_object('policy','either-model-or-scored-match-v2','passing_score',70,
  'reference_matching',(p_values->>'reference_matching')::boolean,'repetitions_per_letter',(p_values->>'repetitions_per_letter')::integer,
  'session_minutes',(p_values->>'session_minutes')::integer,'study_days_per_week',(p_values->>'study_days_per_week')::integer);
 insert into qari_private.assessment_policies(id,title,status,revision,settings,published_at)
 values(policy.id,p_title,case when p_publish then 'published' else 'draft' end,policy.revision+1,p_values,case when p_publish then now() end)
 on conflict(id) do update set title=excluded.title,status=excluded.status,revision=excluded.revision,settings=excluded.settings,published_at=excluded.published_at;
 if p_publish then
  update qari_private.assessment_policies set status='retired' where status='published' and id<>policy.id;
  update qari_private.published_configuration set policy_id=policy.id;
 end if;
 return qari_private.finish_admin_request(p_request,'policy',payload,policy.id::text,p_reason,p_values,jsonb_build_object('id',policy.id,'published',p_publish));
end $$;
create function public.admin_save_policy(p_request_id uuid,p_policy_id uuid,p_revision bigint,p_title text,p_values jsonb,p_publish boolean,p_reason text)
returns jsonb language sql security invoker set search_path='' as $$ select qari_private.save_policy(p_request_id,p_policy_id,p_revision,p_title,p_values,p_publish,p_reason) $$;
create function qari_private.app_defaults() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform qari_private.assert_parent_session();
 return (select settings-'policy'-'passing_score'-'reference_matching' from qari_private.assessment_policies where id=(select policy_id from qari_private.published_configuration));
end $$;
create function public.app_defaults() returns jsonb language sql security invoker set search_path='' as $$ select qari_private.app_defaults() $$;

-- Finalization and reference decisions share the database transaction.
do $$ declare definition text;
begin
 select pg_get_functiondef('public.finalize_recitation(uuid,uuid,jsonb,jsonb)'::regprocedure) into definition;
 definition:=replace(definition,'-- Exact sound matches',
 $guard$if v_attempt.target_version is not null and (v_raw->>'target_version' is distinct from v_attempt.target_version
   or v_raw->>'assessment_policy_id' is distinct from v_attempt.assessment_policy_id::text) then
   raise exception 'Model target version mismatch.' using errcode='22023';
 end if;
 -- Exact sound matches$guard$);
 -- Fail loudly if the baseline finalizer changes instead of silently missing the hook.
 if strpos(definition,'return to_jsonb(v_result)')=0 then raise exception 'Finalizer contract changed.'; end if;
 definition:=replace(definition,'return to_jsonb(v_result)','perform qari_private.apply_reference_match(v_attempt.id);'||chr(10)||' return to_jsonb(v_result)');
 execute definition;
 select pg_get_functiondef('qari_private.apply_reference_match(uuid)'::regprocedure) into definition;
 definition:=replace(definition,'select * into result from public.pronunciation_results',
 $guard$if not coalesce((select (settings->>'reference_matching')::boolean from qari_private.assessment_policies where id=a.assessment_policy_id),false) then
   return jsonb_build_object('matched',false);
 end if;
 select * into result from public.pronunciation_results$guard$);
 execute definition;
end $$;

revoke all on function qari_private.prepare_versioned_recitation(uuid,uuid,text,text,uuid),qari_private.teacher_asset_allowed(text),
 qari_private.save_policy(uuid,uuid,bigint,text,jsonb,boolean,text),qari_private.app_defaults() from public,anon,authenticated;
grant execute on function qari_private.prepare_versioned_recitation(uuid,uuid,text,text,uuid),qari_private.teacher_asset_allowed(text),
 qari_private.save_policy(uuid,uuid,bigint,text,jsonb,boolean,text),qari_private.app_defaults() to authenticated;
revoke all on function public.prepare_recitation(uuid,uuid,text,text,uuid),public.admin_save_policy(uuid,uuid,bigint,text,jsonb,boolean,text),public.app_defaults() from public,anon;
grant execute on function public.prepare_recitation(uuid,uuid,text,text,uuid),public.admin_save_policy(uuid,uuid,bigint,text,jsonb,boolean,text),public.app_defaults() to authenticated;

create function qari_private.export_report(p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare op qari_private.admin_operations%rowtype; rows jsonb;
begin
 select * into op from qari_private.admin_operations where id=p_operation and action='export_report' and status='running';
 if not found then raise exception 'Export unavailable.'; end if;
 select coalesce(jsonb_agg(r),'[]') into rows from (select * from qari_private.report_rows(coalesce((nullif(op.parameters->>'since',''))::timestamptz,'-infinity')) r
 where to_jsonb(r)::text ilike '%'||coalesce(op.parameters->>'q','')||'%' and (nullif(op.parameters->>'takhti','') is null or r.takhti_number=(op.parameters->>'takhti')::integer) order by r.id limit 1000) r;
 return jsonb_build_object('schema_version',1,'rows',rows,'maximum_rows',1000);
end $$;
create function public.admin_export_report(p_operation_id uuid) returns jsonb language sql security invoker set search_path='' as $$ select qari_private.export_report(p_operation_id) $$;
create function qari_private.export_download(p_operation uuid) returns text language plpgsql security definer set search_path='' as $$
declare path text; subject uuid;
begin
 select subject_id into subject from qari_private.admin_operations where id=p_operation and action='download_export' and status='running';
 select object_path into path from qari_private.dataset_exports where id=subject and status='ready' and expires_at>now()
 and not exists(select 1 from qari_private.dataset_export_members m left join qari_private.learner_consents c on c.child_id=m.child_id
  where m.export_id=subject and (c.child_id is null or not c.model_training or c.revision<>m.consent_revision));
 if path is null then raise exception 'This export expired or permission was withdrawn.'; end if;
 return path;
end $$;
create function public.admin_download_export(p_operation_id uuid) returns text language sql security invoker set search_path='' as $$ select qari_private.export_download(p_operation_id) $$;
create function qari_private.register_teacher(p_operation uuid) returns text language plpgsql security definer set search_path='' as $$
declare op qari_private.admin_operations%rowtype; path text;
begin
 select * into op from qari_private.admin_operations where id=p_operation and action='upload_teacher' and status='running';
 if not found then raise exception 'Upload unavailable.'; end if;
 path:=op.id::text||'/teacher.wav';
 if not exists(select 1 from storage.objects where bucket_id='teacher-recordings' and name=path) then raise exception 'Recording upload did not finish.'; end if;
 insert into qari_private.teacher_assets(path,sha256,size_bytes,uploaded_by) values(path,op.parameters->>'sha256',(op.parameters->>'size_bytes')::integer,op.actor_id) on conflict do nothing;
 return path;
end $$;
create function public.admin_register_teacher(p_operation_id uuid) returns text language sql security invoker set search_path='' as $$ select qari_private.register_teacher(p_operation_id) $$;

-- Protect retries from reviews finalized after the administrator opened the page.
do $$ declare definition text;
begin
 select pg_get_functiondef('public.claim_recitation(uuid,uuid,uuid)'::regprocedure) into definition;
 definition:=replace(definition,'select to_jsonb(r) into v_result',
 $guard$if not qari_private.account_active(p_parent_id) or exists(select 1 from qari_private.assessment_reviews where attempt_id=p_attempt_id) then
   raise exception 'Recording cannot be retried.' using errcode='42501';
 end if;
 select to_jsonb(r) into v_result$guard$);
 execute definition;
end $$;

revoke all on function qari_private.export_report(uuid),qari_private.export_download(uuid),qari_private.register_teacher(uuid) from public,anon,authenticated;
grant execute on function qari_private.export_report(uuid),qari_private.export_download(uuid),qari_private.register_teacher(uuid) to service_role;
revoke all on function public.admin_export_report(uuid),public.admin_download_export(uuid),public.admin_register_teacher(uuid) from public,anon,authenticated;
grant execute on function public.admin_export_report(uuid),public.admin_download_export(uuid),public.admin_register_teacher(uuid) to service_role;

create function qari_private.parent_cleanup_manifest(p_parent uuid,p_child uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 if not qari_private.account_active(p_parent) or not exists(select 1 from public.children where id=p_child and parent_id=p_parent) then raise exception 'Learner unavailable.'; end if;
 update public.children set is_active=false where id=p_child;
 update qari_private.learner_consents set reference_matching=false,model_training=false,revision=revision+1 where child_id=p_child;
 return qari_private.cleanup_manifest(p_child);
end $$;
create function public.parent_cleanup_manifest(p_parent_id uuid,p_child_id uuid) returns jsonb language sql security invoker set search_path='' as $$ select qari_private.parent_cleanup_manifest(p_parent_id,p_child_id) $$;
revoke all on function qari_private.parent_cleanup_manifest(uuid,uuid),public.parent_cleanup_manifest(uuid,uuid) from public,anon,authenticated;
grant execute on function qari_private.parent_cleanup_manifest(uuid,uuid),public.parent_cleanup_manifest(uuid,uuid) to service_role;
commit;
