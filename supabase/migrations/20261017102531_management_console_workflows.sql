begin;
create function qari_private.add_admin(p_request uuid,p_email text,p_role text,p_reason text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(lower(btrim(p_email)),p_role,p_reason); prior jsonb; person public.profiles%rowtype;
begin
 prior:=qari_private.begin_admin_request(p_request,'add_admin',payload,'{}'); if prior is not null then return prior; end if;
 perform pg_advisory_xact_lock(hashtextextended('console_owner_membership',0));
 if p_role not in ('viewer','reviewer','manager','owner') then raise exception 'Invalid role.'; end if;
 select * into person from public.profiles where lower(email)=lower(btrim(p_email));
 if person.id is null then raise exception 'The account must sign up before administrator access is granted.'; end if;
 if exists(select 1 from public.admin_users where user_id=person.id) then raise exception 'This administrator already exists. Edit their current access.'; end if;
 insert into public.admin_users(user_id,display_name,role,is_active) values(person.id,person.full_name,p_role,true);
 return qari_private.finish_admin_request(p_request,'add_admin',payload,person.id::text,p_reason,jsonb_build_object('role',p_role),jsonb_build_object('saved',true));
end $$;
create function public.admin_add_access(p_request_id uuid,p_email text,p_role text,p_reason text) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.add_admin(p_request_id,p_email,p_role,p_reason) $$;

create function qari_private.reschedule_plan(p_request uuid,p_plan uuid,p_revision text,p_date date,p_time time,p_reason text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_plan,p_revision,p_date,p_time,p_reason); prior jsonb; plan public.study_plan_items%rowtype;
begin
 prior:=qari_private.begin_admin_request(p_request,'reschedule_plan',payload,array['manager']); if prior is not null then return prior; end if;
 select * into plan from public.study_plan_items where id=p_plan;
 if not found then raise exception 'Lesson unavailable.'; end if;
 perform 1 from public.children where id=plan.child_id for update;
 select * into plan from public.study_plan_items where id=p_plan for update;
 if qari_private.learning_revision(plan.child_id) is distinct from p_revision then raise exception 'Learning changed. Reload.' using errcode='40001'; end if;
 if qari_private.plan_is_protected(plan.id) then raise exception 'Started, completed or evidence-bearing lessons cannot move.'; end if;
 if p_date is null or p_time is null or p_date<(now() at time zone 'Asia/Karachi')::date or p_date>(now() at time zone 'Asia/Karachi')::date+89 then raise exception 'Choose a date within the next 90 days.'; end if;
 if exists(select 1 from public.study_plan_items where child_id=plan.child_id and lesson_date=p_date and session_time=p_time and id<>plan.id) then raise exception 'That time already has a lesson.'; end if;
 update public.study_plan_items set lesson_date=p_date,session_time=p_time,status='rescheduled' where id=plan.id;
 return qari_private.finish_admin_request(p_request,'reschedule_plan',payload,plan.id::text,p_reason,
 jsonb_build_object('previous_date',plan.lesson_date,'previous_time',plan.session_time,'date',p_date,'time',p_time,'reminder_minutes_before',plan.reminder_minutes_before),jsonb_build_object('saved',true));
end $$;
create function public.admin_reschedule_plan(p_request_id uuid,p_plan_id uuid,p_revision text,p_date date,p_time time,p_reason text) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.reschedule_plan(p_request_id,p_plan_id,p_revision,p_date,p_time,p_reason) $$;

create function qari_private.service_health() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform qari_private.require_console(array['viewer','manager','reviewer'],false);
 return jsonb_build_object('last_success',(select max(assessed_at) from public.recitation_attempts where status='assessed'),
 'active_leases',(select count(*) from public.recitation_attempts where status='submitted' and processing_until>now()),
 'retryable',(select count(*) from public.recitation_attempts a where status in ('failed','uploaded','submitted')
  and (processing_until is null or processing_until<now()) and not exists(select 1 from qari_private.assessment_reviews where attempt_id=a.id)),
 'failures',coalesce((select jsonb_agg(x) from (select error_message as category,count(*) as recordings from public.recitation_attempts where status='failed' group by error_message) x),'[]'),
 'last_probe',(select jsonb_build_object('checked_at',updated_at,'status',status,'result',result) from qari_private.admin_operations where action='service_health' order by created_at desc limit 1));
end $$;
create function public.admin_service_health() returns jsonb language sql security invoker set search_path='' as $$ select qari_private.service_health() $$;

do $$ declare definition text;
begin
 select pg_get_functiondef('qari_private.console_entity(text,uuid)'::regprocedure) into definition;
 definition:=replace(definition,'''learner'',to_jsonb(c)',
 $add$'learner',to_jsonb(c),'learning_revision',qari_private.learning_revision(c.id),
 'plans',coalesce((select jsonb_agg(to_jsonb(p)||jsonb_build_object('protected',qari_private.plan_is_protected(p.id)) order by lesson_date,session_time) from public.study_plan_items p where child_id=c.id and lesson_date>=(now() at time zone 'Asia/Karachi')::date),'[]')$add$);
 execute definition;
 select pg_get_functiondef('qari_private.prepare_operation(uuid,text,uuid,jsonb,text)'::regprocedure) into definition;
 definition:=replace(definition,'roles:=case when','roles:=case when p_action=''service_health'' then array[''viewer'',''manager'',''reviewer''] when');
 definition:=replace(definition,'p_action not in (''playback'',''teacher_playback'')','p_action not in (''playback'',''teacher_playback'',''service_health'')');
 execute definition;
 -- Retain original reward events but hide badges whose earned credit was explicitly corrected.
 select pg_get_functiondef('public.learner_rewards_summary(uuid)'::regprocedure) into definition;
 definition:=replace(definition,'filter(where kind=''takhti_mastery'')',
 'filter(where kind=''takhti_mastery'' and exists(select 1 from public.takhti_completions c where c.child_id=p_child_id and c.takhti_number=learner_reward_events.takhti_number and c.takhti_completed and c.evidence_source=''assessment''))');
 execute definition;
end $$;

revoke all on function qari_private.add_admin(uuid,text,text,text),qari_private.reschedule_plan(uuid,uuid,text,date,time,text),qari_private.service_health() from public,anon,authenticated;
grant execute on function qari_private.add_admin(uuid,text,text,text),qari_private.reschedule_plan(uuid,uuid,text,date,time,text),qari_private.service_health() to authenticated;
revoke all on function public.admin_add_access(uuid,text,text,text),public.admin_reschedule_plan(uuid,uuid,text,date,time,text),public.admin_service_health() from public,anon;
grant execute on function public.admin_add_access(uuid,text,text,text),public.admin_reschedule_plan(uuid,uuid,text,date,time,text),public.admin_service_health() to authenticated;
create or replace function qari_private.account_capabilities() returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 perform qari_private.assert_parent_session();
 return jsonb_build_object('account_type',case when exists(select 1 from auth.users where id=auth.uid()
 and raw_app_meta_data->>'account_type'='developer') then 'developer' else 'standard' end);
end $$;

-- Monitoring roles can see family counts without receiving contact details.
do $$ declare name text; definition text;
begin
 foreach name in array array['admin_parent_profiles','admin_learning_activity','admin_assessment_activity'] loop
  select pg_get_viewdef(('private.'||name)::regclass,true) into definition;
  definition:=regexp_replace(definition,'\m(?:public[.])?profiles\s+(?:AS\s+)?(profile|parent)\M',
   $replacement$(select id,created_at,updated_at,
    case when qari_private.console_role() in ('owner','manager') then email else null end as email,
    case when qari_private.console_role() in ('owner','manager') then full_name else 'Family' end as full_name
    from public.profiles) \1$replacement$,'g');
  execute format('create or replace view private.%I with(security_barrier=true) as %s',name,definition);
 end loop;
end $$;
create function qari_private.withdrawal_manifest() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform qari_private.require_console('{}',false);
 return jsonb_build_object('schema_version',1,'generated_at',now(),
 'revoked_export_ids',coalesce((select jsonb_agg(id) from qari_private.dataset_exports where status='revoked'),'[]'),
 'withdrawn_speaker_ids',coalesce((select jsonb_agg(distinct id) from (
  select speaker_id::text id from qari_private.learner_consents where not model_training or not reference_matching
  union select r->>'speaker_id' from qari_private.dataset_exports e,lateral jsonb_array_elements(e.manifest->'records') r where e.status='revoked'
 ) withdrawn),'[]'));
end $$;
create function public.admin_withdrawal_manifest() returns jsonb language sql security invoker set search_path='' as $$ select qari_private.withdrawal_manifest() $$;
revoke all on function qari_private.withdrawal_manifest(),public.admin_withdrawal_manifest() from public,anon,authenticated;
grant execute on function qari_private.withdrawal_manifest(),public.admin_withdrawal_manifest() to authenticated;

-- Claims and finalization follow the same learner-before-attempt lock order as reviews.
do $$ declare signature text; definition text;
begin
 foreach signature in array array['public.claim_recitation(uuid,uuid,uuid)','public.finalize_recitation(uuid,uuid,jsonb,jsonb)'] loop
  select pg_get_functiondef(signature::regprocedure) into definition;
  definition:=regexp_replace(definition,'\mbegin\M',E'begin\n perform 1 from public.children where id=(select child_id from public.recitation_attempts where id=p_attempt_id) for update;','i');
  execute definition;
 end loop;
end $$;
revoke all on function public.record_lesson_item_result(uuid,text,numeric,boolean,integer,integer,numeric,text[]) from public,anon,authenticated;
commit;
