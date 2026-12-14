-- Existing records are retained. Null evidence/timing denotes legacy history.
create schema if not exists qari_private;
revoke all on schema qari_private from public;
grant usage on schema qari_private to authenticated, service_role;

create table public.qaida_practice_items (
  id text primary key,
  lesson_item_id text not null,
  takhti_number integer not null check (takhti_number between 1 and 12),
  item_order integer not null,
  display_text text not null,
  reference_text text not null,
  unique(takhti_number, item_order)
);
alter table public.qaida_practice_items enable row level security;
create policy "Authenticated catalog read" on public.qaida_practice_items
  for select to authenticated using (true);
grant select on public.qaida_practice_items to authenticated;
grant all on public.qaida_practice_items to service_role;

alter table public.children add column learning_started boolean not null default false;
update public.children c set learning_started = true where
  exists(select 1 from public.lesson_sessions s where s.child_id=c.id)
  or exists(select 1 from public.recitation_attempts a where a.child_id=c.id);
alter table public.lesson_sessions add column started_at timestamptz,
  add column completed_at timestamptz;
alter table public.recitation_attempts
  add column practice_item_id text references public.qaida_practice_items(id),
  add column mastery_threshold integer check (mastery_threshold between 60 and 100),
  add column processing_token uuid,
  add column processing_until timestamptz;
alter table public.qaida_item_progress add column result_id uuid references public.pronunciation_results(id);
alter table public.takhti_completions add column evidence_source text not null default 'legacy'
  check (evidence_source in ('legacy', 'assessment'));
create index on public.recitation_attempts(parent_id,child_id,practice_item_id,created_at desc);
create index on public.qaida_item_progress(child_id,takhti_number) where result_id is not null;

revoke insert, update, delete on public.lesson_sessions, public.qaida_item_progress,
  public.takhti_completions, public.recitation_attempts from authenticated, anon;
revoke execute on function public.record_lesson_item_result(uuid,text,numeric,boolean,integer,integer,numeric,text[])
  from public, anon, authenticated;

create function qari_private.guard_child_progress() returns trigger language plpgsql
set search_path = '' as $$
begin
  if current_user in ('authenticated','anon') then
    if TG_OP = 'INSERT' and new.learning_started then
      raise exception 'Learning state is managed by the lesson service.';
    elsif TG_OP = 'UPDATE' and (new.learning_started is distinct from old.learning_started
      or (old.learning_started and new.current_takhti is distinct from old.current_takhti)) then
      raise exception 'Finish the current Takhti before advancing.';
    end if;
  end if;
  return new;
end $$;
create trigger children_guard_progress before insert or update on public.children
  for each row execute function qari_private.guard_child_progress();

-- Apply the same queue-size policy as LessonSession.queueSizeFor.
create function qari_private.queue_size(p_pace text, p_minutes integer) returns integer
language sql immutable set search_path = '' as $$
  select (case p_pace when 'relaxed' then 1 when 'accelerated' then 3 else 2 end)
    + case when p_minutes >= 45 then 1 else 0 end
$$;

create function qari_private.start_lesson_session(p_plan_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_parent uuid := auth.uid(); v_plan public.study_plan_items%rowtype;
  v_child public.children%rowtype; v_session public.lesson_sessions%rowtype;
  v_done text[]; v_queue text[];
begin
  select * into v_plan from public.study_plan_items where id=p_plan_id and parent_id=v_parent;
  if not found then raise exception 'Lesson does not belong to this parent.' using errcode='42501'; end if;
  select * into v_child from public.children where id=v_plan.child_id and parent_id=v_parent and is_active for update;
  if not found then raise exception 'Learner is unavailable.' using errcode='42501'; end if;

  -- Opening an existing completed lesson is revision, never another advancing session.
  select * into v_session from public.lesson_sessions where study_plan_item_id=p_plan_id and parent_id=v_parent;
  if found and v_session.status='completed' then return to_jsonb(v_session); end if;
  select * into v_session from public.lesson_sessions
    where child_id=v_child.id and parent_id=v_parent and status <> 'completed'
    order by created_at,id limit 1 for update;
  if found then return to_jsonb(v_session); end if;
  if v_plan.status in ('missed','skipped','completed') then
    raise exception 'Reschedule this lesson before starting it.';
  end if;
  if exists(select 1 from public.takhti_completions where child_id=v_child.id
    and takhti_number=12 and evidence_source='assessment') then raise exception 'Curriculum completed. Open a completed lesson for revision.'; end if;

  select coalesce(array_agg(distinct p.item_id), '{}') into v_done
  from public.qaida_item_progress p join public.pronunciation_results r on r.id=p.result_id
  where p.child_id=v_child.id and p.takhti_number=v_child.current_takhti
    and p.status='completed' and r.provider='azure_speech' and r.passed;
  select coalesce(array_agg(id order by item_order), '{}') into v_queue from (
    select id,item_order from public.qaida_practice_items
    where takhti_number=v_child.current_takhti and not(id=any(v_done))
    order by item_order limit qari_private.queue_size(v_child.learning_pace,v_plan.session_minutes)
  ) remaining;
  if cardinality(v_queue)=0 then raise exception 'No remaining practice items.'; end if;
  update public.study_plan_items set takhti_number=v_child.current_takhti where id=p_plan_id;
  update public.children set learning_started=true where id=v_child.id;
  insert into public.lesson_sessions(parent_id,child_id,study_plan_item_id,takhti_number,
    scheduled_date,scheduled_item_ids,completed_item_ids,current_item_id,status,started_at)
  values(v_parent,v_child.id,p_plan_id,v_child.current_takhti,v_plan.lesson_date,
    v_queue,v_done,v_queue[1],'in_progress',now()) returning * into v_session;
  return to_jsonb(v_session);
end $$;
create function public.start_lesson_session(p_plan_id uuid) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.start_lesson_session(p_plan_id) $$;

create function qari_private.prepare_recitation(p_attempt_id uuid,p_plan_id uuid,p_item_id text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_session public.lesson_sessions%rowtype; v_item public.qaida_practice_items%rowtype;
  v_attempt public.recitation_attempts%rowtype; v_threshold integer; v_parent uuid:=auth.uid();
begin
  select * into v_session from public.lesson_sessions where study_plan_item_id=p_plan_id and parent_id=v_parent;
  if not found then raise exception 'Start the lesson before recording.' using errcode='42501'; end if;
  if p_item_id is distinct from v_session.current_item_id and not(p_item_id=any(v_session.completed_item_ids)) then
    raise exception 'This practice item is locked.' using errcode='42501'; end if;
  select * into v_item from public.qaida_practice_items where id=p_item_id and takhti_number=v_session.takhti_number;
  if not found then raise exception 'Unknown practice item.'; end if;
  select mastery_threshold into v_threshold from public.children where id=v_session.child_id;
  insert into public.recitation_attempts(id,parent_id,child_id,study_plan_item_id,lesson_item_id,
    practice_item_id,expected_text,storage_path,status,mastery_threshold)
  values(p_attempt_id,v_parent,v_session.child_id,p_plan_id,v_item.lesson_item_id,p_item_id,v_item.reference_text,
    v_parent::text||'/'||v_session.child_id::text||'/'||p_plan_id::text||'/'||p_attempt_id::text||'.wav','pending',v_threshold)
  on conflict(id) do nothing;
  select * into v_attempt from public.recitation_attempts where id=p_attempt_id and parent_id=v_parent
    and study_plan_item_id=p_plan_id and practice_item_id=p_item_id;
  if not found then raise exception 'Attempt mismatch.' using errcode='42501'; end if;
  return to_jsonb(v_attempt);
end $$;
create function public.prepare_recitation(p_attempt_id uuid,p_plan_id uuid,p_item_id text) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.prepare_recitation(p_attempt_id,p_plan_id,p_item_id) $$;

create function qari_private.mark_recitation_uploaded(p_attempt_id uuid) returns void
language plpgsql security definer set search_path='' as $$
begin
  update public.recitation_attempts a set status='uploaded',error_message=null
  where a.id=p_attempt_id and a.parent_id=auth.uid() and a.status in ('pending','failed')
    and exists(select 1 from storage.objects o where o.bucket_id='recitation-recordings' and o.name=a.storage_path);
end $$;
create function public.mark_recitation_uploaded(p_attempt_id uuid) returns void
language sql security invoker set search_path='' as $$ select qari_private.mark_recitation_uploaded(p_attempt_id) $$;

-- Service-role only processing lease. The token fences late responses after expiry.
create function public.claim_recitation(p_attempt_id uuid,p_parent_id uuid,p_token uuid) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare v_attempt public.recitation_attempts%rowtype; v_result jsonb;
begin
  select * into v_attempt from public.recitation_attempts where id=p_attempt_id and parent_id=p_parent_id for update;
  if not found or v_attempt.practice_item_id is null then raise exception 'Attempt unavailable.'; end if;
  select to_jsonb(r) into v_result from public.pronunciation_results r where r.attempt_id=p_attempt_id;
  if v_attempt.status='assessed' and v_result is not null then return jsonb_build_object('result',v_result); end if;
  if v_attempt.status='submitted' and v_attempt.processing_until>now() then return jsonb_build_object('in_progress',true); end if;
  if v_attempt.status not in ('uploaded','failed','submitted') then raise exception 'Upload recording first.'; end if;
  update public.recitation_attempts set status='submitted',submitted_at=now(),
    processing_token=p_token,processing_until=now()+interval '2 minutes',error_message=null
    where id=p_attempt_id returning * into v_attempt;
  return jsonb_build_object('attempt',to_jsonb(v_attempt));
end $$;

create function public.finalize_recitation(p_attempt_id uuid,p_token uuid,p_assessment jsonb,p_letters jsonb) returns jsonb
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
  return to_jsonb(v_result);
end $$;

create function qari_private.complete_lesson_item(p_session_id uuid,p_item_id text,p_result_id uuid) returns jsonb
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
  return to_jsonb(v_session);
end $$;
create function public.complete_lesson_item(p_session_id uuid,p_item_id text,p_result_id uuid) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.complete_lesson_item(p_session_id,p_item_id,p_result_id) $$;

revoke all on all functions in schema qari_private from public, anon;
grant execute on function qari_private.start_lesson_session(uuid), qari_private.prepare_recitation(uuid,uuid,text),
  qari_private.mark_recitation_uploaded(uuid),qari_private.complete_lesson_item(uuid,text,uuid) to authenticated;
revoke all on function public.start_lesson_session(uuid),public.prepare_recitation(uuid,uuid,text),
  public.mark_recitation_uploaded(uuid),public.complete_lesson_item(uuid,text,uuid) from public,anon;
grant execute on function public.start_lesson_session(uuid),public.prepare_recitation(uuid,uuid,text),
  public.mark_recitation_uploaded(uuid),public.complete_lesson_item(uuid,text,uuid) to authenticated;
revoke all on function public.claim_recitation(uuid,uuid,uuid),public.finalize_recitation(uuid,uuid,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.claim_recitation(uuid,uuid,uuid),public.finalize_recitation(uuid,uuid,jsonb,jsonb) to service_role;
