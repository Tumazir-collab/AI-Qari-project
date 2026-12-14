-- AI.QARI Learn/Practice navigation migration 20260905094833.
-- Already applied to the authorized hosted project by this task.
-- FALLBACK ONLY: run once on a target where this version has NOT been applied.
-- Requires the learning foundation and Module 8 migrations; do not rerun those bundles.
-- This file contains no credentials and does not reset family data.

begin;

alter table public.recitation_attempts add column practice_purpose text not null default 'lesson'
  check(practice_purpose in ('lesson','revision'));

-- One eligible original context per mastered item, with current ownership/evidence.
create view public.learner_revision_items with (security_invoker=true) as
select distinct on(p.child_id,p.item_id) p.parent_id,p.child_id,p.item_id,c.lesson_item_id,
  c.takhti_number,c.item_order,c.display_text,c.reference_text,p.study_plan_item_id,
  s.id as session_id,plan.routine_id,plan.lesson_date,plan.session_time,plan.session_minutes,
  plan.reminder_minutes_before,plan.status,p.completed_at
from public.qaida_item_progress p
join public.children ch on ch.id=p.child_id and ch.parent_id=p.parent_id and ch.is_active
join public.qaida_practice_items c on c.id=p.item_id and c.takhti_number=p.takhti_number
join public.pronunciation_results r on r.id=p.result_id and r.child_id=p.child_id and r.parent_id=p.parent_id
join public.recitation_attempts a on a.id=r.attempt_id and a.practice_item_id=p.item_id and a.study_plan_item_id=p.study_plan_item_id
join public.lesson_sessions s on s.study_plan_item_id=p.study_plan_item_id and s.child_id=p.child_id and s.parent_id=p.parent_id
join public.study_plan_items plan on plan.id=p.study_plan_item_id and plan.child_id=p.child_id and plan.parent_id=p.parent_id
where p.status='completed' and r.passed and r.provider='azure_speech' and a.status='assessed'
  and a.practice_purpose='lesson' and p.item_id=any(s.completed_item_ids)
order by p.child_id,p.item_id,p.completed_at desc,p.id desc;
grant select on public.learner_revision_items to authenticated;

create function public.learner_curriculum_summary(p_child_id uuid) returns jsonb
language sql security invoker set search_path='' as $$
  select jsonb_build_object('child_id',ch.id,'current_takhti',ch.current_takhti,
    'takhtis',(select jsonb_agg(jsonb_build_object('takhti_number',t.takhti_number,'total_items',t.total,
      'mastered_items',(select count(*) from public.learner_revision_items i where i.child_id=ch.id and i.takhti_number=t.takhti_number),
      'mastered',exists(select 1 from public.takhti_completions m where m.child_id=ch.id and m.parent_id=auth.uid()
        and m.takhti_number=t.takhti_number and m.evidence_source='assessment' and m.takhti_completed)) order by t.takhti_number)
      from (select takhti_number,count(*) as total from public.qaida_practice_items group by takhti_number) t))
  from public.children ch where ch.id=p_child_id and ch.parent_id=auth.uid() and ch.is_active
$$;
revoke all on function public.learner_curriculum_summary(uuid) from public,anon;
grant execute on function public.learner_curriculum_summary(uuid) to authenticated;

-- Replace the old arity rather than overload PostgREST RPC dispatch. The default
-- preserves compatibility with clients sending the original three arguments.
drop function public.prepare_recitation(uuid,uuid,text);
drop function qari_private.prepare_recitation(uuid,uuid,text);
create function qari_private.prepare_recitation(p_attempt_id uuid,p_plan_id uuid,p_item_id text,p_purpose text default 'lesson') returns jsonb
language plpgsql security definer set search_path='' as $$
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
    if exists(select 1 from public.learner_revision_items where child_id=v_session.child_id and parent_id=v_parent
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
end $$;
create function public.prepare_recitation(p_attempt_id uuid,p_plan_id uuid,p_item_id text,p_purpose text default 'lesson') returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.prepare_recitation(p_attempt_id,p_plan_id,p_item_id,p_purpose) $$;
revoke all on function public.prepare_recitation(uuid,uuid,text,text),qari_private.prepare_recitation(uuid,uuid,text,text) from public,anon;
grant execute on function public.prepare_recitation(uuid,uuid,text,text),qari_private.prepare_recitation(uuid,uuid,text,text) to authenticated;

create or replace view public.learner_attempt_history with (security_invoker=true) as
select a.id,a.parent_id,a.child_id,a.study_plan_item_id,a.practice_item_id,a.created_at,a.status,a.error_message,
  p.takhti_number,coalesce(c.display_text,a.expected_text) as display_text,
  r.id as result_id,r.provider,r.pronunciation_score,r.passed,r.feedback,r.weak_letters,a.practice_purpose
from public.recitation_attempts a join public.study_plan_items p on p.id=a.study_plan_item_id
left join public.qaida_practice_items c on c.id=a.practice_item_id
left join public.pronunciation_results r on r.attempt_id=a.id;

-- Completion replacement below preserves reward and forecast transactions.

create or replace function qari_private.complete_lesson_item(p_session_id uuid,p_item_id text,p_result_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_parent uuid:=auth.uid(); v_session public.lesson_sessions%rowtype;
  v_result public.pronunciation_results%rowtype;
  v_done text[]; v_next text; v_total integer; v_attempts integer; v_average numeric;
begin
  -- Match the lock order used by start/replanning.
  perform 1 from public.children where id=(select child_id from public.lesson_sessions where id=p_session_id and parent_id=v_parent) for update;
  select * into v_session from public.lesson_sessions where id=p_session_id and parent_id=v_parent for update;
  if not found then raise exception 'Session unavailable.' using errcode='42501'; end if;
  select * into v_result from public.pronunciation_results where id=p_result_id and parent_id=v_parent and child_id=v_session.child_id;
  if not found or not v_result.passed or v_result.provider<>'azure_speech' then raise exception 'A real passing assessment is required.' using errcode='42501'; end if;
  perform 1 from public.recitation_attempts where id=v_result.attempt_id
    and study_plan_item_id=v_session.study_plan_item_id and practice_item_id=p_item_id and status='assessed' and practice_purpose='lesson';
  if not found then raise exception 'Assessment does not match this session item.' using errcode='42501'; end if;
  if exists(select 1 from public.qaida_item_progress where result_id=p_result_id and item_id=p_item_id and parent_id=v_parent) then return to_jsonb(v_session); end if;
  if v_session.current_item_id is distinct from p_item_id then raise exception 'Complete the current item first.'; end if;
  insert into public.qaida_item_progress(parent_id,child_id,study_plan_item_id,takhti_number,item_id,status,pronunciation_score,attempts_count,completed_at,result_id)
  values(v_parent,v_session.child_id,v_session.study_plan_item_id,v_session.takhti_number,p_item_id,'completed',v_result.pronunciation_score,
    (select count(*) from public.recitation_attempts where study_plan_item_id=v_session.study_plan_item_id and practice_item_id=p_item_id and status='assessed'),now(),p_result_id)
  on conflict(study_plan_item_id,item_id,parent_id) do update set status='completed',result_id=excluded.result_id,
    pronunciation_score=excluded.pronunciation_score,attempts_count=excluded.attempts_count,completed_at=excluded.completed_at;
  select coalesce(array_agg(distinct p.item_id),'{}') into v_done from public.qaida_item_progress p
    join public.pronunciation_results r on r.id=p.result_id where p.child_id=v_session.child_id
    and p.takhti_number=v_session.takhti_number and p.status='completed' and r.passed and r.provider='azure_speech';
  select id into v_next from unnest(v_session.scheduled_item_ids) with ordinality as q(id,ord)
    where not(id=any(v_done)) order by ord limit 1;
  update public.lesson_sessions set completed_item_ids=v_done,current_item_id=v_next,
    status=case when v_next is null then 'completed' else 'in_progress' end,
    completed_at=case when v_next is null then coalesce(completed_at,now()) else null end
    where id=p_session_id returning * into v_session;
  if v_next is null then
    update public.study_plan_items set status='completed' where id=v_session.study_plan_item_id;
  end if;
  select count(*) into v_total from public.qaida_practice_items where takhti_number=v_session.takhti_number;
  if v_total>0 and not exists(select 1 from public.qaida_practice_items where takhti_number=v_session.takhti_number and not(id=any(v_done))) then
    select count(*),avg(r.pronunciation_score) into v_attempts,v_average from public.pronunciation_results r
      join public.recitation_attempts a on a.id=r.attempt_id join public.qaida_practice_items c on c.id=a.practice_item_id
      where a.child_id=v_session.child_id and c.takhti_number=v_session.takhti_number and a.status='assessed' and r.provider='azure_speech';
    insert into public.takhti_completions(parent_id,child_id,study_plan_item_id,takhti_number,completed_items,total_items,total_attempts,average_score,evidence_source)
      values(v_parent,v_session.child_id,v_session.study_plan_item_id,v_session.takhti_number,v_total,v_total,v_attempts,v_average,'assessment')
      on conflict(study_plan_item_id,parent_id) do update set evidence_source='assessment',completed_items=excluded.completed_items,total_items=excluded.total_items,total_attempts=excluded.total_attempts,average_score=excluded.average_score;
    update public.children set current_takhti=least(12,current_takhti+1) where id=v_session.child_id and current_takhti=v_session.takhti_number;
  end if;
  if v_next is null then
    perform qari_private.refresh_forecast(v_session.child_id,(now() at time zone 'Asia/Karachi')::date,
      greatest((now() at time zone 'Asia/Karachi')::date,
        coalesce((select max(lesson_date) from public.study_plan_items where child_id=v_session.child_id),
          (now() at time zone 'Asia/Karachi')::date+89)));
  end if;
  return to_jsonb(v_session) || jsonb_build_object('new_reward',
    (select jsonb_build_object('id',e.id,'stars',e.stars,'kind',e.kind) from public.learner_reward_events e
      join public.takhti_completions c on c.id=e.completion_id
      where c.study_plan_item_id=v_session.study_plan_item_id and e.child_id=v_session.child_id and e.kind='takhti_mastery'));
end $$;

create or replace function public.learner_dashboard_summary(p_child_id uuid,p_today date)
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
  || jsonb_build_object('curriculum_completed',exists(select 1 from public.takhti_completions where child_id=p_child_id and parent_id=auth.uid() and takhti_number=12 and takhti_completed and evidence_source='assessment'))
$$;

notify pgrst,'reload schema';
commit;
