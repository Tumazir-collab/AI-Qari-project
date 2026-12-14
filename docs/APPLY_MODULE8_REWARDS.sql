-- AI.QARI Module 8: NEW incremental rewards/streaks migration.
-- Run ONCE in the existing AI.QARI Supabase project's SQL Editor as postgres.
-- Requires the previously applied reliable-learning SQL. Do NOT rerun that bundle.
-- Existing activity receives no backfilled rewards. No account/history reset is performed.
-- Existing assess-recitation code already forwards the extended finalization response:
-- if the prior version (index.ts + assessment.ts) is deployed, no new Edge deploy is needed.
-- Then install the matching Flutter build. SQL Editor does not record CLI migration history;
-- reconcile version 20260905090341 as applied before a later CLI db push.

begin;

-- Incremental Module 8 migration. No historical activity is backfilled.
create table qari_private.reward_activation (
  singleton boolean primary key default true check(singleton),
  activated_at timestamptz not null default now()
);
insert into qari_private.reward_activation(singleton) values(true);
revoke all on qari_private.reward_activation from public,anon,authenticated;

create table public.learner_reward_events (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null,
  child_id uuid not null,
  kind text not null check(kind in ('daily_effort','takhti_mastery')),
  stars integer not null,
  reward_date date not null,
  created_at timestamptz not null default now(),
  result_id uuid references public.pronunciation_results(id),
  completion_id uuid references public.takhti_completions(id),
  takhti_number integer check(takhti_number between 1 and 12),
  foreign key(child_id,parent_id) references public.children(id,parent_id) on delete cascade,
  check((kind='daily_effort' and stars=1 and result_id is not null and completion_id is null and takhti_number is null)
    or (kind='takhti_mastery' and stars=5 and completion_id is not null and result_id is null and takhti_number is not null))
);
create unique index reward_daily_once on public.learner_reward_events(child_id,reward_date) where kind='daily_effort';
create unique index reward_takhti_once on public.learner_reward_events(child_id,takhti_number) where kind='takhti_mastery';
create index reward_parent_child on public.learner_reward_events(parent_id,child_id,reward_date);

create table public.learner_reward_routines (
  child_id uuid not null,
  parent_id uuid not null,
  effective_from date not null,
  study_days integer[] not null check(study_days <@ array[1,2,3,4,5,6,7]),
  is_active boolean not null,
  primary key(child_id,effective_from),
  foreign key(child_id,parent_id) references public.children(id,parent_id) on delete cascade
);
alter table public.learner_reward_events enable row level security;
alter table public.learner_reward_routines enable row level security;
create policy "Parent reads learner rewards" on public.learner_reward_events for select to authenticated using(parent_id=(select auth.uid()));
create policy "Parent reads reward routines" on public.learner_reward_routines for select to authenticated using(parent_id=(select auth.uid()));
revoke all on public.learner_reward_events,public.learner_reward_routines from public,anon,authenticated;
grant select on public.learner_reward_events,public.learner_reward_routines to authenticated;
grant all on public.learner_reward_events,public.learner_reward_routines to service_role;

insert into public.learner_reward_routines(child_id,parent_id,effective_from,study_days,is_active)
select child_id,parent_id,(now() at time zone 'Asia/Karachi')::date,study_days,is_active
from public.child_study_routines;

create function qari_private.snapshot_reward_routine() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if TG_OP='UPDATE' and new.study_days is not distinct from old.study_days and new.is_active is not distinct from old.is_active then return new; end if;
  if TG_OP='DELETE' then
    -- A child/account deletion should not recreate rows after its cascade.
    if exists(select 1 from public.children where id=old.child_id) then
      insert into public.learner_reward_routines(child_id,parent_id,effective_from,study_days,is_active)
      values(old.child_id,old.parent_id,(now() at time zone 'Asia/Karachi')::date+1,'{}',false)
      on conflict(child_id,effective_from) do update set study_days=excluded.study_days,is_active=false;
    end if;
    return old;
  end if;
  insert into public.learner_reward_routines(child_id,parent_id,effective_from,study_days,is_active)
  values(new.child_id,new.parent_id,(now() at time zone 'Asia/Karachi')::date+1,new.study_days,new.is_active)
  on conflict(child_id,effective_from) do update set study_days=excluded.study_days,is_active=excluded.is_active;
  return new;
end $$;
create trigger reward_routine_snapshot after insert or update or delete on public.child_study_routines
for each row execute function qari_private.snapshot_reward_routine();

create function qari_private.award_daily_effort() returns trigger
language plpgsql security definer set search_path='' as $$
declare v_result public.pronunciation_results%rowtype;
begin
  if new.status<>'assessed' or old.status='assessed' or new.assessed_at is null
    or new.assessed_at<(select activated_at from qari_private.reward_activation) then return new; end if;
  select * into v_result from public.pronunciation_results where attempt_id=new.id
    and child_id=new.child_id and parent_id=new.parent_id and provider='azure_speech';
  if not found then return new; end if;
  insert into public.learner_reward_events(parent_id,child_id,kind,stars,reward_date,result_id)
  values(new.parent_id,new.child_id,'daily_effort',1,(new.assessed_at at time zone 'Asia/Karachi')::date,v_result.id)
  on conflict do nothing;
  return new;
end $$;
create trigger reward_assessed_effort after update of status on public.recitation_attempts
for each row execute function qari_private.award_daily_effort();

create function qari_private.award_takhti_mastery() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if new.evidence_source<>'assessment' or not new.takhti_completed
    or new.created_at<(select activated_at from qari_private.reward_activation) then return new; end if;
  if TG_OP='UPDATE' and old.evidence_source='assessment' and old.takhti_completed then return new; end if;
  insert into public.learner_reward_events(parent_id,child_id,kind,stars,reward_date,completion_id,takhti_number)
  values(new.parent_id,new.child_id,'takhti_mastery',5,(new.completed_at at time zone 'Asia/Karachi')::date,new.id,new.takhti_number)
  on conflict do nothing;
  return new;
end $$;
create trigger reward_verified_mastery after insert or update on public.takhti_completions
for each row execute function qari_private.award_takhti_mastery();

-- Deterministic date argument for SQL tests; production RPC always supplies server today.
create function qari_private.reward_streak(p_child_id uuid,p_today date) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare d record; v_current integer:=0; v_best integer:=0; v_first date;
  v_active boolean:=false; v_days integer[]:=array[]::integer[]; v_today_status text:='no_routine';
begin
  select min(effective_from) into v_first from public.learner_reward_routines where child_id=p_child_id and parent_id=auth.uid();
  if v_first is not null then
    for d in
      select day::date as day, exists(select 1 from public.learner_reward_events e
        where e.child_id=p_child_id and e.parent_id=auth.uid() and e.kind='daily_effort' and e.reward_date=day::date) as practiced
      from generate_series(v_first::timestamp,p_today::timestamp,interval '1 day') day
      cross join lateral (select study_days,is_active from public.learner_reward_routines r
        where r.child_id=p_child_id and r.parent_id=auth.uid() and r.effective_from<=day::date
        order by effective_from desc limit 1) routine
      where routine.is_active and extract(isodow from day)::integer=any(routine.study_days)
      order by day
    loop
      if d.practiced then v_current:=v_current+1; v_best:=greatest(v_best,v_current);
      elsif d.day<p_today then v_current:=0; end if;
    end loop;
  end if;
  select is_active,study_days into v_active,v_days from public.learner_reward_routines
    where child_id=p_child_id and parent_id=auth.uid() and effective_from<=p_today order by effective_from desc limit 1;
  if coalesce(v_active,false) then
    v_today_status:=case when not(extract(isodow from p_today)::integer=any(v_days)) then 'day_off'
      when exists(select 1 from public.learner_reward_events where child_id=p_child_id and parent_id=auth.uid() and kind='daily_effort' and reward_date=p_today) then 'practiced'
      else 'pending' end;
  elsif exists(select 1 from public.learner_reward_routines where child_id=p_child_id and parent_id=auth.uid() and effective_from>p_today and is_active) then
    v_today_status:='starts_tomorrow';
  end if;
  return jsonb_build_object('current_streak',v_current,'best_streak',v_best,'has_active_routine',coalesce(v_active,false),'today_status',v_today_status);
end $$;
create function public.learner_rewards_summary(p_child_id uuid) returns jsonb
language sql security invoker set search_path='' as $$
  select qari_private.reward_streak(p_child_id,(now() at time zone 'Asia/Karachi')::date) ||
    jsonb_build_object('total_stars',coalesce(sum(stars),0),
      'today_effort_earned',coalesce(bool_or(kind='daily_effort' and reward_date=(now() at time zone 'Asia/Karachi')::date),false),
      'first_step',coalesce(bool_or(kind='daily_effort'),false),
      'mastered_takhtis',coalesce(jsonb_agg(takhti_number order by takhti_number) filter(where kind='takhti_mastery'),'[]'::jsonb))
  from public.learner_reward_events where child_id=p_child_id and parent_id=auth.uid()
$$;
revoke all on function qari_private.reward_streak(uuid,date),public.learner_rewards_summary(uuid) from public,anon;
grant execute on function qari_private.reward_streak(uuid,date),public.learner_rewards_summary(uuid) to authenticated;
revoke all on function qari_private.award_daily_effort(),qari_private.award_takhti_mastery(),qari_private.snapshot_reward_routine() from public,anon,authenticated;

-- Function replacements appended below preserve the previous wire fields and add
-- new_reward only on the call that first earns it. Saved-result recovery is static.

create or replace function public.finalize_recitation(p_attempt_id uuid,p_token uuid,p_assessment jsonb,p_letters jsonb) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare v_attempt public.recitation_attempts%rowtype; v_result public.pronunciation_results%rowtype;
begin
  select * into v_attempt from public.recitation_attempts where id=p_attempt_id
    and processing_token=p_token and status='submitted' for update;
  if not found then raise exception 'Assessment processing lease no longer belongs to this request.'; end if;
  insert into public.pronunciation_results(attempt_id,parent_id,child_id,accuracy_score,fluency_score,
    completeness_score,pronunciation_score,passed,weak_letters,makharij_hints,feedback,provider,provider_payload)
  values(v_attempt.id,v_attempt.parent_id,v_attempt.child_id,
    (p_assessment->>'accuracy')::numeric,(p_assessment->>'fluency')::numeric,
    (p_assessment->>'completeness')::numeric,(p_assessment->>'pronunciation')::numeric,
    p_assessment->>'provider'='azure_speech' and (p_assessment->>'pronunciation')::numeric>=v_attempt.mastery_threshold,
    array(select jsonb_array_elements_text(p_assessment->'weak_letters')),
    array(select jsonb_array_elements_text(p_assessment->'makharij_hints')),
    p_assessment->>'feedback',p_assessment->>'provider',p_assessment->'raw')
  returning * into v_result;
  insert into public.pronunciation_letter_results(result_id,parent_id,child_id,letter,makharij_category,letter_score,detail_source,hint,needs_practice)
  select v_result.id,v_attempt.parent_id,v_attempt.child_id,x.letter,x.makharij_category,null,'rule_mapped',x.hint,true
  from jsonb_to_recordset(p_letters) as x(letter text,makharij_category text,hint text);
  update public.recitation_attempts set status='assessed',assessed_at=now(),processing_token=null,processing_until=null,error_message=null where id=p_attempt_id;
  return to_jsonb(v_result) || jsonb_build_object('new_reward',
    (select jsonb_build_object('id',id,'stars',stars,'kind',kind) from public.learner_reward_events
      where result_id=v_result.id and kind='daily_effort'));
end $$;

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
    and study_plan_item_id=v_session.study_plan_item_id and practice_item_id=p_item_id and status='assessed';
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

commit;
