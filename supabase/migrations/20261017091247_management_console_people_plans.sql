begin;
create function qari_private.save_learner(p_request uuid,p_parent uuid,p_child uuid,p_revision bigint,p_values jsonb,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_parent,p_child,p_revision,p_values,p_reason); prior jsonb; c public.children%rowtype;
begin
 prior:=qari_private.begin_admin_request(p_request,'save_learner',payload,array['manager']);
 if prior is not null then return prior; end if;
 if not qari_private.account_active(p_parent) or exists(select 1 from public.admin_users where user_id=p_parent) then
   raise exception 'Select an active family account.';
 end if;
 if length(btrim(coalesce(p_values->>'display_name',''))) not between 2 and 80 or coalesce(p_values->>'learning_pace','') not in ('relaxed','standard','accelerated')
   or coalesce((p_values->>'mastery_threshold')::integer,0) not between 60 and 100 or jsonb_typeof(p_values->'is_active') is distinct from 'boolean' then raise exception 'Invalid learner preferences.' using errcode='22023'; end if;
 if p_child is null then
   if p_revision<>0 then raise exception 'Invalid new learner revision.'; end if;
   insert into public.children(parent_id,display_name,learning_pace,mastery_threshold,is_active)
   values(p_parent,btrim(p_values->>'display_name'),p_values->>'learning_pace',
     (p_values->>'mastery_threshold')::integer,(p_values->>'is_active')::boolean) returning * into c;
 else
   select * into c from public.children where id=p_child and parent_id=p_parent for update;
   if not found then raise exception 'Learner unavailable.'; end if;
   if c.revision is distinct from p_revision then raise exception 'Learner changed. Reload before saving.' using errcode='40001'; end if;
   update public.children set display_name=btrim(p_values->>'display_name'),learning_pace=p_values->>'learning_pace',
     mastery_threshold=(p_values->>'mastery_threshold')::integer,is_active=(p_values->>'is_active')::boolean
   where id=c.id returning * into c;
 end if;
 return qari_private.finish_admin_request(p_request,'save_learner',payload,c.id::text,p_reason,
   jsonb_build_object('fields',array['display_name','learning_pace','mastery_threshold','is_active']),to_jsonb(c));
end $$;
create function public.admin_save_learner(p_request_id uuid,p_parent_id uuid,p_child_id uuid,p_revision bigint,p_values jsonb,p_reason text)
returns jsonb language sql security invoker set search_path='' as $$
 select qari_private.save_learner(p_request_id,p_parent_id,p_child_id,p_revision,p_values,p_reason)
$$;
create function qari_private.save_family_settings(p_request uuid,p_parent uuid,p_revision bigint,p_values jsonb,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_parent,p_revision,p_values,p_reason); prior jsonb; s public.family_settings%rowtype;
begin
 prior:=qari_private.begin_admin_request(p_request,'family_settings',payload,array['manager']);
 if prior is not null then return prior; end if;
 perform 1 from public.profiles where id=p_parent for update;
 if not found then raise exception 'Family unavailable.'; end if;
 select * into s from public.family_settings where parent_id=p_parent for update;
 if coalesce(s.revision,0) is distinct from p_revision then raise exception 'Settings changed. Reload.' using errcode='40001'; end if;
 insert into public.family_settings(parent_id,study_days_per_week,session_minutes,repetitions_per_letter,reminder_time)
 values(p_parent,(p_values->>'study_days_per_week')::integer,(p_values->>'session_minutes')::integer,
   (p_values->>'repetitions_per_letter')::integer,nullif(p_values->>'reminder_time','')::time)
 on conflict(parent_id) do update set study_days_per_week=excluded.study_days_per_week,
   session_minutes=excluded.session_minutes,repetitions_per_letter=excluded.repetitions_per_letter,reminder_time=excluded.reminder_time
 returning * into s;
 return qari_private.finish_admin_request(p_request,'family_settings',payload,p_parent::text,p_reason,
   jsonb_build_object('fields',array['study_days_per_week','session_minutes','repetitions_per_letter','reminder_time']),to_jsonb(s));
end $$;
create function public.admin_save_family_settings(p_request_id uuid,p_parent_id uuid,p_revision bigint,p_values jsonb,p_reason text)
returns jsonb language sql security invoker set search_path='' as $$
 select qari_private.save_family_settings(p_request_id,p_parent_id,p_revision,p_values,p_reason)
$$;

create function qari_private.plan_is_protected(p_plan uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.study_plan_items where id=p_plan and status<>'scheduled')
 or exists(select 1 from public.lesson_sessions where study_plan_item_id=p_plan)
 or exists(select 1 from public.recitation_attempts where study_plan_item_id=p_plan)
 or exists(select 1 from public.qaida_item_progress where study_plan_item_id=p_plan)
 or exists(select 1 from public.takhti_completions where study_plan_item_id=p_plan)
 or exists(select 1 from public.study_session_checklists where study_plan_item_id=p_plan)
$$;
create function qari_private.learning_revision(p_child uuid) returns text
language sql stable security definer set search_path='' as $$
 select md5(jsonb_build_array(
 (select to_jsonb(c) from public.children c where id=p_child),
 (select to_jsonb(r) from public.child_study_routines r where child_id=p_child),
 (select jsonb_agg(to_jsonb(p) order by id) from public.study_plan_items p where child_id=p_child),
 (select jsonb_agg(to_jsonb(s) order by id) from public.lesson_sessions s where child_id=p_child),
 (select jsonb_agg(jsonb_build_array(id,status,updated_at) order by id) from public.recitation_attempts where child_id=p_child),
 (select jsonb_agg(to_jsonb(c) order by id) from qari_private.learning_credits c where child_id=p_child),
 (select jsonb_agg(to_jsonb(k) order by id) from public.study_session_checklists k where child_id=p_child)
 )::text)
$$;
create function qari_private.routine_projection(p_child uuid,p_values jsonb,p_start date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare c public.children%rowtype; days integer[]; t time; minutes integer; reminder integer; active boolean;
 d date; takhti integer; remaining integer; capacity integer; rows jsonb:='[]'; removable uuid[]; retained jsonb;
begin
 select * into c from public.children where id=p_child;
 if not found or not c.is_active then raise exception 'Learner unavailable.'; end if;
 if p_start is null then raise exception 'Start date is required.'; end if;
 select array_agg(distinct v::integer order by v::integer) into days from jsonb_array_elements_text(p_values->'study_days') v;
 t:=(p_values->>'session_time')::time; minutes:=(p_values->>'session_minutes')::integer;
 reminder:=(p_values->>'reminder_minutes_before')::integer; active:=(p_values->>'is_active')::boolean;
 if days is null or cardinality(days) not between 1 and 7 or not(days<@array[1,2,3,4,5,6,7])
   or t is null or minutes is null or minutes not between 15 and 60
   or reminder is null or reminder not between 0 and 1440 or active is null then raise exception 'Invalid routine.' using errcode='22023'; end if;
 select coalesce(array_agg(id),'{}') into removable from public.study_plan_items
   where child_id=p_child and lesson_date between p_start and p_start+89 and not qari_private.plan_is_protected(id);
 select coalesce(jsonb_agg(to_jsonb(p) order by lesson_date,session_time),'[]') into retained
   from public.study_plan_items p where child_id=p_child and lesson_date between p_start and p_start+89 and not(id=any(removable));
 takhti:=c.current_takhti; capacity:=qari_private.queue_size(c.learning_pace,minutes);
 select count(*) into remaining from public.qaida_practice_items where takhti_number=takhti
   and not(id=any(qari_private.credited_items(p_child,takhti)));
 if active then
 for d in select x::date from generate_series(p_start::timestamp,(p_start+89)::timestamp,interval '1 day') x loop
   if not(extract(isodow from d)::integer=any(days)) then continue; end if;
   while remaining<=0 and takhti<10 loop
     takhti:=takhti+1;
     select count(*) into remaining from public.qaida_practice_items where takhti_number=takhti
       and not(id=any(qari_private.credited_items(p_child,takhti)));
   end loop;
   if remaining<=0 then exit; end if;
   if exists(select 1 from public.study_plan_items where child_id=p_child and lesson_date=d and session_time=t and not(id=any(removable))) then
     if exists(select 1 from public.study_plan_items where child_id=p_child and lesson_date=d and session_time=t
       and status in ('scheduled','rescheduled') and not(id=any(removable))) then remaining:=remaining-capacity; end if;
     continue;
   end if;
   rows:=rows||jsonb_build_array(jsonb_build_object('lesson_date',d,'session_time',t,'takhti_number',takhti,
     'session_minutes',minutes,'reminder_minutes_before',reminder));
   remaining:=remaining-capacity;
 end loop;
 end if;
 return jsonb_build_object('revision',qari_private.learning_revision(p_child),'remove_ids',to_jsonb(removable),
   'retained',retained,'scheduled',rows,'start_date',p_start,'end_date',p_start+89,
   'routine',jsonb_build_object('study_days',days,'session_time',t,'session_minutes',minutes,'reminder_minutes_before',reminder,'is_active',active));
end $$;
create function qari_private.apply_routine_projection(p_child uuid,p_projection jsonb) returns void
language plpgsql security definer set search_path='' as $$
declare parent uuid; routine uuid; settings jsonb:=p_projection->'routine';
begin
 select parent_id into parent from public.children where id=p_child for update;
 insert into public.child_study_routines(child_id,parent_id,study_days,session_time,session_minutes,reminder_minutes_before,is_active)
 values(p_child,parent,array(select jsonb_array_elements_text(settings->'study_days')::integer),
   (settings->>'session_time')::time,(settings->>'session_minutes')::integer,
   (settings->>'reminder_minutes_before')::integer,(settings->>'is_active')::boolean)
 on conflict(child_id,parent_id) do update set study_days=excluded.study_days,session_time=excluded.session_time,
   session_minutes=excluded.session_minutes,reminder_minutes_before=excluded.reminder_minutes_before,is_active=excluded.is_active
 returning id into routine;
 delete from public.study_plan_items where child_id=p_child
   and id in(select jsonb_array_elements_text(p_projection->'remove_ids')::uuid)
   and not qari_private.plan_is_protected(id);
 insert into public.study_plan_items(routine_id,child_id,parent_id,takhti_number,lesson_date,session_time,session_minutes,reminder_minutes_before,status)
 select routine,p_child,parent,x.takhti_number,x.lesson_date,x.session_time,x.session_minutes,x.reminder_minutes_before,'scheduled'
 from jsonb_to_recordset(p_projection->'scheduled') x(takhti_number integer,lesson_date date,session_time time,session_minutes integer,reminder_minutes_before integer);
end $$;
create function qari_private.preview_routine(p_child uuid,p_values jsonb,p_start date) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 perform qari_private.require_console(array['manager'],false);
 if p_start<(now() at time zone 'Asia/Karachi')::date then raise exception 'Choose today or a future date.'; end if;
 return qari_private.routine_projection(p_child,p_values,p_start);
end $$;
create function public.admin_preview_routine(p_child_id uuid,p_values jsonb,p_start_date date) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.preview_routine(p_child_id,p_values,p_start_date) $$;
create function qari_private.commit_routine(p_request uuid,p_child uuid,p_revision text,p_values jsonb,p_start date,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare payload jsonb:=jsonb_build_array(p_child,p_revision,p_values,p_start,p_reason); prior jsonb; projection jsonb;
begin
 prior:=qari_private.begin_admin_request(p_request,'routine',payload,array['manager']);
 if prior is not null then return prior; end if;
 perform 1 from public.children where id=p_child for update;
 projection:=qari_private.preview_routine(p_child,p_values,p_start);
 if projection->>'revision' is distinct from p_revision then raise exception 'Learning activity changed. Preview again.' using errcode='40001'; end if;
 perform qari_private.apply_routine_projection(p_child,projection);
 return qari_private.finish_admin_request(p_request,'routine',payload,p_child::text,p_reason,
   jsonb_build_object('removed',jsonb_array_length(projection->'remove_ids'),'scheduled',jsonb_array_length(projection->'scheduled')),
   jsonb_build_object('saved',true,'revision',qari_private.learning_revision(p_child)));
end $$;
create function public.admin_commit_routine(p_request_id uuid,p_child_id uuid,p_revision text,p_values jsonb,p_start_date date,p_reason text)
returns jsonb language sql security invoker set search_path='' as $$
 select qari_private.commit_routine(p_request_id,p_child_id,p_revision,p_values,p_start_date,p_reason)
$$;

create function qari_private.refresh_learner_forecast(p_child uuid,p_start date) returns void
language plpgsql security definer set search_path='' as $$
declare routine jsonb;
begin
 select to_jsonb(r) into routine from public.child_study_routines r where child_id=p_child;
 if routine is not null and exists(select 1 from public.children where id=p_child and is_active) then
   perform qari_private.apply_routine_projection(p_child,qari_private.routine_projection(p_child,routine,p_start));
 end if;
end $$;
create or replace function qari_private.refresh_forecast(p_child_id uuid,p_start_date date,p_end_date date) returns void
language plpgsql security definer set search_path='' as $$
begin
 perform qari_private.assert_parent_session();
 if not exists(select 1 from public.children where id=p_child_id and parent_id=auth.uid() and is_active) then raise exception 'Learner unavailable.' using errcode='42501'; end if;
 if p_start_date is null or p_end_date is null then raise exception 'Forecast dates are required.'; end if;
 perform qari_private.refresh_learner_forecast(p_child_id,p_start_date);
end $$;
do $$ declare definition text;
begin
 select pg_get_functiondef('qari_private.apply_learning_credit(uuid)'::regprocedure) into definition;
 definition:=replace(definition,$needle$return jsonb_build_object('status','credited','credit_id',v_credit);$needle$,
  $replacement$perform qari_private.refresh_learner_forecast(a.child_id,(now() at time zone 'Asia/Karachi')::date);
  return jsonb_build_object('status','credited','credit_id',v_credit);$replacement$);
 execute definition;
end $$;

create function qari_private.serialize_learning_change() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is not null then perform qari_private.assert_parent_session(); end if;
 perform 1 from public.children where id=new.child_id for update;
 return new;
end $$;
create trigger console_plan_lock before insert or update on public.study_plan_items for each row execute function qari_private.serialize_learning_change();
create trigger console_session_lock before insert or update on public.lesson_sessions for each row execute function qari_private.serialize_learning_change();
create trigger console_routine_lock before insert or update on public.child_study_routines for each row execute function qari_private.serialize_learning_change();
create trigger console_checklist_lock before insert or update on public.study_session_checklists for each row execute function qari_private.serialize_learning_change();

revoke all on function qari_private.save_learner(uuid,uuid,uuid,bigint,jsonb,text),qari_private.save_family_settings(uuid,uuid,bigint,jsonb,text),
 qari_private.plan_is_protected(uuid),qari_private.learning_revision(uuid),qari_private.routine_projection(uuid,jsonb,date),
 qari_private.apply_routine_projection(uuid,jsonb),qari_private.preview_routine(uuid,jsonb,date),
 qari_private.commit_routine(uuid,uuid,text,jsonb,date,text),qari_private.refresh_learner_forecast(uuid,date),qari_private.serialize_learning_change()
 from public,anon,authenticated;
grant execute on function qari_private.save_learner(uuid,uuid,uuid,bigint,jsonb,text),qari_private.save_family_settings(uuid,uuid,bigint,jsonb,text),
 qari_private.preview_routine(uuid,jsonb,date),qari_private.commit_routine(uuid,uuid,text,jsonb,date,text) to authenticated;
revoke all on function public.admin_save_learner(uuid,uuid,uuid,bigint,jsonb,text),public.admin_save_family_settings(uuid,uuid,bigint,jsonb,text),
 public.admin_preview_routine(uuid,jsonb,date),public.admin_commit_routine(uuid,uuid,text,jsonb,date,text) from public,anon;
grant execute on function public.admin_save_learner(uuid,uuid,uuid,bigint,jsonb,text),public.admin_save_family_settings(uuid,uuid,bigint,jsonb,text),
 public.admin_preview_routine(uuid,jsonb,date),public.admin_commit_routine(uuid,uuid,text,jsonb,date,text) to authenticated;
commit;
