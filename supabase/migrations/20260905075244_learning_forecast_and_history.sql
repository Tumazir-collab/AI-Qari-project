create function qari_private.refresh_forecast(p_child_id uuid,p_start_date date,p_end_date date)
returns void language plpgsql security definer set search_path='' as $$
declare v_child public.children%rowtype; v_routine public.child_study_routines%rowtype;
  v_date date; v_takhti integer; v_remaining integer; v_capacity integer;
begin
  if p_start_date is null or p_end_date is null then raise exception 'Forecast dates are required.'; end if;
  -- Renew an exhausted horizon; never generate more than one 90-day window.
  if p_end_date<=p_start_date then p_end_date:=p_start_date+89; end if;
  p_end_date:=least(p_end_date,p_start_date+89);
  select * into v_child from public.children where id=p_child_id and parent_id=auth.uid() and is_active for update;
  if not found then raise exception 'Learner unavailable.' using errcode='42501'; end if;
  select * into v_routine from public.child_study_routines where child_id=p_child_id and parent_id=auth.uid();
  if not found then return; end if;
  delete from public.study_plan_items p where p.child_id=p_child_id and p.parent_id=auth.uid()
    and p.status='scheduled' and p.lesson_date>=p_start_date
    and not exists(select 1 from public.lesson_sessions s where s.study_plan_item_id=p.id)
    and not exists(select 1 from public.recitation_attempts a where a.study_plan_item_id=p.id)
    and not exists(select 1 from public.qaida_item_progress i where i.study_plan_item_id=p.id)
    and not exists(select 1 from public.takhti_completions t where t.study_plan_item_id=p.id)
    and not exists(select 1 from public.study_session_checklists k where k.study_plan_item_id=p.id);
  if exists(select 1 from public.takhti_completions where child_id=p_child_id and takhti_number=12 and evidence_source='assessment') then return; end if;
  v_takhti:=v_child.current_takhti;
  v_capacity:=qari_private.queue_size(v_child.learning_pace,v_routine.session_minutes);
  select count(*) into v_remaining from public.qaida_practice_items c where c.takhti_number=v_takhti
    and not exists(select 1 from public.qaida_item_progress p join public.pronunciation_results r on r.id=p.result_id
      where p.child_id=p_child_id and p.item_id=c.id and p.status='completed' and r.passed and r.provider='azure_speech');
  for v_date in select d::date from generate_series(p_start_date::timestamp,p_end_date::timestamp,interval '1 day') d loop
    if not(extract(isodow from v_date)::integer=any(v_routine.study_days)) then continue; end if;
    while v_remaining<=0 and v_takhti<12 loop
      v_takhti:=v_takhti+1;
      select count(*) into v_remaining from public.qaida_practice_items where takhti_number=v_takhti;
    end loop;
    if v_remaining<=0 then exit; end if;
    if exists(select 1 from public.study_plan_items where child_id=p_child_id and lesson_date=v_date and session_time=v_routine.session_time) then
      -- Existing completed slots have already been counted in actual progress.
      if exists(select 1 from public.study_plan_items where child_id=p_child_id and lesson_date=v_date and session_time=v_routine.session_time and status in ('scheduled','rescheduled')) then
        v_remaining:=v_remaining-v_capacity;
      end if;
      continue;
    end if;
    insert into public.study_plan_items(routine_id,child_id,parent_id,takhti_number,lesson_date,session_time,session_minutes,reminder_minutes_before,status)
      values(v_routine.id,p_child_id,auth.uid(),v_takhti,v_date,v_routine.session_time,v_routine.session_minutes,v_routine.reminder_minutes_before,'scheduled');
    v_remaining:=v_remaining-v_capacity;
  end loop;
end $$;

create or replace function public.replace_future_study_plan(p_child_id uuid,p_start_date date,p_rows jsonb)
returns void language sql security invoker set search_path='' as $$
  -- p_rows is retained for wire compatibility; assignments are server-derived.
  select qari_private.refresh_forecast(p_child_id,p_start_date,p_start_date+89)
$$;
create function public.refresh_study_forecast(p_child_id uuid,p_start_date date) returns void
language sql security invoker set search_path='' as $$
  select qari_private.refresh_forecast(p_child_id,p_start_date,
    greatest(p_start_date,coalesce((select max(lesson_date) from public.study_plan_items where child_id=p_child_id and parent_id=auth.uid()),p_start_date+89)))
$$;
revoke all on function qari_private.refresh_forecast(uuid,date,date) from public,anon;
grant execute on function qari_private.refresh_forecast(uuid,date,date) to authenticated;
revoke all on function public.refresh_study_forecast(uuid,date) from public,anon;
grant execute on function public.refresh_study_forecast(uuid,date) to authenticated;
revoke delete on public.study_plan_items from authenticated;

-- A parent can mark attendance/reschedule, but cannot rewrite a started lesson.
create function qari_private.guard_started_plan() returns trigger language plpgsql set search_path='' as $$
begin
  if current_user in ('authenticated','anon') and
    (new.child_id is distinct from old.child_id or new.parent_id is distinct from old.parent_id
     or new.takhti_number is distinct from old.takhti_number) and
    exists(select 1 from public.lesson_sessions where study_plan_item_id=old.id) then
    raise exception 'Started lesson assignments cannot be changed.';
  end if;
  return new;
end $$;
create trigger study_plan_guard_started before update on public.study_plan_items
for each row execute function qari_private.guard_started_plan();

-- One row per plan/session, with a nested bounded attempt page fetched separately.
create view public.learner_session_history with (security_invoker=true) as
select p.id,p.parent_id,p.child_id,p.takhti_number,p.lesson_date,p.session_time,p.status as attendance_status,
  s.id as session_id,s.status as session_status,s.started_at,s.completed_at,
  cardinality(s.scheduled_item_ids) as scheduled_items,
  (select count(*) from unnest(s.scheduled_item_ids) i where i=any(s.completed_item_ids)) as completed_items,
  coalesce((coalesce(s.completed_at,s.started_at) at time zone 'Asia/Karachi')::date,p.lesson_date) as history_date
from public.study_plan_items p left join public.lesson_sessions s on s.study_plan_item_id=p.id and s.parent_id=p.parent_id;
grant select on public.learner_session_history to authenticated;

create view public.learner_attempt_history with (security_invoker=true) as
select a.id,a.parent_id,a.child_id,a.study_plan_item_id,a.practice_item_id,a.created_at,a.status,a.error_message,
  p.takhti_number,coalesce(c.display_text,a.expected_text) as display_text,
  r.id as result_id,r.provider,r.pronunciation_score,r.passed,r.feedback,r.weak_letters
from public.recitation_attempts a join public.study_plan_items p on p.id=a.study_plan_item_id
left join public.qaida_practice_items c on c.id=a.practice_item_id
left join public.pronunciation_results r on r.attempt_id=a.id;
grant select on public.learner_attempt_history to authenticated;

create function public.learner_progress_summary(p_child_id uuid,p_since timestamptz default null)
returns jsonb language sql security invoker set search_path='' as $$
  with results as (
    select r.*,a.assessed_at from public.pronunciation_results r
      join public.recitation_attempts a on a.id=r.attempt_id
    where r.parent_id=auth.uid() and r.child_id=p_child_id and r.provider='azure_speech'
      and a.status='assessed' and (p_since is null or a.assessed_at>=p_since)
  ), daily as (
    select (assessed_at at time zone 'Asia/Karachi')::date as day,avg(pronunciation_score) as average,count(*) as samples
    from results group by 1 order by 1
  ), suggestions as (select distinct unnest(weak_letters) as letter from results)
  select jsonb_build_object(
    'assessed_attempts',(select count(*) from results),
    'passed_attempts',(select count(*) from results where passed),
    'average_score',(select avg(pronunciation_score) from results),
    'completed_sessions',(select count(*) from public.lesson_sessions where parent_id=auth.uid() and child_id=p_child_id and status='completed' and (p_since is null or coalesce(completed_at,scheduled_date::timestamp at time zone 'Asia/Karachi')>=p_since)),
    'mastered_takhtis',(select count(distinct takhti_number) from public.takhti_completions where parent_id=auth.uid() and child_id=p_child_id and evidence_source='assessment' and (p_since is null or completed_at>=p_since)),
    'legacy_completions',(select count(*) from public.takhti_completions where parent_id=auth.uid() and child_id=p_child_id and evidence_source='legacy' and (p_since is null or completed_at>=p_since)),
    'daily',coalesce((select jsonb_agg(to_jsonb(daily)) from daily),'[]'::jsonb),
    'suggested_letters',coalesce((select jsonb_agg(letter order by letter) from suggestions),'[]'::jsonb))
$$;
revoke all on function public.learner_progress_summary(uuid,timestamptz) from public,anon;
grant execute on function public.learner_progress_summary(uuid,timestamptz) to authenticated;

create function public.learner_dashboard_summary(p_child_id uuid,p_today date)
returns jsonb language sql security invoker set search_path='' as $$
  select jsonb_build_object(
    'scheduled_count',(select count(*) from public.study_plan_items where child_id=p_child_id and parent_id=auth.uid() and status in ('scheduled','rescheduled')),
    'completed_count',(select count(*) from public.study_plan_items where child_id=p_child_id and parent_id=auth.uid() and status='completed'),
    'missed_count',(select count(*) from public.study_plan_items where child_id=p_child_id and parent_id=auth.uid() and status='missed'),
    'progress',public.learner_progress_summary(p_child_id,null),
    'latest_result',(select to_jsonb(r)-'provider_payload' from public.pronunciation_results r
      join public.recitation_attempts a on a.id=r.attempt_id
      where r.child_id=p_child_id and r.parent_id=auth.uid() and r.provider='azure_speech' and a.status='assessed'
      order by r.created_at desc,r.id desc limit 1),
    'next_plan_item',(select to_jsonb(p) from public.study_plan_items p
      left join public.lesson_sessions s on s.study_plan_item_id=p.id
      where p.child_id=p_child_id and p.parent_id=auth.uid() and (s.status='in_progress' or p.status in ('scheduled','rescheduled'))
      order by (s.status='in_progress') desc nulls last,(p.lesson_date>=p_today) desc,p.lesson_date,p.session_time,p.id limit 1))
$$;
revoke all on function public.learner_dashboard_summary(uuid,date) from public,anon;
grant execute on function public.learner_dashboard_summary(uuid,date) to authenticated;

create function qari_private.save_study_routine(p_child_id uuid,p_days integer[],p_time time,
  p_minutes integer,p_reminder integer,p_start_date date) returns void
language plpgsql security definer set search_path='' as $$
begin
  perform 1 from public.children where id=p_child_id and parent_id=auth.uid() and is_active for update;
  if not found then raise exception 'Learner unavailable.' using errcode='42501'; end if;
  if p_start_date is null then raise exception 'Start date is required.'; end if;
  insert into public.child_study_routines(child_id,parent_id,study_days,session_time,session_minutes,reminder_minutes_before)
    values(p_child_id,auth.uid(),p_days,p_time,p_minutes,p_reminder)
  on conflict(child_id,parent_id) do update set study_days=excluded.study_days,session_time=excluded.session_time,
    session_minutes=excluded.session_minutes,reminder_minutes_before=excluded.reminder_minutes_before;
  perform qari_private.refresh_forecast(p_child_id,p_start_date,p_start_date+89);
end $$;
create function public.save_study_routine(p_child_id uuid,p_days integer[],p_time time,p_minutes integer,p_reminder integer,p_start_date date)
returns void language sql security invoker set search_path='' as $$
  select qari_private.save_study_routine(p_child_id,p_days,p_time,p_minutes,p_reminder,p_start_date)
$$;
revoke all on function qari_private.save_study_routine(uuid,integer[],time,integer,integer,date),public.save_study_routine(uuid,integer[],time,integer,integer,date) from public,anon;
grant execute on function qari_private.save_study_routine(uuid,integer[],time,integer,integer,date),public.save_study_routine(uuid,integer[],time,integer,integer,date) to authenticated;

create function qari_private.refresh_changed_pace() returns trigger language plpgsql security definer set search_path='' as $$
begin
  if new.learning_pace is distinct from old.learning_pace and auth.uid()=new.parent_id then
    perform qari_private.refresh_forecast(new.id,(now() at time zone 'Asia/Karachi')::date,
      coalesce((select max(lesson_date) from public.study_plan_items where child_id=new.id),(now() at time zone 'Asia/Karachi')::date+89));
  end if;
  return new;
end $$;
create trigger children_refresh_forecast after update of learning_pace on public.children
  for each row execute function qari_private.refresh_changed_pace();

create function public.takhti_assessment_metrics(p_child_id uuid,p_takhti integer,p_plan_id uuid)
returns jsonb language sql security invoker set search_path='' as $$
  with results as (
    select r.pronunciation_score,r.passed,r.weak_letters,a.study_plan_item_id from public.pronunciation_results r
      join public.recitation_attempts a on a.id=r.attempt_id
      join public.study_plan_items p on p.id=a.study_plan_item_id
    where r.parent_id=auth.uid() and r.child_id=p_child_id and p.takhti_number=p_takhti
      and a.status='assessed' and r.provider='azure_speech'
  ) select jsonb_build_object('total_attempts',count(*),'average_score',avg(pronunciation_score),
    'current_plan_average_score',avg(pronunciation_score) filter(where study_plan_item_id=p_plan_id),
    'current_plan_retry_count',count(*) filter(where study_plan_item_id=p_plan_id and not passed),
    'weak_letters',coalesce((select jsonb_agg(letter order by letter) from (select distinct unnest(weak_letters) as letter from results) letters),'[]'::jsonb))
  from results
$$;
revoke all on function public.takhti_assessment_metrics(uuid,integer,uuid) from public,anon;
grant execute on function public.takhti_assessment_metrics(uuid,integer,uuid) to authenticated;

-- Attendance/reschedule edits reforecast; internal completion already does this once.
create function qari_private.refresh_changed_attendance() returns trigger language plpgsql
security invoker set search_path='' as $$
begin
  if current_user='authenticated' and (new.status is distinct from old.status or new.lesson_date is distinct from old.lesson_date) then
    perform qari_private.refresh_forecast(new.child_id,(now() at time zone 'Asia/Karachi')::date,
      coalesce((select max(lesson_date) from public.study_plan_items where child_id=new.child_id),(now() at time zone 'Asia/Karachi')::date+89));
  end if;
  return new;
end $$;
create trigger study_plan_refresh_attendance after update of status,lesson_date on public.study_plan_items
  for each row execute function qari_private.refresh_changed_attendance();
