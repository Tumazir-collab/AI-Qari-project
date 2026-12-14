begin;

-- Role is server-owned. New users without this app metadata remain standard.
do $$
begin
  if (select count(*) from auth.users where lower(email) = 'tzay9002@gmail.com') <> 1 then
    raise exception 'The requested developer account must already exist.';
  end if;
end $$;
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
  || jsonb_build_object('account_type', 'developer')
where lower(email) = 'tzay9002@gmail.com';

create function qari_private.account_capabilities() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('account_type', case when exists(
    select 1 from auth.users where id = auth.uid()
      and raw_app_meta_data->>'account_type' = 'developer'
  ) then 'developer' else 'standard' end)
$$;
create function public.account_capabilities() returns jsonb
language sql stable security invoker set search_path = '' as $$
  select qari_private.account_capabilities()
$$;
revoke all on function qari_private.account_capabilities(), public.account_capabilities() from public, anon;
grant execute on function qari_private.account_capabilities(), public.account_capabilities() to authenticated;

alter table public.lesson_sessions add column skipped_item_ids text[] not null default '{}';
alter table public.qaida_item_progress add column skipped_at timestamptz;
alter table public.qaida_item_progress drop constraint qaida_item_progress_status_check;
alter table public.qaida_item_progress add constraint qaida_item_progress_status_check
  check(status in ('locked', 'scheduledNext', 'current', 'completed', 'skipped'));

-- Only currently uncleared skips are offered for retry. A genuine pass in any
-- lesson clears the red marker, while the original skip remains in history.
create view public.learner_skipped_items with (security_invoker = true) as
select distinct on (p.child_id, p.item_id)
  p.parent_id, p.child_id, p.item_id, c.lesson_item_id, c.takhti_number,
  c.item_order, c.display_text, c.reference_text, p.study_plan_item_id,
  s.id as session_id, plan.routine_id, plan.lesson_date, plan.session_time,
  plan.session_minutes, plan.reminder_minutes_before, plan.status, p.skipped_at
from public.qaida_item_progress p
join public.children ch on ch.id = p.child_id and ch.parent_id = p.parent_id and ch.is_active
join public.qaida_practice_items c on c.id = p.item_id and c.takhti_number = p.takhti_number
join public.lesson_sessions s on s.study_plan_item_id = p.study_plan_item_id
  and s.child_id = p.child_id and s.parent_id = p.parent_id
join public.study_plan_items plan on plan.id = p.study_plan_item_id
  and plan.child_id = p.child_id and plan.parent_id = p.parent_id
where p.status = 'skipped' and p.skipped_at is not null
  and not exists(select 1 from public.learner_revision_items r
    where r.child_id = p.child_id and r.item_id = p.item_id and r.parent_id = p.parent_id)
order by p.child_id, p.item_id, p.skipped_at desc, p.id desc;
revoke all on public.learner_skipped_items from public, anon, authenticated;
grant select on public.learner_skipped_items to authenticated, service_role;

create view public.learner_review_items with (security_invoker = true) as
select r.*, 'completed'::text as word_status, null::timestamptz as skipped_at
from public.learner_revision_items r
union all
select s.parent_id, s.child_id, s.item_id, s.lesson_item_id, s.takhti_number,
  s.item_order, s.display_text, s.reference_text, s.study_plan_item_id, s.session_id,
  s.routine_id, s.lesson_date, s.session_time, s.session_minutes,
  s.reminder_minutes_before, s.status, null::timestamptz as completed_at,
  'skipped'::text as word_status, s.skipped_at
from public.learner_skipped_items s;
revoke all on public.learner_review_items from public, anon, authenticated;
grant select on public.learner_review_items to authenticated, service_role;

create function qari_private.lesson_session_payload(p_session public.lesson_sessions) returns jsonb
language sql stable security invoker set search_path = '' as $$
  select to_jsonb(p_session) || jsonb_build_object('skipped_word_ids',
    coalesce((select jsonb_agg(item_id order by item_order)
      from public.learner_skipped_items where child_id = p_session.child_id
        and parent_id = p_session.parent_id and takhti_number = p_session.takhti_number), '[]'::jsonb))
$$;
revoke all on function qari_private.lesson_session_payload(public.lesson_sessions) from public, anon, authenticated;

create or replace function public.learner_curriculum_summary(p_child_id uuid) returns jsonb
language sql security invoker set search_path = '' as $$
  select jsonb_build_object('child_id', ch.id, 'current_takhti', ch.current_takhti,
    'developer_access', public.account_capabilities()->>'account_type' = 'developer',
    'takhtis', (select jsonb_agg(jsonb_build_object(
      'takhti_number', t.takhti_number, 'total_items', t.total,
      'mastered_items', (select count(*) from public.learner_revision_items i
        where i.child_id = ch.id and i.takhti_number = t.takhti_number),
      'skipped_items', (select count(*) from public.learner_skipped_items i
        where i.child_id = ch.id and i.takhti_number = t.takhti_number),
      'mastered', exists(select 1 from public.takhti_completions m
        where m.child_id = ch.id and m.parent_id = auth.uid()
          and m.takhti_number = t.takhti_number and m.evidence_source = 'assessment'
          and m.takhti_completed)) order by t.takhti_number)
      from (select takhti_number, count(*) as total from public.qaida_practice_items
        where takhti_number between 1 and 10 group by takhti_number) t))
  from public.children ch where ch.id = p_child_id and ch.parent_id = auth.uid() and ch.is_active
$$;

create function qari_private.skip_lesson_item(p_session_id uuid, p_item_id text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_parent uuid := auth.uid(); v_session public.lesson_sessions%rowtype;
  v_skipped text[]; v_next text;
begin
  perform 1 from public.children where id = (
    select child_id from public.lesson_sessions where id = p_session_id and parent_id = v_parent
  ) and parent_id = v_parent and is_active for update;
  if not found then raise exception 'Learner is unavailable.' using errcode = '42501'; end if;
  select * into v_session from public.lesson_sessions
    where id = p_session_id and parent_id = v_parent for update;
  if not found then raise exception 'Session unavailable.' using errcode = '42501'; end if;
  if p_item_id = any(v_session.skipped_item_ids) then
    return qari_private.lesson_session_payload(v_session);
  end if;
  if v_session.status <> 'in_progress' or p_item_id is distinct from v_session.current_item_id then
    raise exception 'Only the current word can be skipped.' using errcode = '42501';
  end if;
  if not exists(select 1 from public.qaida_practice_items
    where id = p_item_id and takhti_number = v_session.takhti_number)
    or p_item_id = any(v_session.completed_item_ids)
    or exists(select 1 from public.learner_revision_items
      where child_id = v_session.child_id and parent_id = v_parent and item_id = p_item_id) then
    raise exception 'This word cannot be skipped.' using errcode = '42501';
  end if;
  insert into public.qaida_item_progress(parent_id, child_id, study_plan_item_id,
    takhti_number, item_id, status, attempts_count, skipped_at)
  values(v_parent, v_session.child_id, v_session.study_plan_item_id,
    v_session.takhti_number, p_item_id, 'skipped',
    (select count(*) from public.recitation_attempts where parent_id = v_parent
      and study_plan_item_id = v_session.study_plan_item_id and practice_item_id = p_item_id
      and status = 'assessed'), now())
  on conflict(study_plan_item_id, item_id, parent_id) do update
    set status = 'skipped', attempts_count = excluded.attempts_count,
      skipped_at = excluded.skipped_at, completed_at = null,
      result_id = null, pronunciation_score = null;
  v_skipped := array_append(v_session.skipped_item_ids, p_item_id);
  select id into v_next from unnest(v_session.scheduled_item_ids) with ordinality q(id, ord)
    where not(id = any(v_session.completed_item_ids)) and not(id = any(v_skipped))
    order by ord limit 1;
  update public.lesson_sessions set skipped_item_ids = v_skipped, current_item_id = v_next,
    status = case when v_next is null then 'completed' else 'in_progress' end,
    completed_at = case when v_next is null then now() else null end
    where id = p_session_id returning * into v_session;
  if v_next is null then
    update public.study_plan_items set status = 'completed' where id = v_session.study_plan_item_id;
    perform qari_private.refresh_forecast(v_session.child_id,
      (now() at time zone 'Asia/Karachi')::date, (now() at time zone 'Asia/Karachi')::date + 89);
  end if;
  return qari_private.lesson_session_payload(v_session);
end $$;
create function public.skip_lesson_item(p_session_id uuid, p_item_id text) returns jsonb
language sql security invoker set search_path = '' as $$
  select qari_private.skip_lesson_item(p_session_id, p_item_id)
$$;
revoke all on function qari_private.skip_lesson_item(uuid, text), public.skip_lesson_item(uuid, text) from public, anon;
grant execute on function qari_private.skip_lesson_item(uuid, text), public.skip_lesson_item(uuid, text) to authenticated;

-- The existing start, assessment preparation and completion functions below
-- retain their ownership, real-evidence, reward and forecast checks.

CREATE OR REPLACE FUNCTION qari_private.start_lesson_session(p_plan_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_parent uuid := auth.uid(); v_plan public.study_plan_items%rowtype;
  v_child public.children%rowtype; v_session public.lesson_sessions%rowtype;
  v_done text[]; v_queue text[]; v_skipped text[];
begin
  select * into v_plan from public.study_plan_items where id=p_plan_id and parent_id=v_parent;
  if not found then raise exception 'Lesson does not belong to this parent.' using errcode='42501'; end if;
  select * into v_child from public.children where id=v_plan.child_id and parent_id=v_parent and is_active for update;
  if not found then raise exception 'Learner is unavailable.' using errcode='42501'; end if;
  select * into v_session from public.lesson_sessions where study_plan_item_id=p_plan_id and parent_id=v_parent;
  if found and v_session.status='completed' and v_session.takhti_number <= 10 then return qari_private.lesson_session_payload(v_session); end if;
  select * into v_session from public.lesson_sessions
    where child_id=v_child.id and parent_id=v_parent and status <> 'completed' and takhti_number <= 10
    order by created_at,id limit 1 for update;
  if found then return qari_private.lesson_session_payload(v_session); end if;
  if v_plan.status in ('missed','skipped','completed') then raise exception 'Reschedule this lesson before starting it.'; end if;
  if exists(select 1 from public.takhti_completions where child_id=v_child.id
    and takhti_number=10 and evidence_source='assessment') then
    raise exception 'Curriculum completed. Open a completed lesson for revision.';
  end if;
  select coalesce(array_agg(distinct p.item_id), '{}') into v_done
  from public.qaida_item_progress p join public.pronunciation_results r on r.id=p.result_id
  where p.child_id=v_child.id and p.takhti_number=v_child.current_takhti
    and p.status='completed' and qari_private.is_assessment_provider(r.provider) and r.passed;
  select coalesce(array_agg(item_id), '{}') into v_skipped from public.learner_skipped_items
    where child_id=v_child.id and parent_id=v_parent and takhti_number=v_child.current_takhti;
  select coalesce(array_agg(id order by is_skipped,item_order), '{}') into v_queue from (
    select id,item_order,(id=any(v_skipped)) as is_skipped from public.qaida_practice_items
    where takhti_number=v_child.current_takhti and not(id=any(v_done))
    order by (id=any(v_skipped)),item_order limit qari_private.queue_size(v_child.learning_pace,v_plan.session_minutes)
  ) remaining;
  if cardinality(v_queue)=0 then raise exception 'No remaining practice items.'; end if;
  update public.study_plan_items set takhti_number=v_child.current_takhti where id=p_plan_id;
  update public.children set learning_started=true where id=v_child.id;
  insert into public.lesson_sessions(parent_id,child_id,study_plan_item_id,takhti_number,
    scheduled_date,scheduled_item_ids,completed_item_ids,current_item_id,status,started_at)
  values(v_parent,v_child.id,p_plan_id,v_child.current_takhti,v_plan.lesson_date,
    v_queue,v_done,v_queue[1],'in_progress',now()) returning * into v_session;
  return qari_private.lesson_session_payload(v_session);
end $function$;

CREATE OR REPLACE FUNCTION qari_private.prepare_recitation(p_attempt_id uuid, p_plan_id uuid, p_item_id text, p_purpose text DEFAULT 'lesson'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_session public.lesson_sessions%rowtype; v_item public.qaida_practice_items%rowtype;
  v_attempt public.recitation_attempts%rowtype; v_threshold integer; v_parent uuid:=auth.uid();
begin
  if p_purpose is null or p_purpose not in ('lesson','revision') then raise exception 'Invalid practice purpose.'; end if;
  select * into v_session from public.lesson_sessions where study_plan_item_id=p_plan_id and parent_id=v_parent;
  if not found then raise exception 'Start the lesson before recording.' using errcode='42501'; end if;
  perform 1 from public.children where id=v_session.child_id and parent_id=v_parent and is_active;
  if not found then raise exception 'Learner is unavailable.' using errcode='42501'; end if;
  -- Preserve the original purpose and identity across retries, even if a different
  -- device has already completed this item since the recording was created.
  select * into v_attempt from public.recitation_attempts where id=p_attempt_id and parent_id=v_parent
    and study_plan_item_id=p_plan_id and practice_item_id=p_item_id;
  if found then return to_jsonb(v_attempt); end if;
  if p_purpose='revision' then
    if not exists(select 1 from public.learner_revision_items where child_id=v_session.child_id and parent_id=v_parent
      and item_id=p_item_id and study_plan_item_id=p_plan_id) then
      raise exception 'This revision item is no longer available.' using errcode='42501';
    end if;
  elsif p_item_id is distinct from v_session.current_item_id then
    -- Older clients revisiting completed items are classified as revision too.
    if exists(select 1 from public.learner_skipped_items where child_id=v_session.child_id and parent_id=v_parent
      and item_id=p_item_id and study_plan_item_id=p_plan_id) then null;
    elsif exists(select 1 from public.learner_revision_items where child_id=v_session.child_id and parent_id=v_parent
      and item_id=p_item_id and study_plan_item_id=p_plan_id) then p_purpose:='revision';
    else raise exception 'This practice item is locked.' using errcode='42501'; end if;
  end if;
  select * into v_item from public.qaida_practice_items where id=p_item_id and takhti_number=v_session.takhti_number;
  if not found then raise exception 'Unknown practice item.'; end if;
  select mastery_threshold into v_threshold from public.children where id=v_session.child_id and parent_id=v_parent and is_active;
  if not found then raise exception 'Learner is unavailable.' using errcode='42501'; end if;
  insert into public.recitation_attempts(id,parent_id,child_id,study_plan_item_id,lesson_item_id,
    practice_item_id,expected_text,storage_path,status,mastery_threshold,practice_purpose)
  values(p_attempt_id,v_parent,v_session.child_id,p_plan_id,v_item.lesson_item_id,p_item_id,v_item.reference_text,
    v_parent::text||'/'||v_session.child_id::text||'/'||p_plan_id::text||'/'||p_attempt_id::text||'.wav','pending',v_threshold,p_purpose)
  on conflict(id) do nothing;
  select * into v_attempt from public.recitation_attempts where id=p_attempt_id and parent_id=v_parent
    and study_plan_item_id=p_plan_id and practice_item_id=p_item_id and practice_purpose=p_purpose;
  if not found then raise exception 'Attempt mismatch.' using errcode='42501'; end if;
  return to_jsonb(v_attempt);
end $function$;

CREATE OR REPLACE FUNCTION qari_private.complete_lesson_item(p_session_id uuid, p_item_id text, p_result_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_parent uuid:=auth.uid(); v_session public.lesson_sessions%rowtype;
  v_result public.pronunciation_results%rowtype;
  v_done text[]; v_next text; v_total integer; v_attempts integer; v_average numeric;
begin
  perform 1 from public.children where id=(select child_id from public.lesson_sessions where id=p_session_id and parent_id=v_parent)
    and parent_id=v_parent and is_active for update;
  if not found then raise exception 'Learner is unavailable.' using errcode='42501'; end if;
  select * into v_session from public.lesson_sessions where id=p_session_id and parent_id=v_parent for update;
  if not found or v_session.takhti_number > 10 then raise exception 'Session unavailable.' using errcode='42501'; end if;
  select * into v_result from public.pronunciation_results where id=p_result_id and parent_id=v_parent and child_id=v_session.child_id;
  if not found or not v_result.passed or not qari_private.is_assessment_provider(v_result.provider) then raise exception 'A real passing assessment is required.' using errcode='42501'; end if;
  perform 1 from public.recitation_attempts where id=v_result.attempt_id
    and study_plan_item_id=v_session.study_plan_item_id and practice_item_id=p_item_id and status='assessed' and practice_purpose='lesson';
  if not found then raise exception 'Assessment does not match this session item.' using errcode='42501'; end if;
  if exists(select 1 from public.qaida_item_progress where result_id=p_result_id and item_id=p_item_id and parent_id=v_parent) then return qari_private.lesson_session_payload(v_session); end if;
  if v_session.current_item_id is distinct from p_item_id and not exists(
    select 1 from public.learner_skipped_items where child_id=v_session.child_id and parent_id=v_parent
      and item_id=p_item_id and study_plan_item_id=v_session.study_plan_item_id
  ) then raise exception 'Complete the current item first.'; end if;
  insert into public.qaida_item_progress(parent_id,child_id,study_plan_item_id,takhti_number,item_id,status,pronunciation_score,attempts_count,completed_at,result_id)
  values(v_parent,v_session.child_id,v_session.study_plan_item_id,v_session.takhti_number,p_item_id,'completed',v_result.pronunciation_score,
    (select count(*) from public.recitation_attempts where study_plan_item_id=v_session.study_plan_item_id and practice_item_id=p_item_id and status='assessed'),now(),p_result_id)
  on conflict(study_plan_item_id,item_id,parent_id) do update set status='completed',result_id=excluded.result_id,
    pronunciation_score=excluded.pronunciation_score,attempts_count=excluded.attempts_count,completed_at=excluded.completed_at,skipped_at=null;
  select coalesce(array_agg(distinct p.item_id),'{}') into v_done from public.qaida_item_progress p
    join public.pronunciation_results r on r.id=p.result_id where p.child_id=v_session.child_id
    and p.takhti_number=v_session.takhti_number and p.status='completed' and r.passed and qari_private.is_assessment_provider(r.provider);
  update public.lesson_sessions set skipped_item_ids=array_remove(skipped_item_ids,p_item_id)
    where child_id=v_session.child_id and parent_id=v_parent and takhti_number=v_session.takhti_number
      and p_item_id=any(skipped_item_ids);
  v_session.skipped_item_ids:=array_remove(v_session.skipped_item_ids,p_item_id);
  select id into v_next from unnest(v_session.scheduled_item_ids) with ordinality as q(id,ord)
    where not(id=any(v_done)) and not(id=any(v_session.skipped_item_ids)) order by ord limit 1;
  update public.lesson_sessions set completed_item_ids=v_done,current_item_id=v_next,
    status=case when v_next is null then 'completed' else 'in_progress' end,
    completed_at=case when v_next is null then coalesce(completed_at,now()) else null end
    where id=p_session_id returning * into v_session;
  if v_next is null then update public.study_plan_items set status='completed' where id=v_session.study_plan_item_id; end if;
  -- Retrying an older skipped word may also clear the current word of a newer
  -- session on another device. Keep that queue consistent in this transaction.
  with next_items as (
    select s.id, (select id from unnest(s.scheduled_item_ids) with ordinality q(id,ord)
      where not(id=any(v_done)) and not(id=any(s.skipped_item_ids)) order by ord limit 1) as next_id
    from public.lesson_sessions s where s.child_id=v_session.child_id and s.parent_id=v_parent
      and s.takhti_number=v_session.takhti_number and s.id<>p_session_id and s.status='in_progress'
  ), changed as (
    update public.lesson_sessions s set completed_item_ids=v_done,current_item_id=n.next_id,
      status=case when n.next_id is null then 'completed' else 'in_progress' end,
      completed_at=case when n.next_id is null then coalesce(s.completed_at,now()) else null end
    from next_items n where s.id=n.id returning s.study_plan_item_id,s.status
  ) update public.study_plan_items p set status='completed' from changed s
    where p.id=s.study_plan_item_id and s.status='completed';

  select count(*) into v_total from public.qaida_practice_items where takhti_number=v_session.takhti_number;
  if v_total>0 and not exists(select 1 from public.qaida_practice_items where takhti_number=v_session.takhti_number and not(id=any(v_done))) then
    select count(*),avg(r.pronunciation_score) into v_attempts,v_average from public.pronunciation_results r
      join public.recitation_attempts a on a.id=r.attempt_id join public.qaida_practice_items c on c.id=a.practice_item_id
      where a.child_id=v_session.child_id and c.takhti_number=v_session.takhti_number and a.status='assessed' and qari_private.is_assessment_provider(r.provider);
    insert into public.takhti_completions(parent_id,child_id,study_plan_item_id,takhti_number,completed_items,total_items,total_attempts,average_score,evidence_source)
      values(v_parent,v_session.child_id,v_session.study_plan_item_id,v_session.takhti_number,v_total,v_total,v_attempts,v_average,'assessment')
      on conflict(study_plan_item_id,parent_id) do update set evidence_source='assessment',completed_items=excluded.completed_items,total_items=excluded.total_items,total_attempts=excluded.total_attempts,average_score=excluded.average_score;
    update public.children set current_takhti=least(10,current_takhti+1) where id=v_session.child_id and current_takhti=v_session.takhti_number;
  end if;
  if v_next is null then
    perform qari_private.refresh_forecast(v_session.child_id,(now() at time zone 'Asia/Karachi')::date,
      greatest((now() at time zone 'Asia/Karachi')::date,
        coalesce((select max(lesson_date) from public.study_plan_items where child_id=v_session.child_id),
          (now() at time zone 'Asia/Karachi')::date+89)));
  end if;
  return qari_private.lesson_session_payload(v_session) || jsonb_build_object('new_reward',
    (select jsonb_build_object('id',e.id,'stars',e.stars,'kind',e.kind) from public.learner_reward_events e
      join public.takhti_completions c on c.id=e.completion_id
      where c.study_plan_item_id=v_session.study_plan_item_id and e.child_id=v_session.child_id and e.kind='takhti_mastery'));
end $function$;

notify pgrst, 'reload schema';
commit;
