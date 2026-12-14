-- AI.QARI: reliable learning and parent history
-- Run ONCE in the existing AI.QARI project's Supabase SQL Editor as postgres.
-- Requires the existing schema/migrations through 20260828063432.
-- This file contains all three new migrations. Do not also run them separately.
-- BEGIN/COMMIT makes the update atomic: an error rolls back this execution.
-- After success, deploy the updated assess-recitation Edge Function together
-- with assessment.ts, then use the matching app version. Old app versions
-- cannot use the revoked client-score completion RPC.
-- Manual SQL Editor execution does not update Supabase CLI migration history.
-- Before a future CLI db push, reconcile these three versions as applied.

begin;

-- SOURCE: 20260905074831_reliable_learning_foundation.sql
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

-- SOURCE: 20260905075154_seed_practice_catalog.sql
-- Generated from the existing Dart catalog. Do not edit words here.
insert into public.qaida_practice_items (id, lesson_item_id, takhti_number, item_order, display_text, reference_text) values
('takhti-1-alif-0', 'takhti-1-alif', 1, 0, 'ا', 'أَلِف'),
('takhti-1-baa-0', 'takhti-1-baa', 1, 1, 'ب', 'بَاء'),
('takhti-1-taa-0', 'takhti-1-taa', 1, 2, 'ت', 'تَاء'),
('takhti-1-thaa-0', 'takhti-1-thaa', 1, 3, 'ث', 'ثَاء'),
('takhti-1-jeem-0', 'takhti-1-jeem', 1, 4, 'ج', 'جِيم'),
('takhti-1-haa-0', 'takhti-1-haa', 1, 5, 'ح', 'حَاء'),
('takhti-1-khaa-0', 'takhti-1-khaa', 1, 6, 'خ', 'خَاء'),
('takhti-1-daal-0', 'takhti-1-daal', 1, 7, 'د', 'دَال'),
('takhti-1-dhaal-0', 'takhti-1-dhaal', 1, 8, 'ذ', 'ذَال'),
('takhti-1-raa-0', 'takhti-1-raa', 1, 9, 'ر', 'رَاء'),
('takhti-1-zaa-0', 'takhti-1-zaa', 1, 10, 'ز', 'زَاي'),
('takhti-1-seen-0', 'takhti-1-seen', 1, 11, 'س', 'سِين'),
('takhti-1-sheen-0', 'takhti-1-sheen', 1, 12, 'ش', 'شِين'),
('takhti-1-saad-0', 'takhti-1-saad', 1, 13, 'ص', 'صَاد'),
('takhti-1-daad-0', 'takhti-1-daad', 1, 14, 'ض', 'ضَاد'),
('takhti-1-taa_emphatic-0', 'takhti-1-taa_emphatic', 1, 15, 'ط', 'طَاء'),
('takhti-1-zaa_emphatic-0', 'takhti-1-zaa_emphatic', 1, 16, 'ظ', 'ظَاء'),
('takhti-1-ain-0', 'takhti-1-ain', 1, 17, 'ع', 'عَيْن'),
('takhti-1-ghain-0', 'takhti-1-ghain', 1, 18, 'غ', 'غَيْن'),
('takhti-1-faa-0', 'takhti-1-faa', 1, 19, 'ف', 'فَاء'),
('takhti-1-qaaf-0', 'takhti-1-qaaf', 1, 20, 'ق', 'قَاف'),
('takhti-1-kaaf-0', 'takhti-1-kaaf', 1, 21, 'ك', 'كَاف'),
('takhti-1-laam-0', 'takhti-1-laam', 1, 22, 'ل', 'لَام'),
('takhti-1-meem-0', 'takhti-1-meem', 1, 23, 'م', 'مِيم'),
('takhti-1-noon-0', 'takhti-1-noon', 1, 24, 'ن', 'نُون'),
('takhti-1-waaw-0', 'takhti-1-waaw', 1, 25, 'و', 'وَاو'),
('takhti-1-haa_final-0', 'takhti-1-haa_final', 1, 26, 'ه', 'هَاء'),
('takhti-1-hamza-0', 'takhti-1-hamza', 1, 27, 'ء', 'هَمْزَة'),
('takhti-1-yaa-0', 'takhti-1-yaa', 1, 28, 'ي', 'يَاء'),
('takhti-1-bari_yaa-0', 'takhti-1-bari_yaa', 1, 29, 'ے', 'ے'),
('takhti_2/takhti2_page_1/r01_c01-0', 'takhti_2/takhti2_page_1/r01_c01', 2, 0, 'ا', 'أَلِف'),
('takhti_2/takhti2_page_1/r01_c02-0', 'takhti_2/takhti2_page_1/r01_c02', 2, 1, 'لا', 'لا'),
('takhti_2/takhti2_page_1/r01_c03-0', 'takhti_2/takhti2_page_1/r01_c03', 2, 2, 'لا', 'لا'),
('takhti_2/takhti2_page_1/r01_c04-0', 'takhti_2/takhti2_page_1/r01_c04', 2, 3, 'با', 'با'),
('takhti_2/takhti2_page_1/r01_c05-0', 'takhti_2/takhti2_page_1/r01_c05', 2, 4, 'لا', 'لا'),
('takhti_2/takhti2_page_1/r02_c01-0', 'takhti_2/takhti2_page_1/r02_c01', 2, 5, 'ل', 'لَام'),
('takhti_2/takhti2_page_1/r02_c02-0', 'takhti_2/takhti2_page_1/r02_c02', 2, 6, 'لا', 'لا'),
('takhti_2/takhti2_page_1/r02_c03-0', 'takhti_2/takhti2_page_1/r02_c03', 2, 7, 'جا', 'جا'),
('takhti_2/takhti2_page_1/r02_c04-0', 'takhti_2/takhti2_page_1/r02_c04', 2, 8, 'لا', 'لا'),
('takhti_2/takhti2_page_1/r02_c05-0', 'takhti_2/takhti2_page_1/r02_c05', 2, 9, 'بلب', 'بلب'),
('takhti_2/takhti2_page_1/r03_c01-0', 'takhti_2/takhti2_page_1/r03_c01', 2, 10, 'ك', 'كَاف'),
('takhti_2/takhti2_page_1/r03_c02-0', 'takhti_2/takhti2_page_1/r03_c02', 2, 11, 'لك', 'لك'),
('takhti_2/takhti2_page_1/r03_c03-0', 'takhti_2/takhti2_page_1/r03_c03', 2, 12, 'كب', 'كب'),
('takhti_2/takhti2_page_1/r03_c04-0', 'takhti_2/takhti2_page_1/r03_c04', 2, 13, 'لب', 'لب'),
('takhti_2/takhti2_page_1/r03_c05-0', 'takhti_2/takhti2_page_1/r03_c05', 2, 14, 'كا', 'كا'),
('takhti_2/takhti2_page_1/r04_c01-0', 'takhti_2/takhti2_page_1/r04_c01', 2, 15, 'كا', 'كا'),
('takhti_2/takhti2_page_1/r04_c02-0', 'takhti_2/takhti2_page_1/r04_c02', 2, 16, 'بكت', 'بكت'),
('takhti_2/takhti2_page_1/r04_c03-0', 'takhti_2/takhti2_page_1/r04_c03', 2, 17, 'ثلث', 'ثلث'),
('takhti_2/takhti2_page_1/r04_c04-0', 'takhti_2/takhti2_page_1/r04_c04', 2, 18, 'ب', 'بَاء'),
('takhti_2/takhti2_page_1/r04_c05-0', 'takhti_2/takhti2_page_1/r04_c05', 2, 19, 'ت', 'تَاء'),
('takhti_2/takhti2_page_1/r05_c01-0', 'takhti_2/takhti2_page_1/r05_c01', 2, 20, 'ث', 'ثَاء'),
('takhti_2/takhti2_page_1/r05_c02-0', 'takhti_2/takhti2_page_1/r05_c02', 2, 21, 'ن', 'نُون'),
('takhti_2/takhti2_page_1/r05_c03-0', 'takhti_2/takhti2_page_1/r05_c03', 2, 22, 'ی', 'ی'),
('takhti_2/takhti2_page_1/r05_c04-0', 'takhti_2/takhti2_page_1/r05_c04', 2, 23, 'با', 'با'),
('takhti_2/takhti2_page_1/r05_c05-0', 'takhti_2/takhti2_page_1/r05_c05', 2, 24, 'نا', 'نا'),
('takhti_2/takhti2_page_1/r06_c01-0', 'takhti_2/takhti2_page_1/r06_c01', 2, 25, 'تا', 'تا'),
('takhti_2/takhti2_page_1/r06_c02-0', 'takhti_2/takhti2_page_1/r06_c02', 2, 26, 'یا', 'یا'),
('takhti_2/takhti2_page_1/r06_c03-0', 'takhti_2/takhti2_page_1/r06_c03', 2, 27, 'ثا', 'ثا'),
('takhti_2/takhti2_page_1/r06_c04-0', 'takhti_2/takhti2_page_1/r06_c04', 2, 28, 'بس', 'بس'),
('takhti_2/takhti2_page_1/r06_c05-0', 'takhti_2/takhti2_page_1/r06_c05', 2, 29, 'یس', 'یس'),
('takhti_2/takhti2_page_1/r07_c01-0', 'takhti_2/takhti2_page_1/r07_c01', 2, 30, 'نس', 'نس'),
('takhti_2/takhti2_page_1/r07_c02-0', 'takhti_2/takhti2_page_1/r07_c02', 2, 31, 'تس', 'تس'),
('takhti_2/takhti2_page_1/r07_c03-0', 'takhti_2/takhti2_page_1/r07_c03', 2, 32, 'شس', 'شس'),
('takhti_2/takhti2_page_1/r07_c04-0', 'takhti_2/takhti2_page_1/r07_c04', 2, 33, 'ثج', 'ثج'),
('takhti_2/takhti2_page_1/r07_c05-0', 'takhti_2/takhti2_page_1/r07_c05', 2, 34, 'تج', 'تج'),
('takhti_2/takhti2_page_2/r01_c01-0', 'takhti_2/takhti2_page_2/r01_c01', 2, 35, 'خن', 'خن'),
('takhti_2/takhti2_page_2/r01_c02-0', 'takhti_2/takhti2_page_2/r01_c02', 2, 36, 'یح', 'یح'),
('takhti_2/takhti2_page_2/r01_c03-0', 'takhti_2/takhti2_page_2/r01_c03', 2, 37, 'بج', 'بج'),
('takhti_2/takhti2_page_2/r01_c04-0', 'takhti_2/takhti2_page_2/r01_c04', 2, 38, 'یم', 'یم'),
('takhti_2/takhti2_page_2/r01_c05-0', 'takhti_2/takhti2_page_2/r01_c05', 2, 39, 'بم', 'بم'),
('takhti_2/takhti2_page_2/r02_c01-0', 'takhti_2/takhti2_page_2/r02_c01', 2, 40, 'نم', 'نم'),
('takhti_2/takhti2_page_2/r02_c02-0', 'takhti_2/takhti2_page_2/r02_c02', 2, 41, 'تم', 'تم'),
('takhti_2/takhti2_page_2/r02_c03-0', 'takhti_2/takhti2_page_2/r02_c03', 2, 42, 'ثم', 'ثم'),
('takhti_2/takhti2_page_2/r02_c04-0', 'takhti_2/takhti2_page_2/r02_c04', 2, 43, 'بى', 'بى'),
('takhti_2/takhti2_page_2/r02_c05-0', 'takhti_2/takhti2_page_2/r02_c05', 2, 44, 'لى', 'لى'),
('takhti_2/takhti2_page_2/r03_c01-0', 'takhti_2/takhti2_page_2/r03_c01', 2, 45, 'نى', 'نى'),
('takhti_2/takhti2_page_2/r03_c02-0', 'takhti_2/takhti2_page_2/r03_c02', 2, 46, 'تى', 'تى'),
('takhti_2/takhti2_page_2/r03_c03-0', 'takhti_2/takhti2_page_2/r03_c03', 2, 47, 'ثى', 'ثى'),
('takhti_2/takhti2_page_2/r03_c04-0', 'takhti_2/takhti2_page_2/r03_c04', 2, 48, 'نبل', 'نبل'),
('takhti_2/takhti2_page_2/r03_c05-0', 'takhti_2/takhti2_page_2/r03_c05', 2, 49, 'تنل', 'تنل'),
('takhti_2/takhti2_page_2/r04_c01-0', 'takhti_2/takhti2_page_2/r04_c01', 2, 50, 'بیل', 'بیل'),
('takhti_2/takhti2_page_2/r04_c02-0', 'takhti_2/takhti2_page_2/r04_c02', 2, 51, 'یتل', 'یتل'),
('takhti_2/takhti2_page_2/r04_c03-0', 'takhti_2/takhti2_page_2/r04_c03', 2, 52, 'ثشل', 'ثشل'),
('takhti_2/takhti2_page_2/r04_c04-0', 'takhti_2/takhti2_page_2/r04_c04', 2, 53, 'نبن', 'نبن'),
('takhti_2/takhti2_page_2/r04_c05-0', 'takhti_2/takhti2_page_2/r04_c05', 2, 54, 'بنن', 'بنن'),
('takhti_2/takhti2_page_2/r05_c01-0', 'takhti_2/takhti2_page_2/r05_c01', 2, 55, 'تین', 'تین'),
('takhti_2/takhti2_page_2/r05_c02-0', 'takhti_2/takhti2_page_2/r05_c02', 2, 56, 'یتن', 'یتن'),
('takhti_2/takhti2_page_2/r05_c03-0', 'takhti_2/takhti2_page_2/r05_c03', 2, 57, 'ثشن', 'ثشن'),
('takhti_2/takhti2_page_2/r05_c04-0', 'takhti_2/takhti2_page_2/r05_c04', 2, 58, 'ج', 'جِيم'),
('takhti_2/takhti2_page_2/r05_c05-0', 'takhti_2/takhti2_page_2/r05_c05', 2, 59, 'ح', 'حَاء'),
('takhti_2/takhti2_page_2/r06_c01-0', 'takhti_2/takhti2_page_2/r06_c01', 2, 60, 'خ', 'خَاء'),
('takhti_2/takhti2_page_2/r06_c02-0', 'takhti_2/takhti2_page_2/r06_c02', 2, 61, 'حث', 'حث'),
('takhti_2/takhti2_page_2/r06_c03-0', 'takhti_2/takhti2_page_2/r06_c03', 2, 62, 'خب', 'خب'),
('takhti_2/takhti2_page_2/r06_c04-0', 'takhti_2/takhti2_page_2/r06_c04', 2, 63, 'جت', 'جت'),
('takhti_2/takhti2_page_2/r06_c05-0', 'takhti_2/takhti2_page_2/r06_c05', 2, 64, 'تحت', 'تحت'),
('takhti_2/takhti2_page_2/r07_c01-0', 'takhti_2/takhti2_page_2/r07_c01', 2, 65, 'یجب', 'یجب'),
('takhti_2/takhti2_page_2/r07_c02-0', 'takhti_2/takhti2_page_2/r07_c02', 2, 66, 'بخت', 'بخت'),
('takhti_2/takhti2_page_2/r07_c03-0', 'takhti_2/takhti2_page_2/r07_c03', 2, 67, 'ة', 'ة'),
('takhti_2/takhti2_page_2/r07_c04-0', 'takhti_2/takhti2_page_2/r07_c04', 2, 68, 'ه', 'هَاء'),
('takhti_2/takhti2_page_2/r07_c05-0', 'takhti_2/takhti2_page_2/r07_c05', 2, 69, 'بلة', 'بلة'),
('takhti_2/takhti2_page_2/r08_c01-0', 'takhti_2/takhti2_page_2/r08_c01', 2, 70, 'یہ', 'یہ'),
('takhti_2/takhti2_page_2/r08_c02-0', 'takhti_2/takhti2_page_2/r08_c02', 2, 71, 'تہ', 'تہ'),
('takhti_2/takhti2_page_2/r08_c03-0', 'takhti_2/takhti2_page_2/r08_c03', 2, 72, 'نہ', 'نہ'),
('takhti_2/takhti2_page_2/r08_c04-0', 'takhti_2/takhti2_page_2/r08_c04', 2, 73, 'ہ', 'ہ'),
('takhti_2/takhti2_page_2/r08_c05-0', 'takhti_2/takhti2_page_2/r08_c05', 2, 74, 'یہب', 'یہب'),
('takhti_2/takhti2_page_2/r09_c01-0', 'takhti_2/takhti2_page_2/r09_c01', 2, 75, 'بہا', 'بہا'),
('takhti_2/takhti2_page_2/r09_c02-0', 'takhti_2/takhti2_page_2/r09_c02', 2, 76, 'ہم', 'ہم'),
('takhti_2/takhti2_page_2/r09_c03-0', 'takhti_2/takhti2_page_2/r09_c03', 2, 77, 'د', 'دَال'),
('takhti_2/takhti2_page_2/r09_c04-0', 'takhti_2/takhti2_page_2/r09_c04', 2, 78, 'ذ', 'ذَال'),
('takhti_2/takhti2_page_2/r09_c05-0', 'takhti_2/takhti2_page_2/r09_c05', 2, 79, 'جد', 'جد'),
('takhti_2/takhti2_page_2/r10_c01-0', 'takhti_2/takhti2_page_2/r10_c01', 2, 80, 'خن', 'خن'),
('takhti_2/takhti2_page_2/r10_c02-0', 'takhti_2/takhti2_page_2/r10_c02', 2, 81, 'را', 'را'),
('takhti_2/takhti2_page_2/r10_c03-0', 'takhti_2/takhti2_page_2/r10_c03', 2, 82, 'ز', 'زَاي'),
('takhti_2/takhti2_page_2/r10_c04-0', 'takhti_2/takhti2_page_2/r10_c04', 2, 83, 'جا', 'جا'),
('takhti_2/takhti2_page_2/r10_c05-0', 'takhti_2/takhti2_page_2/r10_c05', 2, 84, 'خز', 'خز'),
('takhti_2/takhti2_page_3/r01_c01-0', 'takhti_2/takhti2_page_3/r01_c01', 2, 85, 'ر', 'رَاء'),
('takhti_2/takhti2_page_3/r01_c02-0', 'takhti_2/takhti2_page_3/r01_c02', 2, 86, 'ز', 'زَاي'),
('takhti_2/takhti2_page_3/r01_c03-0', 'takhti_2/takhti2_page_3/r01_c03', 2, 87, 'یر', 'یر'),
('takhti_2/takhti2_page_3/r01_c04-0', 'takhti_2/takhti2_page_3/r01_c04', 2, 88, 'تز', 'تز'),
('takhti_2/takhti2_page_3/r01_c05-0', 'takhti_2/takhti2_page_3/r01_c05', 2, 89, 'س', 'سِين'),
('takhti_2/takhti2_page_3/r02_c01-0', 'takhti_2/takhti2_page_3/r02_c01', 2, 90, 'ش', 'شِين'),
('takhti_2/takhti2_page_3/r02_c02-0', 'takhti_2/takhti2_page_3/r02_c02', 2, 91, 'سل', 'سل'),
('takhti_2/takhti2_page_3/r02_c03-0', 'takhti_2/takhti2_page_3/r02_c03', 2, 92, 'شل', 'شل'),
('takhti_2/takhti2_page_3/r02_c04-0', 'takhti_2/takhti2_page_3/r02_c04', 2, 93, 'ص', 'صَاد'),
('takhti_2/takhti2_page_3/r02_c05-0', 'takhti_2/takhti2_page_3/r02_c05', 2, 94, 'ض', 'ضَاد'),
('takhti_2/takhti2_page_3/r03_c01-0', 'takhti_2/takhti2_page_3/r03_c01', 2, 95, 'ط', 'طَاء'),
('takhti_2/takhti2_page_3/r03_c02-0', 'takhti_2/takhti2_page_3/r03_c02', 2, 96, 'ظ', 'ظَاء'),
('takhti_2/takhti2_page_3/r03_c03-0', 'takhti_2/takhti2_page_3/r03_c03', 2, 97, 'صب', 'صب'),
('takhti_2/takhti2_page_3/r03_c04-0', 'takhti_2/takhti2_page_3/r03_c04', 2, 98, 'طب', 'طب'),
('takhti_2/takhti2_page_3/r03_c05-0', 'takhti_2/takhti2_page_3/r03_c05', 2, 99, 'ضا', 'ضا'),
('takhti_2/takhti2_page_3/r04_c01-0', 'takhti_2/takhti2_page_3/r04_c01', 2, 100, 'ظا', 'ظا'),
('takhti_2/takhti2_page_3/r04_c02-0', 'takhti_2/takhti2_page_3/r04_c02', 2, 101, 'ع', 'عَيْن'),
('takhti_2/takhti2_page_3/r04_c03-0', 'takhti_2/takhti2_page_3/r04_c03', 2, 102, 'غ', 'غَيْن'),
('takhti_2/takhti2_page_3/r04_c04-0', 'takhti_2/takhti2_page_3/r04_c04', 2, 103, 'ع', 'عَيْن'),
('takhti_2/takhti2_page_3/r04_c05-0', 'takhti_2/takhti2_page_3/r04_c05', 2, 104, 'عز', 'عز'),
('takhti_2/takhti2_page_3/r05_c01-0', 'takhti_2/takhti2_page_3/r05_c01', 2, 105, 'غز', 'غز'),
('takhti_2/takhti2_page_3/r05_c02-0', 'takhti_2/takhti2_page_3/r05_c02', 2, 106, 'صع', 'صع'),
('takhti_2/takhti2_page_3/r05_c03-0', 'takhti_2/takhti2_page_3/r05_c03', 2, 107, 'ضغ', 'ضغ'),
('takhti_2/takhti2_page_3/r05_c04-0', 'takhti_2/takhti2_page_3/r05_c04', 2, 108, 'بعد', 'بعد'),
('takhti_2/takhti2_page_3/r05_c05-0', 'takhti_2/takhti2_page_3/r05_c05', 2, 109, 'تغن', 'تغن'),
('takhti_2/takhti2_page_3/r06_c01-0', 'takhti_2/takhti2_page_3/r06_c01', 2, 110, 'أ', 'أ'),
('takhti_2/takhti2_page_3/r06_c02-0', 'takhti_2/takhti2_page_3/r06_c02', 2, 111, 'ؤ', 'ؤ'),
('takhti_2/takhti2_page_3/r06_c03-0', 'takhti_2/takhti2_page_3/r06_c03', 2, 112, 'ئ', 'ئ'),
('takhti_2/takhti2_page_3/r06_c04-0', 'takhti_2/takhti2_page_3/r06_c04', 2, 113, 'ف', 'فَاء'),
('takhti_2/takhti2_page_3/r06_c05-0', 'takhti_2/takhti2_page_3/r06_c05', 2, 114, 'ق', 'قَاف'),
('takhti_2/takhti2_page_3/r07_c01-0', 'takhti_2/takhti2_page_3/r07_c01', 2, 115, 'و', 'وَاو'),
('takhti_2/takhti2_page_3/r07_c02-0', 'takhti_2/takhti2_page_3/r07_c02', 2, 116, 'قو', 'قو'),
('takhti_2/takhti2_page_3/r07_c03-0', 'takhti_2/takhti2_page_3/r07_c03', 2, 117, 'فو', 'فو'),
('takhti_2/takhti2_page_3/r07_c04-0', 'takhti_2/takhti2_page_3/r07_c04', 2, 118, 'فقل', 'فقل'),
('takhti_2/takhti2_page_3/r07_c05-0', 'takhti_2/takhti2_page_3/r07_c05', 2, 119, 'قفل', 'قفل'),
('takhti_2/takhti2_page_3/r08_c01-0', 'takhti_2/takhti2_page_3/r08_c01', 2, 120, 'یف', 'یف'),
('takhti_2/takhti2_page_3/r08_c02-0', 'takhti_2/takhti2_page_3/r08_c02', 2, 121, 'م', 'مِيم'),
('takhti_2/takhti2_page_3/r08_c03-0', 'takhti_2/takhti2_page_3/r08_c03', 2, 122, 'م', 'مِيم'),
('takhti_2/takhti2_page_3/r08_c04-0', 'takhti_2/takhti2_page_3/r08_c04', 2, 123, 'حم', 'حم'),
('takhti_2/takhti2_page_3/r08_c05-0', 'takhti_2/takhti2_page_3/r08_c05', 2, 124, 'لم', 'لم'),
('takhti_2/takhti2_page_3/r09_c01-0', 'takhti_2/takhti2_page_3/r09_c01', 2, 125, 'تمو', 'تمو'),
('takhti_2/takhti2_page_3/r09_c03-0', 'takhti_2/takhti2_page_3/r09_c03', 2, 126, 'تبت', 'تبت'),
('takhti_3/takhti3_page_1/r01_c01-0', 'takhti_3/takhti3_page_1/r01_c01', 3, 0, 'الٓمّٰ', 'الٓمّٰ'),
('takhti_3/takhti3_page_1/r01_c02-0', 'takhti_3/takhti3_page_1/r01_c02', 3, 1, 'الٓمّٰصٓ', 'الٓمّٰصٓ'),
('takhti_3/takhti3_page_1/r01_c03-0', 'takhti_3/takhti3_page_1/r01_c03', 3, 2, 'الٓرٰ', 'الٓرٰ'),
('takhti_3/takhti3_page_1/r01_c04-0', 'takhti_3/takhti3_page_1/r01_c04', 3, 3, 'الٓمّٰرٰ', 'الٓمّٰرٰ'),
('takhti_3/takhti3_page_1/r02_c01-0', 'takhti_3/takhti3_page_1/r02_c01', 3, 4, 'كٓهٰيعٓصٓ', 'كٓهٰيعٓصٓ'),
('takhti_3/takhti3_page_1/r02_c02-0', 'takhti_3/takhti3_page_1/r02_c02', 3, 5, 'طٰهٰ', 'طٰهٰ'),
('takhti_3/takhti3_page_1/r02_c03-0', 'takhti_3/takhti3_page_1/r02_c03', 3, 6, 'طٰسٓمّٰ', 'طٰسٓمّٰ'),
('takhti_3/takhti3_page_1/r03_c01-0', 'takhti_3/takhti3_page_1/r03_c01', 3, 7, 'طٰسٓ', 'طٰسٓ'),
('takhti_3/takhti3_page_1/r03_c02-0', 'takhti_3/takhti3_page_1/r03_c02', 3, 8, 'يٰسٓ', 'يٰسٓ'),
('takhti_3/takhti3_page_1/r03_c03-0', 'takhti_3/takhti3_page_1/r03_c03', 3, 9, 'صٓ', 'صٓ'),
('takhti_3/takhti3_page_1/r03_c04-0', 'takhti_3/takhti3_page_1/r03_c04', 3, 10, 'حٰمٓ', 'حٰمٓ'),
('takhti_3/takhti3_page_1/r04_c01-0', 'takhti_3/takhti3_page_1/r04_c01', 3, 11, 'حٰمٓ', 'حٰمٓ'),
('takhti_3/takhti3_page_1/r04_c02-0', 'takhti_3/takhti3_page_1/r04_c02', 3, 12, 'عٓسّقٓ', 'عٓسّقٓ'),
('takhti_3/takhti3_page_1/r04_c03-0', 'takhti_3/takhti3_page_1/r04_c03', 3, 13, 'قٓ', 'قٓ'),
('takhti_3/takhti3_page_1/r04_c04-0', 'takhti_3/takhti3_page_1/r04_c04', 3, 14, 'نٓ', 'نٓ'),
('takhti_4/takhti4_page_1/r01_c01-0', 'takhti_4/takhti4_page_1/r01_c01', 4, 0, 'اَ', 'اَ'),
('takhti_4/takhti4_page_1/r01_c02-0', 'takhti_4/takhti4_page_1/r01_c02', 4, 1, 'اِ', 'اِ'),
('takhti_4/takhti4_page_1/r01_c03-0', 'takhti_4/takhti4_page_1/r01_c03', 4, 2, 'اُ', 'اُ'),
('takhti_4/takhti4_page_1/r01_c04-0', 'takhti_4/takhti4_page_1/r01_c04', 4, 3, 'هَ', 'هَ'),
('takhti_4/takhti4_page_1/r01_c05-0', 'takhti_4/takhti4_page_1/r01_c05', 4, 4, 'هِ', 'هِ'),
('takhti_4/takhti4_page_1/r01_c06-0', 'takhti_4/takhti4_page_1/r01_c06', 4, 5, 'هُ', 'هُ'),
('takhti_4/takhti4_page_1/r02_c01-0', 'takhti_4/takhti4_page_1/r02_c01', 4, 6, 'عَ', 'عَ'),
('takhti_4/takhti4_page_1/r02_c02-0', 'takhti_4/takhti4_page_1/r02_c02', 4, 7, 'عِ', 'عِ'),
('takhti_4/takhti4_page_1/r02_c03-0', 'takhti_4/takhti4_page_1/r02_c03', 4, 8, 'عُ', 'عُ'),
('takhti_4/takhti4_page_1/r02_c04-0', 'takhti_4/takhti4_page_1/r02_c04', 4, 9, 'حَ', 'حَ'),
('takhti_4/takhti4_page_1/r02_c05-0', 'takhti_4/takhti4_page_1/r02_c05', 4, 10, 'حِ', 'حِ'),
('takhti_4/takhti4_page_1/r02_c06-0', 'takhti_4/takhti4_page_1/r02_c06', 4, 11, 'حُ', 'حُ'),
('takhti_4/takhti4_page_1/r03_c01-0', 'takhti_4/takhti4_page_1/r03_c01', 4, 12, 'غَ', 'غَ'),
('takhti_4/takhti4_page_1/r03_c02-0', 'takhti_4/takhti4_page_1/r03_c02', 4, 13, 'غِ', 'غِ'),
('takhti_4/takhti4_page_1/r03_c03-0', 'takhti_4/takhti4_page_1/r03_c03', 4, 14, 'غُ', 'غُ'),
('takhti_4/takhti4_page_1/r03_c04-0', 'takhti_4/takhti4_page_1/r03_c04', 4, 15, 'خَ', 'خَ'),
('takhti_4/takhti4_page_1/r03_c05-0', 'takhti_4/takhti4_page_1/r03_c05', 4, 16, 'خِ', 'خِ'),
('takhti_4/takhti4_page_1/r03_c06-0', 'takhti_4/takhti4_page_1/r03_c06', 4, 17, 'خُ', 'خُ'),
('takhti_4/takhti4_page_1/r04_c01-0', 'takhti_4/takhti4_page_1/r04_c01', 4, 18, 'قَ', 'قَ'),
('takhti_4/takhti4_page_1/r04_c02-0', 'takhti_4/takhti4_page_1/r04_c02', 4, 19, 'قِ', 'قِ'),
('takhti_4/takhti4_page_1/r04_c03-0', 'takhti_4/takhti4_page_1/r04_c03', 4, 20, 'قُ', 'قُ'),
('takhti_4/takhti4_page_1/r04_c04-0', 'takhti_4/takhti4_page_1/r04_c04', 4, 21, 'كَ', 'كَ'),
('takhti_4/takhti4_page_1/r04_c05-0', 'takhti_4/takhti4_page_1/r04_c05', 4, 22, 'كِ', 'كِ'),
('takhti_4/takhti4_page_1/r04_c06-0', 'takhti_4/takhti4_page_1/r04_c06', 4, 23, 'كُ', 'كُ'),
('takhti_4/takhti4_page_1/r05_c01-0', 'takhti_4/takhti4_page_1/r05_c01', 4, 24, 'جَ', 'جَ'),
('takhti_4/takhti4_page_1/r05_c02-0', 'takhti_4/takhti4_page_1/r05_c02', 4, 25, 'جِ', 'جِ'),
('takhti_4/takhti4_page_1/r05_c03-0', 'takhti_4/takhti4_page_1/r05_c03', 4, 26, 'جُ', 'جُ'),
('takhti_4/takhti4_page_1/r05_c04-0', 'takhti_4/takhti4_page_1/r05_c04', 4, 27, 'شَ', 'شَ'),
('takhti_4/takhti4_page_1/r05_c05-0', 'takhti_4/takhti4_page_1/r05_c05', 4, 28, 'شِ', 'شِ'),
('takhti_4/takhti4_page_1/r05_c06-0', 'takhti_4/takhti4_page_1/r05_c06', 4, 29, 'شُ', 'شُ'),
('takhti_4/takhti4_page_1/r06_c01-0', 'takhti_4/takhti4_page_1/r06_c01', 4, 30, 'ىَ', 'ىَ'),
('takhti_4/takhti4_page_1/r06_c02-0', 'takhti_4/takhti4_page_1/r06_c02', 4, 31, 'ىِ', 'ىِ'),
('takhti_4/takhti4_page_1/r06_c03-0', 'takhti_4/takhti4_page_1/r06_c03', 4, 32, 'ىُ', 'ىُ'),
('takhti_4/takhti4_page_1/r06_c04-0', 'takhti_4/takhti4_page_1/r06_c04', 4, 33, 'ضَ', 'ضَ'),
('takhti_4/takhti4_page_1/r06_c05-0', 'takhti_4/takhti4_page_1/r06_c05', 4, 34, 'ضِ', 'ضِ'),
('takhti_4/takhti4_page_1/r06_c06-0', 'takhti_4/takhti4_page_1/r06_c06', 4, 35, 'ضُ', 'ضُ'),
('takhti_4/takhti4_page_1/r07_c01-0', 'takhti_4/takhti4_page_1/r07_c01', 4, 36, 'لَ', 'لَ'),
('takhti_4/takhti4_page_1/r07_c02-0', 'takhti_4/takhti4_page_1/r07_c02', 4, 37, 'لِ', 'لِ'),
('takhti_4/takhti4_page_1/r07_c03-0', 'takhti_4/takhti4_page_1/r07_c03', 4, 38, 'لُ', 'لُ'),
('takhti_4/takhti4_page_1/r07_c04-0', 'takhti_4/takhti4_page_1/r07_c04', 4, 39, 'نَ', 'نَ'),
('takhti_4/takhti4_page_1/r07_c05-0', 'takhti_4/takhti4_page_1/r07_c05', 4, 40, 'نِ', 'نِ'),
('takhti_4/takhti4_page_1/r07_c06-0', 'takhti_4/takhti4_page_1/r07_c06', 4, 41, 'نُ', 'نُ'),
('t4_p2_raa_fatha-0', 't4_p2_raa_fatha', 4, 42, 'رَ', 'رَ'),
('t4_p2_raa_kasra-0', 't4_p2_raa_kasra', 4, 43, 'رِ', 'رِ'),
('t4_p2_raa_damma-0', 't4_p2_raa_damma', 4, 44, 'رُ', 'رُ'),
('t4_p2_taa_emphatic_fatha-0', 't4_p2_taa_emphatic_fatha', 4, 45, 'طَ', 'طَ'),
('t4_p2_taa_emphatic_kasra-0', 't4_p2_taa_emphatic_kasra', 4, 46, 'طِ', 'طِ'),
('t4_p2_taa_emphatic_damma-0', 't4_p2_taa_emphatic_damma', 4, 47, 'طُ', 'طُ'),
('t4_p2_daal_fatha-0', 't4_p2_daal_fatha', 4, 48, 'دَ', 'دَ'),
('t4_p2_daal_kasra-0', 't4_p2_daal_kasra', 4, 49, 'دِ', 'دِ'),
('t4_p2_daal_damma-0', 't4_p2_daal_damma', 4, 50, 'دُ', 'دُ'),
('t4_p2_taa_fatha-0', 't4_p2_taa_fatha', 4, 51, 'تَ', 'تَ'),
('t4_p2_taa_kasra-0', 't4_p2_taa_kasra', 4, 52, 'تِ', 'تِ'),
('t4_p2_taa_damma-0', 't4_p2_taa_damma', 4, 53, 'تُ', 'تُ'),
('t4_p2_saad_fatha-0', 't4_p2_saad_fatha', 4, 54, 'صَ', 'صَ'),
('t4_p2_saad_kasra-0', 't4_p2_saad_kasra', 4, 55, 'صِ', 'صِ'),
('t4_p2_saad_damma-0', 't4_p2_saad_damma', 4, 56, 'صُ', 'صُ'),
('t4_p2_seen_fatha-0', 't4_p2_seen_fatha', 4, 57, 'سَ', 'سَ'),
('t4_p2_seen_kasra-0', 't4_p2_seen_kasra', 4, 58, 'سِ', 'سِ'),
('t4_p2_seen_damma-0', 't4_p2_seen_damma', 4, 59, 'سُ', 'سُ'),
('t4_p2_zaa_fatha-0', 't4_p2_zaa_fatha', 4, 60, 'زَ', 'زَ'),
('t4_p2_zaa_kasra-0', 't4_p2_zaa_kasra', 4, 61, 'زِ', 'زِ'),
('t4_p2_zaa_damma-0', 't4_p2_zaa_damma', 4, 62, 'زُ', 'زُ'),
('t4_p2_zaa_emphatic_fatha-0', 't4_p2_zaa_emphatic_fatha', 4, 63, 'ظَ', 'ظَ'),
('t4_p2_zaa_emphatic_kasra-0', 't4_p2_zaa_emphatic_kasra', 4, 64, 'ظِ', 'ظِ'),
('t4_p2_zaa_emphatic_damma-0', 't4_p2_zaa_emphatic_damma', 4, 65, 'ظُ', 'ظُ'),
('takhti_4/takhti4_page_3/r01_c01-0', 'takhti_4/takhti4_page_3/r01_c01', 4, 66, 'ذَ', 'ذَ'),
('takhti_4/takhti4_page_3/r01_c02-0', 'takhti_4/takhti4_page_3/r01_c02', 4, 67, 'ذِ', 'ذِ'),
('takhti_4/takhti4_page_3/r01_c03-0', 'takhti_4/takhti4_page_3/r01_c03', 4, 68, 'ذُ', 'ذُ'),
('takhti_4/takhti4_page_3/r01_c04-0', 'takhti_4/takhti4_page_3/r01_c04', 4, 69, 'ثَ', 'ثَ'),
('takhti_4/takhti4_page_3/r01_c05-0', 'takhti_4/takhti4_page_3/r01_c05', 4, 70, 'ثِ', 'ثِ'),
('takhti_4/takhti4_page_3/r01_c06-0', 'takhti_4/takhti4_page_3/r01_c06', 4, 71, 'ثُ', 'ثُ'),
('takhti_4/takhti4_page_3/r02_c01-0', 'takhti_4/takhti4_page_3/r02_c01', 4, 72, 'فَ', 'فَ'),
('takhti_4/takhti4_page_3/r02_c02-0', 'takhti_4/takhti4_page_3/r02_c02', 4, 73, 'فِ', 'فِ'),
('takhti_4/takhti4_page_3/r02_c03-0', 'takhti_4/takhti4_page_3/r02_c03', 4, 74, 'فُ', 'فُ'),
('takhti_4/takhti4_page_3/r02_c04-0', 'takhti_4/takhti4_page_3/r02_c04', 4, 75, 'وَ', 'وَ'),
('takhti_4/takhti4_page_3/r02_c05-0', 'takhti_4/takhti4_page_3/r02_c05', 4, 76, 'وِ', 'وِ'),
('takhti_4/takhti4_page_3/r02_c06-0', 'takhti_4/takhti4_page_3/r02_c06', 4, 77, 'وُ', 'وُ'),
('takhti_4/takhti4_page_3/r03_c01-0', 'takhti_4/takhti4_page_3/r03_c01', 4, 78, 'بَ', 'بَ'),
('takhti_4/takhti4_page_3/r03_c02-0', 'takhti_4/takhti4_page_3/r03_c02', 4, 79, 'بِ', 'بِ'),
('takhti_4/takhti4_page_3/r03_c03-0', 'takhti_4/takhti4_page_3/r03_c03', 4, 80, 'بُ', 'بُ'),
('takhti_4/takhti4_page_3/r03_c04-0', 'takhti_4/takhti4_page_3/r03_c04', 4, 81, 'مَ', 'مَ'),
('takhti_4/takhti4_page_3/r03_c05-0', 'takhti_4/takhti4_page_3/r03_c05', 4, 82, 'مِ', 'مِ'),
('takhti_4/takhti4_page_3/r03_c06-0', 'takhti_4/takhti4_page_3/r03_c06', 4, 83, 'مُ', 'مُ'),
('takhti_5/takhti5_page_1/item_01-0', 'takhti_5/takhti5_page_1/item_01', 5, 0, 'مًا', 'مًا'),
('takhti_5/takhti5_page_1/item_02-0', 'takhti_5/takhti5_page_1/item_02', 5, 1, 'مٍ', 'مٍ'),
('takhti_5/takhti5_page_1/item_03-0', 'takhti_5/takhti5_page_1/item_03', 5, 2, 'مٌ', 'مٌ'),
('takhti_5/takhti5_page_1/item_04-0', 'takhti_5/takhti5_page_1/item_04', 5, 3, 'بًا', 'بًا'),
('takhti_5/takhti5_page_1/item_05-0', 'takhti_5/takhti5_page_1/item_05', 5, 4, 'بٍ', 'بٍ'),
('takhti_5/takhti5_page_1/item_06-0', 'takhti_5/takhti5_page_1/item_06', 5, 5, 'بٌ', 'بٌ'),
('takhti_5/takhti5_page_1/item_07-0', 'takhti_5/takhti5_page_1/item_07', 5, 6, 'وًا', 'وًا'),
('takhti_5/takhti5_page_1/item_08-0', 'takhti_5/takhti5_page_1/item_08', 5, 7, 'وٍ', 'وٍ'),
('takhti_5/takhti5_page_1/item_09-0', 'takhti_5/takhti5_page_1/item_09', 5, 8, 'وٌ', 'وٌ'),
('takhti_5/takhti5_page_1/item_10-0', 'takhti_5/takhti5_page_1/item_10', 5, 9, 'فًا', 'فًا'),
('takhti_5/takhti5_page_1/item_11-0', 'takhti_5/takhti5_page_1/item_11', 5, 10, 'فٍ', 'فٍ'),
('takhti_5/takhti5_page_1/item_12-0', 'takhti_5/takhti5_page_1/item_12', 5, 11, 'فٌ', 'فٌ'),
('takhti_5/takhti5_page_1/item_13-0', 'takhti_5/takhti5_page_1/item_13', 5, 12, 'ثًا', 'ثًا'),
('takhti_5/takhti5_page_1/item_14-0', 'takhti_5/takhti5_page_1/item_14', 5, 13, 'ثٍ', 'ثٍ'),
('takhti_5/takhti5_page_1/item_15-0', 'takhti_5/takhti5_page_1/item_15', 5, 14, 'ثٌ', 'ثٌ'),
('takhti_5/takhti5_page_1/item_16-0', 'takhti_5/takhti5_page_1/item_16', 5, 15, 'ذًی', 'ذًی'),
('takhti_5/takhti5_page_1/item_17-0', 'takhti_5/takhti5_page_1/item_17', 5, 16, 'ذٍ', 'ذٍ'),
('takhti_5/takhti5_page_1/item_18-0', 'takhti_5/takhti5_page_1/item_18', 5, 17, 'ذٌ', 'ذٌ'),
('takhti_5/takhti5_page_1/item_19-0', 'takhti_5/takhti5_page_1/item_19', 5, 18, 'ظًا', 'ظًا'),
('takhti_5/takhti5_page_1/item_20-0', 'takhti_5/takhti5_page_1/item_20', 5, 19, 'ظٍ', 'ظٍ'),
('takhti_5/takhti5_page_1/item_21-0', 'takhti_5/takhti5_page_1/item_21', 5, 20, 'ظٌ', 'ظٌ'),
('takhti_5/takhti5_page_1/item_22-0', 'takhti_5/takhti5_page_1/item_22', 5, 21, 'زًا', 'زًا'),
('takhti_5/takhti5_page_1/item_23-0', 'takhti_5/takhti5_page_1/item_23', 5, 22, 'زٍ', 'زٍ'),
('takhti_5/takhti5_page_1/item_24-0', 'takhti_5/takhti5_page_1/item_24', 5, 23, 'زٌ', 'زٌ'),
('takhti_5/takhti5_page_1/item_25-0', 'takhti_5/takhti5_page_1/item_25', 5, 24, 'سًا', 'سًا'),
('takhti_5/takhti5_page_1/item_26-0', 'takhti_5/takhti5_page_1/item_26', 5, 25, 'سٍ', 'سٍ'),
('takhti_5/takhti5_page_1/item_27-0', 'takhti_5/takhti5_page_1/item_27', 5, 26, 'سٌ', 'سٌ'),
('takhti_5/takhti5_page_1/item_28-0', 'takhti_5/takhti5_page_1/item_28', 5, 27, 'صًا', 'صًا'),
('takhti_5/takhti5_page_1/item_29-0', 'takhti_5/takhti5_page_1/item_29', 5, 28, 'صٍ', 'صٍ'),
('takhti_5/takhti5_page_1/item_30-0', 'takhti_5/takhti5_page_1/item_30', 5, 29, 'صٌ', 'صٌ'),
('takhti_5/takhti5_page_1/item_31-0', 'takhti_5/takhti5_page_1/item_31', 5, 30, 'تًہ', 'تًہ'),
('takhti_5/takhti5_page_1/item_32-0', 'takhti_5/takhti5_page_1/item_32', 5, 31, 'تٍ', 'تٍ'),
('takhti_5/takhti5_page_1/item_33-0', 'takhti_5/takhti5_page_1/item_33', 5, 32, 'تٌ', 'تٌ'),
('takhti_5/takhti5_page_1/item_34-0', 'takhti_5/takhti5_page_1/item_34', 5, 33, 'دًی', 'دًی'),
('takhti_5/takhti5_page_1/item_35-0', 'takhti_5/takhti5_page_1/item_35', 5, 34, 'دٍ', 'دٍ'),
('takhti_5/takhti5_page_1/item_36-0', 'takhti_5/takhti5_page_1/item_36', 5, 35, 'دٌ', 'دٌ'),
('takhti_5/takhti5_page_1/item_37-0', 'takhti_5/takhti5_page_1/item_37', 5, 36, 'طًا', 'طًا'),
('takhti_5/takhti5_page_1/item_38-0', 'takhti_5/takhti5_page_1/item_38', 5, 37, 'طٍ', 'طٍ'),
('takhti_5/takhti5_page_1/item_39-0', 'takhti_5/takhti5_page_1/item_39', 5, 38, 'طٌ', 'طٌ'),
('takhti_5/takhti5_page_1/item_40-0', 'takhti_5/takhti5_page_1/item_40', 5, 39, 'رًا', 'رًا'),
('takhti_5/takhti5_page_1/item_41-0', 'takhti_5/takhti5_page_1/item_41', 5, 40, 'رٍ', 'رٍ'),
('takhti_5/takhti5_page_1/item_42-0', 'takhti_5/takhti5_page_1/item_42', 5, 41, 'رٌ', 'رٌ'),
('takhti_5/takhti5_page_1/item_43-0', 'takhti_5/takhti5_page_1/item_43', 5, 42, 'نًا', 'نًا'),
('takhti_5/takhti5_page_1/item_44-0', 'takhti_5/takhti5_page_1/item_44', 5, 43, 'نٍ', 'نٍ'),
('takhti_5/takhti5_page_1/item_45-0', 'takhti_5/takhti5_page_1/item_45', 5, 44, 'نٌ', 'نٌ'),
('takhti_5/takhti5_page_1/item_46-0', 'takhti_5/takhti5_page_1/item_46', 5, 45, 'لًا', 'لًا'),
('takhti_5/takhti5_page_1/item_47-0', 'takhti_5/takhti5_page_1/item_47', 5, 46, 'لٍ', 'لٍ'),
('takhti_5/takhti5_page_1/item_48-0', 'takhti_5/takhti5_page_1/item_48', 5, 47, 'لٌ', 'لٌ'),
('takhti_5/takhti5_page_1/item_49-0', 'takhti_5/takhti5_page_1/item_49', 5, 48, 'ضًا', 'ضًا'),
('takhti_5/takhti5_page_1/item_50-0', 'takhti_5/takhti5_page_1/item_50', 5, 49, 'ضٍ', 'ضٍ'),
('takhti_5/takhti5_page_1/item_51-0', 'takhti_5/takhti5_page_1/item_51', 5, 50, 'ضٌ', 'ضٌ'),
('takhti_5/takhti5_page_1/item_52-0', 'takhti_5/takhti5_page_1/item_52', 5, 51, 'یًا', 'یًا'),
('takhti_5/takhti5_page_1/item_53-0', 'takhti_5/takhti5_page_1/item_53', 5, 52, 'یٍ', 'یٍ'),
('takhti_5/takhti5_page_1/item_54-0', 'takhti_5/takhti5_page_1/item_54', 5, 53, 'یٌ', 'یٌ'),
('takhti_5/takhti5_page_1/item_55-0', 'takhti_5/takhti5_page_1/item_55', 5, 54, 'شًا', 'شًا'),
('takhti_5/takhti5_page_1/item_56-0', 'takhti_5/takhti5_page_1/item_56', 5, 55, 'شٍ', 'شٍ'),
('takhti_5/takhti5_page_1/item_57-0', 'takhti_5/takhti5_page_1/item_57', 5, 56, 'شٌ', 'شٌ'),
('takhti_5/takhti5_page_1/item_58-0', 'takhti_5/takhti5_page_1/item_58', 5, 57, 'جًا', 'جًا'),
('takhti_5/takhti5_page_1/item_59-0', 'takhti_5/takhti5_page_1/item_59', 5, 58, 'جٍ', 'جٍ'),
('takhti_5/takhti5_page_1/item_60-0', 'takhti_5/takhti5_page_1/item_60', 5, 59, 'جٌ', 'جٌ'),
('takhti_5/takhti5_page_1/item_61-0', 'takhti_5/takhti5_page_1/item_61', 5, 60, 'كًا', 'كًا'),
('takhti_5/takhti5_page_1/item_62-0', 'takhti_5/takhti5_page_1/item_62', 5, 61, 'كٍ', 'كٍ'),
('takhti_5/takhti5_page_1/item_63-0', 'takhti_5/takhti5_page_1/item_63', 5, 62, 'كٌ', 'كٌ'),
('takhti_5/takhti5_page_1/item_64-0', 'takhti_5/takhti5_page_1/item_64', 5, 63, 'قًا', 'قًا'),
('takhti_5/takhti5_page_1/item_65-0', 'takhti_5/takhti5_page_1/item_65', 5, 64, 'قٍ', 'قٍ'),
('takhti_5/takhti5_page_1/item_66-0', 'takhti_5/takhti5_page_1/item_66', 5, 65, 'قٌ', 'قٌ'),
('takhti_5/takhti5_page_1/item_67-0', 'takhti_5/takhti5_page_1/item_67', 5, 66, 'خًا', 'خًا'),
('takhti_5/takhti5_page_1/item_68-0', 'takhti_5/takhti5_page_1/item_68', 5, 67, 'خٍ', 'خٍ'),
('takhti_5/takhti5_page_1/item_69-0', 'takhti_5/takhti5_page_1/item_69', 5, 68, 'خٌ', 'خٌ'),
('takhti_5/takhti5_page_1/item_70-0', 'takhti_5/takhti5_page_1/item_70', 5, 69, 'غًا', 'غًا'),
('takhti_5/takhti5_page_1/item_71-0', 'takhti_5/takhti5_page_1/item_71', 5, 70, 'غٍ', 'غٍ'),
('takhti_5/takhti5_page_1/item_72-0', 'takhti_5/takhti5_page_1/item_72', 5, 71, 'غٌ', 'غٌ'),
('takhti_5/takhti5_page_1/item_73-0', 'takhti_5/takhti5_page_1/item_73', 5, 72, 'حًا', 'حًا'),
('takhti_5/takhti5_page_1/item_74-0', 'takhti_5/takhti5_page_1/item_74', 5, 73, 'حٍ', 'حٍ'),
('takhti_5/takhti5_page_1/item_75-0', 'takhti_5/takhti5_page_1/item_75', 5, 74, 'حٌ', 'حٌ'),
('takhti_5/takhti5_page_1/item_76-0', 'takhti_5/takhti5_page_1/item_76', 5, 75, 'عًا', 'عًا'),
('takhti_5/takhti5_page_1/item_77-0', 'takhti_5/takhti5_page_1/item_77', 5, 76, 'عٍ', 'عٍ'),
('takhti_5/takhti5_page_1/item_78-0', 'takhti_5/takhti5_page_1/item_78', 5, 77, 'عٌ', 'عٌ'),
('takhti_5/takhti5_page_1/item_79-0', 'takhti_5/takhti5_page_1/item_79', 5, 78, 'هًا', 'هًا'),
('takhti_5/takhti5_page_1/item_80-0', 'takhti_5/takhti5_page_1/item_80', 5, 79, 'هٍ', 'هٍ'),
('takhti_5/takhti5_page_1/item_81-0', 'takhti_5/takhti5_page_1/item_81', 5, 80, 'هٌ', 'هٌ'),
('takhti_5/takhti5_page_1/item_82-0', 'takhti_5/takhti5_page_1/item_82', 5, 81, 'ءً', 'ءً'),
('takhti_5/takhti5_page_1/item_83-0', 'takhti_5/takhti5_page_1/item_83', 5, 82, 'ءٍ', 'ءٍ'),
('takhti_5/takhti5_page_1/item_84-0', 'takhti_5/takhti5_page_1/item_84', 5, 83, 'ءٌ', 'ءٌ'),
('takhti_6/takhti6_page_1/r01_c01-0', 'takhti_6/takhti6_page_1/r01_c01', 6, 0, 'أَبَدًا', 'أَبَدًا'),
('takhti_6/takhti6_page_1/r01_c02-0', 'takhti_6/takhti6_page_1/r01_c02', 6, 1, 'أَحَدٌ', 'أَحَدٌ'),
('takhti_6/takhti6_page_1/r01_c03-0', 'takhti_6/takhti6_page_1/r01_c03', 6, 2, 'أَخَذَ', 'أَخَذَ'),
('takhti_6/takhti6_page_1/r01_c04-0', 'takhti_6/takhti6_page_1/r01_c04', 6, 3, 'أَذِنَ', 'أَذِنَ'),
('takhti_6/takhti6_page_1/r01_c05-0', 'takhti_6/takhti6_page_1/r01_c05', 6, 4, 'أَمَرَ', 'أَمَرَ'),
('takhti_6/takhti6_page_1/r01_c06-0', 'takhti_6/takhti6_page_1/r01_c06', 6, 5, 'أَنَا', 'أَنَا'),
('takhti_6/takhti6_page_1/r01_c07-0', 'takhti_6/takhti6_page_1/r01_c07', 6, 6, 'بَخِلَ', 'بَخِلَ'),
('takhti_6/takhti6_page_1/r01_c08-0', 'takhti_6/takhti6_page_1/r01_c08', 6, 7, 'بَرَرَةٍ', 'بَرَرَةٍ'),
('takhti_6/takhti6_page_1/r01_c09-0', 'takhti_6/takhti6_page_1/r01_c09', 6, 8, 'جَعَلَ', 'جَعَلَ'),
('takhti_6/takhti6_page_1/r01_c10-0', 'takhti_6/takhti6_page_1/r01_c10', 6, 9, 'جَمَعَ', 'جَمَعَ'),
('takhti_6/takhti6_page_1/r02_c01-0', 'takhti_6/takhti6_page_1/r02_c01', 6, 10, 'حَسَدَ', 'حَسَدَ'),
('takhti_6/takhti6_page_1/r02_c02-0', 'takhti_6/takhti6_page_1/r02_c02', 6, 11, 'حَشَرَ', 'حَشَرَ'),
('takhti_6/takhti6_page_1/r02_c03-0', 'takhti_6/takhti6_page_1/r02_c03', 6, 12, 'خَشِيَ', 'خَشِيَ'),
('takhti_6/takhti6_page_1/r02_c04-0', 'takhti_6/takhti6_page_1/r02_c04', 6, 13, 'خَلَقَ', 'خَلَقَ'),
('takhti_6/takhti6_page_1/r02_c05-0', 'takhti_6/takhti6_page_1/r02_c05', 6, 14, 'خُلِقَ', 'خُلِقَ'),
('takhti_6/takhti6_page_1/r02_c06-0', 'takhti_6/takhti6_page_1/r02_c06', 6, 15, 'ذَكَرَ', 'ذَكَرَ'),
('takhti_6/takhti6_page_1/r02_c07-0', 'takhti_6/takhti6_page_1/r02_c07', 6, 16, 'رَفَعَ', 'رَفَعَ'),
('takhti_6/takhti6_page_1/r02_c08-0', 'takhti_6/takhti6_page_1/r02_c08', 6, 17, 'رَقَبَةٍ', 'رَقَبَةٍ'),
('takhti_6/takhti6_page_1/r02_c09-0', 'takhti_6/takhti6_page_1/r02_c09', 6, 18, 'سُرُرٍ', 'سُرُرٍ'),
('takhti_6/takhti6_page_1/r02_c10-0', 'takhti_6/takhti6_page_1/r02_c10', 6, 19, 'سُفْرَةٍ', 'سُفْرَةٍ'),
('takhti_6/takhti6_page_1/r03_c01-0', 'takhti_6/takhti6_page_1/r03_c01', 6, 20, 'صُحُفًا', 'صُحُفًا'),
('takhti_6/takhti6_page_1/r03_c02-0', 'takhti_6/takhti6_page_1/r03_c02', 6, 21, 'وُسْطَى', 'وُسْطَى'),
('takhti_6/takhti6_page_1/r03_c03-0', 'takhti_6/takhti6_page_1/r03_c03', 6, 22, 'طَبَقٍ', 'طَبَقٍ'),
('takhti_6/takhti6_page_1/r03_c04-0', 'takhti_6/takhti6_page_1/r03_c04', 6, 23, 'طَبَقًا', 'طَبَقًا'),
('takhti_6/takhti6_page_1/r03_c05-0', 'takhti_6/takhti6_page_1/r03_c05', 6, 24, 'طُوًى', 'طُوًى'),
('takhti_6/takhti6_page_1/r03_c06-0', 'takhti_6/takhti6_page_1/r03_c06', 6, 25, 'عَبَسَ', 'عَبَسَ'),
('takhti_6/takhti6_page_1/r03_c07-0', 'takhti_6/takhti6_page_1/r03_c07', 6, 26, 'عَدَلَ', 'عَدَلَ'),
('takhti_6/takhti6_page_1/r03_c08-0', 'takhti_6/takhti6_page_1/r03_c08', 6, 27, 'عَلَقٍ', 'عَلَقٍ'),
('takhti_6/takhti6_page_1/r03_c09-0', 'takhti_6/takhti6_page_1/r03_c09', 6, 28, 'عَمِيَ', 'عَمِيَ'),
('takhti_6/takhti6_page_1/r03_c10-0', 'takhti_6/takhti6_page_1/r03_c10', 6, 29, 'عِنَبًا', 'عِنَبًا'),
('takhti_6/takhti6_page_2/r01_c01-0', 'takhti_6/takhti6_page_2/r01_c01', 6, 30, 'غَبَرَةٌ', 'غَبَرَةٌ'),
('takhti_6/takhti6_page_2/r01_c02-0', 'takhti_6/takhti6_page_2/r01_c02', 6, 31, 'فَعَلَ', 'فَعَلَ'),
('takhti_6/takhti6_page_2/r01_c03-0', 'takhti_6/takhti6_page_2/r01_c03', 6, 32, 'قُدْرَةٌ', 'قُدْرَةٌ'),
('takhti_6/takhti6_page_2/r01_c04-0', 'takhti_6/takhti6_page_2/r01_c04', 6, 33, 'قُتِلَ', 'قُتِلَ'),
('takhti_6/takhti6_page_2/r01_c05-0', 'takhti_6/takhti6_page_2/r01_c05', 6, 34, 'قَدَرَ', 'قَدَرَ'),
('takhti_6/takhti6_page_2/r01_c06-0', 'takhti_6/takhti6_page_2/r01_c06', 6, 35, 'قُرِئَ', 'قُرِئَ'),
('takhti_6/takhti6_page_2/r01_c07-0', 'takhti_6/takhti6_page_2/r01_c07', 6, 36, 'قَسَمَ', 'قَسَمَ'),
('takhti_6/takhti6_page_2/r01_c08-0', 'takhti_6/takhti6_page_2/r01_c08', 6, 37, 'كَبَدٍ', 'كَبَدٍ'),
('takhti_6/takhti6_page_2/r02_c01-0', 'takhti_6/takhti6_page_2/r02_c01', 6, 38, 'كُتُبٌ', 'كُتُبٌ'),
('takhti_6/takhti6_page_2/r02_c02-0', 'takhti_6/takhti6_page_2/r02_c02', 6, 39, 'كَسَبَ', 'كَسَبَ'),
('takhti_6/takhti6_page_2/r02_c03-0', 'takhti_6/takhti6_page_2/r02_c03', 6, 40, 'كَفَرَ', 'كَفَرَ'),
('takhti_6/takhti6_page_2/r02_c04-0', 'takhti_6/takhti6_page_2/r02_c04', 6, 41, 'كُفُوًا', 'كُفُوًا'),
('takhti_6/takhti6_page_2/r02_c05-0', 'takhti_6/takhti6_page_2/r02_c05', 6, 42, 'لُبَدًا', 'لُبَدًا'),
('takhti_6/takhti6_page_2/r02_c06-0', 'takhti_6/takhti6_page_2/r02_c06', 6, 43, 'لُمَزَةٍ', 'لُمَزَةٍ'),
('takhti_6/takhti6_page_2/r02_c07-0', 'takhti_6/takhti6_page_2/r02_c07', 6, 44, 'لَهَبٍ', 'لَهَبٍ'),
('takhti_6/takhti6_page_2/r02_c08-0', 'takhti_6/takhti6_page_2/r02_c08', 6, 45, 'مَسَدٍ', 'مَسَدٍ'),
('takhti_6/takhti6_page_2/r03_c01-0', 'takhti_6/takhti6_page_2/r03_c01', 6, 46, 'فَجَرَةٍ', 'فَجَرَةٍ'),
('takhti_6/takhti6_page_2/r03_c02-0', 'takhti_6/takhti6_page_2/r03_c02', 6, 47, 'وَجَدَ', 'وَجَدَ'),
('takhti_6/takhti6_page_2/r03_c03-0', 'takhti_6/takhti6_page_2/r03_c03', 6, 48, 'وَسَقَ', 'وَسَقَ'),
('takhti_6/takhti6_page_2/r03_c04-0', 'takhti_6/takhti6_page_2/r03_c04', 6, 49, 'وَقَبَ', 'وَقَبَ'),
('takhti_6/takhti6_page_2/r03_c05-0', 'takhti_6/takhti6_page_2/r03_c05', 6, 50, 'وَلَدَ', 'وَلَدَ'),
('takhti_6/takhti6_page_2/r03_c06-0', 'takhti_6/takhti6_page_2/r03_c06', 6, 51, 'وَهَبَ', 'وَهَبَ'),
('takhti_6/takhti6_page_2/r03_c07-0', 'takhti_6/takhti6_page_2/r03_c07', 6, 52, 'هُمَزَةٍ', 'هُمَزَةٍ'),
('takhti_6/takhti6_page_2/r03_c08-0', 'takhti_6/takhti6_page_2/r03_c08', 6, 53, 'هُدًى', 'هُدًى'),
('t7_p1_r1_i1-0', 't7_p1_r1_i1', 7, 0, 'بٰٖٗ', 'بٰٖٗ'),
('t7_p1_r1_i2-0', 't7_p1_r1_i2', 7, 1, 'یٰٖٗ', 'یٰٖٗ'),
('t7_p1_r1_i3-0', 't7_p1_r1_i3', 7, 2, 'سٰٖٗ', 'سٰٖٗ'),
('t7_p1_r2_i1-0', 't7_p1_r2_i1', 7, 3, 'مٰٖٗ', 'مٰٖٗ'),
('t7_p1_r2_i2-0', 't7_p1_r2_i2', 7, 4, 'لٰٖٗ', 'لٰٖٗ'),
('t7_p1_r2_i3-0', 't7_p1_r2_i3', 7, 5, 'وٰٖٗ', 'وٰٖٗ'),
('t7_p1_r3_i1-0', 't7_p1_r3_i1', 7, 6, 'نٰٖٗ', 'نٰٖٗ'),
('t7_p1_r3_i2-0', 't7_p1_r3_i2', 7, 7, 'خٰٖٗ', 'خٰٖٗ'),
('t7_p1_r3_i3-0', 't7_p1_r3_i3', 7, 8, 'هٰٖٗ', 'هٰٖٗ'),
('t7_p1_r4_i1-0', 't7_p1_r4_i1', 7, 9, 'عٰٖٗ', 'عٰٖٗ'),
('t7_p1_r4_i2-0', 't7_p1_r4_i2', 7, 10, 'حٰٖٗ', 'حٰٖٗ'),
('t7_p1_r4_i3-0', 't7_p1_r4_i3', 7, 11, 'غٰٖٗ', 'غٰٖٗ'),
('t7_p1_r5_i1-0', 't7_p1_r5_i1', 7, 12, 'حٰٖٗ', 'حٰٖٗ'),
('t7_p1_r5_i2-0', 't7_p1_r5_i2', 7, 13, 'تٰٖٗ', 'تٰٖٗ'),
('t7_p1_r5_i3-0', 't7_p1_r5_i3', 7, 14, 'ثٰٖٗ', 'ثٰٖٗ'),
('t7_p1_r6_i1-0', 't7_p1_r6_i1', 7, 15, 'جٰٖٗ', 'جٰٖٗ'),
('t7_p1_r6_i2-0', 't7_p1_r6_i2', 7, 16, 'دٰٖٗ', 'دٰٖٗ'),
('t7_p1_r6_i3-0', 't7_p1_r6_i3', 7, 17, 'ذٰٖٗ', 'ذٰٖٗ'),
('t7_p2_r1_i1-0', 't7_p2_r1_i1', 7, 18, 'رٰٖٗ', 'رٰٖٗ'),
('t7_p2_r1_i2-0', 't7_p2_r1_i2', 7, 19, 'سٰٖٗ', 'سٰٖٗ'),
('t7_p2_r1_i3-0', 't7_p2_r1_i3', 7, 20, 'شٰٖٗ', 'شٰٖٗ'),
('t7_p2_r2_i1-0', 't7_p2_r2_i1', 7, 21, 'صٰٖٗ', 'صٰٖٗ'),
('t7_p2_r2_i2-0', 't7_p2_r2_i2', 7, 22, 'ضٰٖٗ', 'ضٰٖٗ'),
('t7_p2_r2_i3-0', 't7_p2_r2_i3', 7, 23, 'طٰٖٗ', 'طٰٖٗ'),
('t7_p2_r3_i1-0', 't7_p2_r3_i1', 7, 24, 'ظٰٖٗ', 'ظٰٖٗ'),
('t7_p2_r3_i2-0', 't7_p2_r3_i2', 7, 25, 'فٰٖٗ', 'فٰٖٗ'),
('t7_p2_r3_i3-0', 't7_p2_r3_i3', 7, 26, 'قٰٖٗ', 'قٰٖٗ'),
('t7_p2_r4_i1-0', 't7_p2_r4_i1', 7, 27, 'كٰٖٗ', 'كٰٖٗ'),
('t7_p2_r4_i2-0', 't7_p2_r4_i2', 7, 28, 'اٰٖٗ', 'اٰٖٗ'),
('t7_p2_r4_i3-0', 't7_p2_r4_i3', 7, 29, 'هٰٖٗ', 'هٰٖٗ'),
('t7_p2_r5_i1-0', 't7_p2_r5_i1', 7, 30, 'وٰٖٗ', 'وٰٖٗ'),
('t7_p2_r5_i2-0', 't7_p2_r5_i2', 7, 31, 'لاٰٖٗ', 'لاٰٖٗ'),
('t7_p2_r5_i3-0', 't7_p2_r5_i3', 7, 32, 'ءٰٖٗ', 'ءٰٖٗ'),
('t8_p1_item_001-0', 't8_p1_item_001', 8, 0, 'بَا', 'بَا'),
('t8_p1_item_002-0', 't8_p1_item_002', 8, 1, 'بُوۡ', 'بُوۡ'),
('t8_p1_item_003-0', 't8_p1_item_003', 8, 2, 'بِیۡ', 'بِیۡ'),
('t8_p1_item_004-0', 't8_p1_item_004', 8, 3, 'تَا', 'تَا'),
('t8_p1_item_005-0', 't8_p1_item_005', 8, 4, 'تُوۡ', 'تُوۡ'),
('t8_p1_item_006-0', 't8_p1_item_006', 8, 5, 'تِیۡ', 'تِیۡ'),
('t8_p1_item_007-0', 't8_p1_item_007', 8, 6, 'ثَا', 'ثَا'),
('t8_p1_item_008-0', 't8_p1_item_008', 8, 7, 'ثُوۡ', 'ثُوۡ'),
('t8_p1_item_009-0', 't8_p1_item_009', 8, 8, 'ثِیۡ', 'ثِیۡ'),
('t8_p1_item_010-0', 't8_p1_item_010', 8, 9, 'حَا', 'حَا'),
('t8_p1_item_011-0', 't8_p1_item_011', 8, 10, 'حُوۡ', 'حُوۡ'),
('t8_p1_item_012-0', 't8_p1_item_012', 8, 11, 'حِیۡ', 'حِیۡ'),
('t8_p1_item_013-0', 't8_p1_item_013', 8, 12, 'خَا', 'خَا'),
('t8_p1_item_014-0', 't8_p1_item_014', 8, 13, 'خُوۡ', 'خُوۡ'),
('t8_p1_item_015-0', 't8_p1_item_015', 8, 14, 'خِیۡ', 'خِیۡ'),
('t8_p1_item_016-0', 't8_p1_item_016', 8, 15, 'رَا', 'رَا'),
('t8_p1_item_017-0', 't8_p1_item_017', 8, 16, 'رُوۡ', 'رُوۡ'),
('t8_p1_item_018-0', 't8_p1_item_018', 8, 17, 'رِیۡ', 'رِیۡ'),
('t8_p1_item_019-0', 't8_p1_item_019', 8, 18, 'زَا', 'زَا'),
('t8_p1_item_020-0', 't8_p1_item_020', 8, 19, 'زُوۡ', 'زُوۡ'),
('t8_p1_item_021-0', 't8_p1_item_021', 8, 20, 'زِیۡ', 'زِیۡ'),
('t8_p1_item_022-0', 't8_p1_item_022', 8, 21, 'طَا', 'طَا'),
('t8_p1_item_023-0', 't8_p1_item_023', 8, 22, 'طُوۡ', 'طُوۡ'),
('t8_p1_item_024-0', 't8_p1_item_024', 8, 23, 'طِیۡ', 'طِیۡ'),
('t8_p1_item_025-0', 't8_p1_item_025', 8, 24, 'ظَا', 'ظَا'),
('t8_p1_item_026-0', 't8_p1_item_026', 8, 25, 'ظُوۡ', 'ظُوۡ'),
('t8_p1_item_027-0', 't8_p1_item_027', 8, 26, 'ظِیۡ', 'ظِیۡ'),
('t8_p2_item_001-0', 't8_p2_item_001', 8, 27, 'فَا', 'فَا'),
('t8_p2_item_002-0', 't8_p2_item_002', 8, 28, 'فُوۡ', 'فُوۡ'),
('t8_p2_item_003-0', 't8_p2_item_003', 8, 29, 'فِیۡ', 'فِیۡ'),
('t8_p2_item_004-0', 't8_p2_item_004', 8, 30, 'هَا', 'هَا'),
('t8_p2_item_005-0', 't8_p2_item_005', 8, 31, 'هُوۡ', 'هُوۡ'),
('t8_p2_item_006-0', 't8_p2_item_006', 8, 32, 'هِیۡ', 'هِیۡ'),
('t8_p2_item_007-0', 't8_p2_item_007', 8, 33, 'یَا', 'یَا'),
('t8_p2_item_008-0', 't8_p2_item_008', 8, 34, 'یُوۡ', 'یُوۡ'),
('t8_p2_item_009-0', 't8_p2_item_009', 8, 35, 'یِیۡ', 'یِیۡ'),
('t8_p2_item_010-0', 't8_p2_item_010', 8, 36, 'عَا', 'عَا'),
('t8_p2_item_011-0', 't8_p2_item_011', 8, 37, 'اَوۡ', 'اَوۡ'),
('t8_p2_item_012-0', 't8_p2_item_012', 8, 38, 'اِیۡ', 'اِیۡ'),
('t8_p2_item_013-0', 't8_p2_item_013', 8, 39, 'جَا', 'جَا'),
('t8_p2_item_014-0', 't8_p2_item_014', 8, 40, 'جُوۡ', 'جُوۡ'),
('t8_p2_item_015-0', 't8_p2_item_015', 8, 41, 'جِیۡ', 'جِیۡ'),
('t8_p2_item_016-0', 't8_p2_item_016', 8, 42, 'دَا', 'دَا'),
('t8_p2_item_017-0', 't8_p2_item_017', 8, 43, 'دُوۡ', 'دُوۡ'),
('t8_p2_item_018-0', 't8_p2_item_018', 8, 44, 'دِیۡ', 'دِیۡ'),
('t8_p2_item_019-0', 't8_p2_item_019', 8, 45, 'ذَا', 'ذَا'),
('t8_p2_item_020-0', 't8_p2_item_020', 8, 46, 'ذُوۡ', 'ذُوۡ'),
('t8_p2_item_021-0', 't8_p2_item_021', 8, 47, 'ذِیۡ', 'ذِیۡ'),
('t8_p2_item_022-0', 't8_p2_item_022', 8, 48, 'سَا', 'سَا'),
('t8_p2_item_023-0', 't8_p2_item_023', 8, 49, 'سُوۡ', 'سُوۡ'),
('t8_p2_item_024-0', 't8_p2_item_024', 8, 50, 'سِیۡ', 'سِیۡ'),
('t8_p2_item_025-0', 't8_p2_item_025', 8, 51, 'شَا', 'شَا'),
('t8_p2_item_026-0', 't8_p2_item_026', 8, 52, 'شُوۡ', 'شُوۡ'),
('t8_p2_item_027-0', 't8_p2_item_027', 8, 53, 'شِیۡ', 'شِیۡ'),
('t8_p2_item_028-0', 't8_p2_item_028', 8, 54, 'صَا', 'صَا'),
('t8_p2_item_029-0', 't8_p2_item_029', 8, 55, 'صُوۡ', 'صُوۡ'),
('t8_p2_item_030-0', 't8_p2_item_030', 8, 56, 'صِیۡ', 'صِیۡ'),
('t8_p3_item_001-0', 't8_p3_item_001', 8, 57, 'ضَا', 'ضَا'),
('t8_p3_item_002-0', 't8_p3_item_002', 8, 58, 'ضُوۡ', 'ضُوۡ'),
('t8_p3_item_003-0', 't8_p3_item_003', 8, 59, 'ضِیۡ', 'ضِیۡ'),
('t8_p3_item_004-0', 't8_p3_item_004', 8, 60, 'عَا', 'عَا'),
('t8_p3_item_005-0', 't8_p3_item_005', 8, 61, 'عُوۡ', 'عُوۡ'),
('t8_p3_item_006-0', 't8_p3_item_006', 8, 62, 'عِیۡ', 'عِیۡ'),
('t8_p3_item_007-0', 't8_p3_item_007', 8, 63, 'غَا', 'غَا'),
('t8_p3_item_008-0', 't8_p3_item_008', 8, 64, 'غُوۡ', 'غُوۡ'),
('t8_p3_item_009-0', 't8_p3_item_009', 8, 65, 'غِیۡ', 'غِیۡ'),
('t8_p3_item_010-0', 't8_p3_item_010', 8, 66, 'قَا', 'قَا'),
('t8_p3_item_011-0', 't8_p3_item_011', 8, 67, 'قُوۡ', 'قُوۡ'),
('t8_p3_item_012-0', 't8_p3_item_012', 8, 68, 'قِیۡ', 'قِیۡ'),
('t8_p3_item_013-0', 't8_p3_item_013', 8, 69, 'گَا', 'گَا'),
('t8_p3_item_014-0', 't8_p3_item_014', 8, 70, 'گُوۡ', 'گُوۡ'),
('t8_p3_item_015-0', 't8_p3_item_015', 8, 71, 'گِیۡ', 'گِیۡ'),
('t8_p3_item_016-0', 't8_p3_item_016', 8, 72, 'لَا', 'لَا'),
('t8_p3_item_017-0', 't8_p3_item_017', 8, 73, 'لُوۡ', 'لُوۡ'),
('t8_p3_item_018-0', 't8_p3_item_018', 8, 74, 'لِیۡ', 'لِیۡ'),
('t8_p3_item_019-0', 't8_p3_item_019', 8, 75, 'مَا', 'مَا'),
('t8_p3_item_020-0', 't8_p3_item_020', 8, 76, 'مُوۡ', 'مُوۡ'),
('t8_p3_item_021-0', 't8_p3_item_021', 8, 77, 'مِیۡ', 'مِیۡ'),
('t8_p3_item_022-0', 't8_p3_item_022', 8, 78, 'نَا', 'نَا'),
('t8_p3_item_023-0', 't8_p3_item_023', 8, 79, 'نُوۡ', 'نُوۡ'),
('t8_p3_item_024-0', 't8_p3_item_024', 8, 80, 'نِیۡ', 'نِیۡ'),
('t8_p3_item_025-0', 't8_p3_item_025', 8, 81, 'وَا', 'وَا'),
('t8_p3_item_026-0', 't8_p3_item_026', 8, 82, 'وُوۡ', 'وُوۡ'),
('t8_p3_item_027-0', 't8_p3_item_027', 8, 83, 'وِیۡ', 'وِیۡ'),
('t8_part2_item_001-0', 't8_part2_item_001', 8, 84, 'تَوۡ', 'تَوۡ'),
('t8_part2_item_002-0', 't8_part2_item_002', 8, 85, 'تَیۡ', 'تَیۡ'),
('t8_part2_item_003-0', 't8_part2_item_003', 8, 86, 'ثَوۡ', 'ثَوۡ'),
('t8_part2_item_004-0', 't8_part2_item_004', 8, 87, 'ثَیۡ', 'ثَیۡ'),
('t8_part2_item_005-0', 't8_part2_item_005', 8, 88, 'دَوۡ', 'دَوۡ'),
('t8_part2_item_006-0', 't8_part2_item_006', 8, 89, 'دَیۡ', 'دَیۡ'),
('t8_part2_item_007-0', 't8_part2_item_007', 8, 90, 'ذَوۡ', 'ذَوۡ'),
('t8_part2_item_008-0', 't8_part2_item_008', 8, 91, 'ذَیۡ', 'ذَیۡ'),
('t8_part2_item_009-0', 't8_part2_item_009', 8, 92, 'رَوۡ', 'رَوۡ'),
('t8_part2_item_010-0', 't8_part2_item_010', 8, 93, 'رَیۡ', 'رَیۡ'),
('t8_part2_item_011-0', 't8_part2_item_011', 8, 94, 'زَوۡ', 'زَوۡ'),
('t8_part2_item_012-0', 't8_part2_item_012', 8, 95, 'زَیۡ', 'زَیۡ'),
('t8_part2_item_013-0', 't8_part2_item_013', 8, 96, 'سَوۡ', 'سَوۡ'),
('t8_part2_item_014-0', 't8_part2_item_014', 8, 97, 'سَیۡ', 'سَیۡ'),
('t8_part2_item_015-0', 't8_part2_item_015', 8, 98, 'شَوۡ', 'شَوۡ'),
('t8_part2_item_016-0', 't8_part2_item_016', 8, 99, 'شَیۡ', 'شَیۡ'),
('t8_part2_item_017-0', 't8_part2_item_017', 8, 100, 'صَوۡ', 'صَوۡ'),
('t8_part2_item_018-0', 't8_part2_item_018', 8, 101, 'صَیۡ', 'صَیۡ'),
('t8_part2_item_019-0', 't8_part2_item_019', 8, 102, 'ضَوۡ', 'ضَوۡ'),
('t8_part2_item_020-0', 't8_part2_item_020', 8, 103, 'ضَیۡ', 'ضَیۡ'),
('t8_part2_item_021-0', 't8_part2_item_021', 8, 104, 'طَوۡ', 'طَوۡ'),
('t8_part2_item_022-0', 't8_part2_item_022', 8, 105, 'طَیۡ', 'طَیۡ'),
('t8_part2_item_023-0', 't8_part2_item_023', 8, 106, 'ظَوۡ', 'ظَوۡ'),
('t8_part2_item_024-0', 't8_part2_item_024', 8, 107, 'ظَیۡ', 'ظَیۡ'),
('t8_part2_item_025-0', 't8_part2_item_025', 8, 108, 'لَوۡ', 'لَوۡ'),
('t8_part2_item_026-0', 't8_part2_item_026', 8, 109, 'لَیۡ', 'لَیۡ'),
('t8_part2_item_027-0', 't8_part2_item_027', 8, 110, 'نَوۡ', 'نَوۡ'),
('t8_part2_item_028-0', 't8_part2_item_028', 8, 111, 'نَیۡ', 'نَیۡ'),
('t8_part2_item_029-0', 't8_part2_item_029', 8, 112, 'اَوۡ', 'اَوۡ'),
('t8_part2_item_030-0', 't8_part2_item_030', 8, 113, 'اَیۡ', 'اَیۡ'),
('t8_p2_item_031-0', 't8_p2_item_031', 8, 114, 'بَوۡ', 'بَوۡ'),
('t8_p2_item_032-0', 't8_p2_item_032', 8, 115, 'بَیۡ', 'بَیۡ'),
('t8_p2_item_033-0', 't8_p2_item_033', 8, 116, 'جَوۡ', 'جَوۡ'),
('t8_p2_item_034-0', 't8_p2_item_034', 8, 117, 'جَیۡ', 'جَیۡ'),
('t8_p2_item_035-0', 't8_p2_item_035', 8, 118, 'حَوۡ', 'حَوۡ'),
('t8_p2_item_036-0', 't8_p2_item_036', 8, 119, 'حَیۡ', 'حَیۡ'),
('t8_p2_item_037-0', 't8_p2_item_037', 8, 120, 'خَوۡ', 'خَوۡ'),
('t8_p2_item_038-0', 't8_p2_item_038', 8, 121, 'خَیۡ', 'خَیۡ'),
('t8_p2_item_039-0', 't8_p2_item_039', 8, 122, 'عَوۡ', 'عَوۡ'),
('t8_p2_item_040-0', 't8_p2_item_040', 8, 123, 'عَیۡ', 'عَیۡ'),
('t8_p2_item_041-0', 't8_p2_item_041', 8, 124, 'غَوۡ', 'غَوۡ'),
('t8_p2_item_042-0', 't8_p2_item_042', 8, 125, 'غَیۡ', 'غَیۡ'),
('t8_p2_item_043-0', 't8_p2_item_043', 8, 126, 'فَوۡ', 'فَوۡ'),
('t8_p2_item_044-0', 't8_p2_item_044', 8, 127, 'فَیۡ', 'فَیۡ'),
('t8_p2_item_045-0', 't8_p2_item_045', 8, 128, 'قَوۡ', 'قَوۡ'),
('t8_p2_item_046-0', 't8_p2_item_046', 8, 129, 'قَیۡ', 'قَیۡ'),
('t8_p2_item_047-0', 't8_p2_item_047', 8, 130, 'گَوۡ', 'گَوۡ'),
('t8_p2_item_048-0', 't8_p2_item_048', 8, 131, 'گَیۡ', 'گَیۡ'),
('t8_p2_item_049-0', 't8_p2_item_049', 8, 132, 'مَوۡ', 'مَوۡ'),
('t8_p2_item_050-0', 't8_p2_item_050', 8, 133, 'مَیۡ', 'مَیۡ'),
('t8_p2_item_051-0', 't8_p2_item_051', 8, 134, 'وَوۡ', 'وَوۡ'),
('t8_p2_item_052-0', 't8_p2_item_052', 8, 135, 'وَیۡ', 'وَیۡ'),
('t8_p2_item_053-0', 't8_p2_item_053', 8, 136, 'هَوۡ', 'هَوۡ'),
('t8_p2_item_054-0', 't8_p2_item_054', 8, 137, 'هَیۡ', 'هَیۡ'),
('t8_p2_item_055-0', 't8_p2_item_055', 8, 138, 'یَوۡ', 'یَوۡ'),
('t8_p2_item_056-0', 't8_p2_item_056', 8, 139, 'یَیۡ', 'یَیۡ'),
('t9_item_001-0', 't9_item_001', 9, 0, 'اٰمَنَ', 'اٰمَنَ'),
('t9_item_002-0', 't9_item_002', 9, 1, 'اٰوٰى', 'اٰوٰى'),
('t9_item_003-0', 't9_item_003', 9, 2, 'اٰنِيَةٍ', 'اٰنِيَةٍ'),
('t9_item_004-0', 't9_item_004', 9, 3, 'إِلٰفِ', 'إِلٰفِ'),
('t9_item_005-0', 't9_item_005', 9, 4, 'أَيْنَ', 'أَيْنَ'),
('t9_item_006-0', 't9_item_006', 9, 5, 'بِهٖ', 'بِهٖ'),
('t9_item_007-0', 't9_item_007', 9, 6, 'جَآءَ', 'جَآءَ'),
('t9_item_008-0', 't9_item_008', 9, 7, 'جَآءِيًّا', 'جَآءِيًّا'),
('t9_item_009-0', 't9_item_009', 9, 8, 'جُوْعٍ', 'جُوْعٍ'),
('t9_item_010-0', 't9_item_010', 9, 9, 'خَوْفٍ', 'خَوْفٍ'),
('t9_item_011-0', 't9_item_011', 9, 10, 'خَيْرٌ', 'خَيْرٌ'),
('t9_item_012-0', 't9_item_012', 9, 11, 'دَاوٗدُ', 'دَاوٗدُ'),
('t9_item_013-0', 't9_item_013', 9, 12, 'ذٰلِكَ', 'ذٰلِكَ'),
('t9_item_014-0', 't9_item_014', 9, 13, 'رَضَوْا', 'رَضَوْا'),
('t9_item_015-0', 't9_item_015', 9, 14, 'شَآءَ', 'شَآءَ'),
('t9_item_016-0', 't9_item_016', 9, 15, 'مَلَكٍ', 'مَلَكٍ'),
('t9_item_017-0', 't9_item_017', 9, 16, 'شَىْءٍ', 'شَىْءٍ'),
('t9_item_018-0', 't9_item_018', 9, 17, 'طَغٰى', 'طَغٰى'),
('t9_item_019-0', 't9_item_019', 9, 18, 'طَغَوْا', 'طَغَوْا'),
('t9_item_020-0', 't9_item_020', 9, 19, 'طَيْرًا', 'طَيْرًا'),
('t9_item_021-0', 't9_item_021', 9, 20, 'عَادٍ', 'عَادٍ'),
('t9_item_022-0', 't9_item_022', 9, 21, 'عَلٰى', 'عَلٰى'),
('t9_item_023-0', 't9_item_023', 9, 22, 'عَيْنٌ', 'عَيْنٌ'),
('t9_item_024-0', 't9_item_024', 9, 23, 'فِيْهِ', 'فِيْهِ'),
('t9_item_025-0', 't9_item_025', 9, 24, 'قَالَ', 'قَالَ'),
('t9_item_026-0', 't9_item_026', 9, 25, 'قَوْلٌ', 'قَوْلٌ'),
('t9_item_027-0', 't9_item_027', 9, 26, 'كَانَ', 'كَانَ'),
('t9_item_028-0', 't9_item_028', 9, 27, 'كَيْدًا', 'كَيْدًا'),
('t9_item_029-0', 't9_item_029', 9, 28, 'كَيْفَ', 'كَيْفَ'),
('t9_item_030-0', 't9_item_030', 9, 29, 'لَوْحٍ', 'لَوْحٍ'),
('t9_item_031-0', 't9_item_031', 9, 30, 'لَيْسَ', 'لَيْسَ'),
('t9_item_032-0', 't9_item_032', 9, 31, 'مَالًا', 'مَالًا'),
('t9_item_033-0', 't9_item_033', 9, 32, 'نَارًا', 'نَارًا'),
('t9_item_034-0', 't9_item_034', 9, 33, 'مَآءً', 'مَآءً'),
('t9_item_035-0', 't9_item_035', 9, 34, 'وَيْلٌ', 'وَيْلٌ'),
('t9_item_036-0', 't9_item_036', 9, 35, 'يَوْمٍ', 'يَوْمٍ'),
('t9_item_037-0', 't9_item_037', 9, 36, 'يَرَهٗ', 'يَرَهٗ'),
('t9_item_038-0', 't9_item_038', 9, 37, 'حَاسِدٍ', 'حَاسِدٍ'),
('t9_item_039-0', 't9_item_039', 9, 38, 'حَافِظٌ', 'حَافِظٌ'),
('t9_item_040-0', 't9_item_040', 9, 39, 'دَافِقٍ', 'دَافِقٍ'),
('t9_item_041-0', 't9_item_041', 9, 40, 'شَاهِدٍ', 'شَاهِدٍ'),
('t9_item_042-0', 't9_item_042', 9, 41, 'عَابِدٌ', 'عَابِدٌ'),
('t9_item_043-0', 't9_item_043', 9, 42, 'عَآئِلًا', 'عَآئِلًا'),
('t9_item_044-0', 't9_item_044', 9, 43, 'غَاسِقٍ', 'غَاسِقٍ'),
('t9_item_045-0', 't9_item_045', 9, 44, 'نَاصِرٍ', 'نَاصِرٍ'),
('t9_item_046-0', 't9_item_046', 9, 45, 'وَالِدٍ', 'وَالِدٍ'),
('t9_item_047-0', 't9_item_047', 9, 46, 'أَعُوْذُ', 'أَعُوْذُ'),
('t9_item_048-0', 't9_item_048', 9, 47, 'أَكِيْدُ', 'أَكِيْدُ'),
('t9_item_049-0', 't9_item_049', 9, 48, 'يَخَافُ', 'يَخَافُ'),
('t9_item_050-0', 't9_item_050', 9, 49, 'يَدَهُ', 'يَدَهُ'),
('t9_item_051-0', 't9_item_051', 9, 50, 'يُقَالُ', 'يُقَالُ'),
('t9_item_052-0', 't9_item_052', 9, 51, 'تُرَابًا', 'تُرَابًا'),
('t9_item_053-0', 't9_item_053', 9, 52, 'حِسَابًا', 'حِسَابًا'),
('t9_item_054-0', 't9_item_054', 9, 53, 'سُبَاتًا', 'سُبَاتًا'),
('t9_item_055-0', 't9_item_055', 9, 54, 'سِرَاجًا', 'سِرَاجًا'),
('t9_item_056-0', 't9_item_056', 9, 55, 'سَلٰمٌ', 'سَلٰمٌ'),
('t9_item_057-0', 't9_item_057', 9, 56, 'شِدَادًا', 'شِدَادًا'),
('t9_item_058-0', 't9_item_058', 9, 57, 'شَرَابًا', 'شَرَابًا'),
('t9_item_059-0', 't9_item_059', 9, 58, 'صَوَابًا', 'صَوَابًا'),
('t9_item_060-0', 't9_item_060', 9, 59, 'طَعَامٍ', 'طَعَامٍ'),
('t9_item_061-0', 't9_item_061', 9, 60, 'عَذَابٌ', 'عَذَابٌ'),
('t9_item_062-0', 't9_item_062', 9, 61, 'عَطَآءً', 'عَطَآءً'),
('t9_item_063-0', 't9_item_063', 9, 62, 'غُثَآءً', 'غُثَآءً'),
('t9_item_064-0', 't9_item_064', 9, 63, 'كُتُبًا', 'كُتُبًا'),
('t9_item_065-0', 't9_item_065', 9, 64, 'كِرَامًا', 'كِرَامًا'),
('t9_item_066-0', 't9_item_066', 9, 65, 'لِبَاسًا', 'لِبَاسًا'),
('t9_item_067-0', 't9_item_067', 9, 66, 'لِسَانًا', 'لِسَانًا'),
('t9_item_068-0', 't9_item_068', 9, 67, 'مَاَبًا', 'مَاَبًا'),
('t9_item_069-0', 't9_item_069', 9, 68, 'مَتَاعًا', 'مَتَاعًا'),
('t9_item_070-0', 't9_item_070', 9, 69, 'مُطَاعٍ', 'مُطَاعٍ'),
('t9_item_071-0', 't9_item_071', 9, 70, 'مَعَاشًا', 'مَعَاشًا'),
('t9_item_072-0', 't9_item_072', 9, 71, 'مَفَازًا', 'مَفَازًا'),
('t9_item_073-0', 't9_item_073', 9, 72, 'مِهٰدًا', 'مِهٰدًا'),
('t9_item_074-0', 't9_item_074', 9, 73, 'نَبَاتًا', 'نَبَاتًا'),
('t9_item_075-0', 't9_item_075', 9, 74, 'وَفَاقًا', 'وَفَاقًا'),
('t9_item_076-0', 't9_item_076', 9, 75, 'ثُبُوْرًا', 'ثُبُوْرًا'),
('t9_item_077-0', 't9_item_077', 9, 76, 'رَسُوْلٍ', 'رَسُوْلٍ'),
('t9_item_078-0', 't9_item_078', 9, 77, 'شُهُوْدٌ', 'شُهُوْدٌ'),
('t9_item_079-0', 't9_item_079', 9, 78, 'قُعُوْدٌ', 'قُعُوْدٌ'),
('t9_item_080-0', 't9_item_080', 9, 79, 'وُجُوْهٌ', 'وُجُوْهٌ'),
('t9_item_081-0', 't9_item_081', 9, 80, 'أَثِيْمٍ', 'أَثِيْمٍ'),
('t9_item_082-0', 't9_item_082', 9, 81, 'أَلِيْمٍ', 'أَلِيْمٍ'),
('t9_item_083-0', 't9_item_083', 9, 82, 'بَصِيْرًا', 'بَصِيْرًا'),
('t9_item_084-0', 't9_item_084', 9, 83, 'خَبِيْرًا', 'خَبِيْرًا'),
('t9_item_085-0', 't9_item_085', 9, 84, 'رَحِيْقٍ', 'رَحِيْقٍ'),
('t9_item_086-0', 't9_item_086', 9, 85, 'شَهِيْدٌ', 'شَهِيْدٌ'),
('t9_item_087-0', 't9_item_087', 9, 86, 'عَظِيْمٌ', 'عَظِيْمٌ'),
('t9_item_088-0', 't9_item_088', 9, 87, 'قَرِيْبًا', 'قَرِيْبًا'),
('t9_item_089-0', 't9_item_089', 9, 88, 'كَرِيْمٍ', 'كَرِيْمٍ'),
('t9_item_090-0', 't9_item_090', 9, 89, 'مَجِيْدٌ', 'مَجِيْدٌ'),
('t9_item_091-0', 't9_item_091', 9, 90, 'مُحِيْطٌ', 'مُحِيْطٌ'),
('t9_item_092-0', 't9_item_092', 9, 91, 'نَعِيْمٍ', 'نَعِيْمٍ'),
('t9_item_093-0', 't9_item_093', 9, 92, 'يَتِيْمًا', 'يَتِيْمًا'),
('t9_item_094-0', 't9_item_094', 9, 93, 'يَسِيْرًا', 'يَسِيْرًا'),
('t9_item_095-0', 't9_item_095', 9, 94, 'رُوَيْدًا', 'رُوَيْدًا'),
('t9_item_096-0', 't9_item_096', 9, 95, 'قُرَيْشٍ', 'قُرَيْشٍ'),
('t9_item_097-0', 't9_item_097', 9, 96, 'عَيْشَةٍ', 'عَيْشَةٍ'),
('t9_item_098-0', 't9_item_098', 9, 97, 'مَوْءُۥدَةٌ', 'مَوْءُۥدَةٌ'),
('t9_item_099-0', 't9_item_099', 9, 98, 'مَوْضُوْعَةٌ', 'مَوْضُوْعَةٌ'),
('t9_item_100-0', 't9_item_100', 9, 99, 'مَوَازِيْنُهُ', 'مَوَازِيْنُهُ'),
('t9_item_101-0', 't9_item_101', 9, 100, 'يَوْمَئِذٍ', 'يَوْمَئِذٍ'),
('t10_item_001-0', 't10_item_001', 10, 0, 'اَبۡ', 'اَبۡ'),
('t10_item_002-0', 't10_item_002', 10, 1, 'اِبۡ', 'اِبۡ'),
('t10_item_003-0', 't10_item_003', 10, 2, 'اُبۡ', 'اُبۡ'),
('t10_item_004-0', 't10_item_004', 10, 3, 'اَتۡ', 'اَتۡ'),
('t10_item_005-0', 't10_item_005', 10, 4, 'اِتۡ', 'اِتۡ'),
('t10_item_006-0', 't10_item_006', 10, 5, 'اُتۡ', 'اُتۡ'),
('t10_item_007-0', 't10_item_007', 10, 6, 'اَثۡ', 'اَثۡ'),
('t10_item_008-0', 't10_item_008', 10, 7, 'اِثۡ', 'اِثۡ'),
('t10_item_009-0', 't10_item_009', 10, 8, 'اُثۡ', 'اُثۡ'),
('t10_item_010-0', 't10_item_010', 10, 9, 'اَجۡ', 'اَجۡ'),
('t10_item_011-0', 't10_item_011', 10, 10, 'اِجۡ', 'اِجۡ'),
('t10_item_012-0', 't10_item_012', 10, 11, 'اُجۡ', 'اُجۡ'),
('t10_item_013-0', 't10_item_013', 10, 12, 'اَحۡ', 'اَحۡ'),
('t10_item_014-0', 't10_item_014', 10, 13, 'اِحۡ', 'اِحۡ'),
('t10_item_015-0', 't10_item_015', 10, 14, 'اُحۡ', 'اُحۡ'),
('t10_item_016-0', 't10_item_016', 10, 15, 'اَخۡ', 'اَخۡ'),
('t10_item_017-0', 't10_item_017', 10, 16, 'اِخۡ', 'اِخۡ'),
('t10_item_018-0', 't10_item_018', 10, 17, 'اُخۡ', 'اُخۡ'),
('t10_item_019-0', 't10_item_019', 10, 18, 'اَدۡ', 'اَدۡ'),
('t10_item_020-0', 't10_item_020', 10, 19, 'اِدۡ', 'اِدۡ'),
('t10_item_021-0', 't10_item_021', 10, 20, 'اُدۡ', 'اُدۡ'),
('t10_item_022-0', 't10_item_022', 10, 21, 'اَذۡ', 'اَذۡ'),
('t10_item_023-0', 't10_item_023', 10, 22, 'اِذۡ', 'اِذۡ'),
('t10_item_024-0', 't10_item_024', 10, 23, 'اُذۡ', 'اُذۡ'),
('t10_item_025-0', 't10_item_025', 10, 24, 'اَرۡ', 'اَرۡ'),
('t10_item_026-0', 't10_item_026', 10, 25, 'اِرۡ', 'اِرۡ'),
('t10_item_027-0', 't10_item_027', 10, 26, 'اُرۡ', 'اُرۡ'),
('t10_item_028-0', 't10_item_028', 10, 27, 'اَزۡ', 'اَزۡ'),
('t10_item_029-0', 't10_item_029', 10, 28, 'اِزۡ', 'اِزۡ'),
('t10_item_030-0', 't10_item_030', 10, 29, 'اُزۡ', 'اُزۡ'),
('t10_item_031-0', 't10_item_031', 10, 30, 'اَسۡ', 'اَسۡ'),
('t10_item_032-0', 't10_item_032', 10, 31, 'اِسۡ', 'اِسۡ'),
('t10_item_033-0', 't10_item_033', 10, 32, 'اُسۡ', 'اُسۡ'),
('t10_item_034-0', 't10_item_034', 10, 33, 'اَشۡ', 'اَشۡ'),
('t10_item_035-0', 't10_item_035', 10, 34, 'اِشۡ', 'اِشۡ'),
('t10_item_036-0', 't10_item_036', 10, 35, 'اُشۡ', 'اُشۡ'),
('t10_item_037-0', 't10_item_037', 10, 36, 'اَصۡ', 'اَصۡ'),
('t10_item_038-0', 't10_item_038', 10, 37, 'اِصۡ', 'اِصۡ'),
('t10_item_039-0', 't10_item_039', 10, 38, 'اُصۡ', 'اُصۡ'),
('t10_item_040-0', 't10_item_040', 10, 39, 'اَضۡ', 'اَضۡ'),
('t10_item_041-0', 't10_item_041', 10, 40, 'اِضۡ', 'اِضۡ'),
('t10_item_042-0', 't10_item_042', 10, 41, 'اُضۡ', 'اُضۡ'),
('t10_item_043-0', 't10_item_043', 10, 42, 'اَطۡ', 'اَطۡ'),
('t10_item_044-0', 't10_item_044', 10, 43, 'اِطۡ', 'اِطۡ'),
('t10_item_045-0', 't10_item_045', 10, 44, 'اُطۡ', 'اُطۡ'),
('t10_item_046-0', 't10_item_046', 10, 45, 'اَظۡ', 'اَظۡ'),
('t10_item_047-0', 't10_item_047', 10, 46, 'اِظۡ', 'اِظۡ'),
('t10_item_048-0', 't10_item_048', 10, 47, 'اُظۡ', 'اُظۡ'),
('takhti_11/takhti11_page_1/r01_c01-0', 'takhti_11/takhti11_page_1/r01_c01', 11, 0, 'أَنۡتَ', 'أَنۡتَ'),
('takhti_11/takhti11_page_1/r01_c02-0', 'takhti_11/takhti11_page_1/r01_c02', 11, 1, 'اِهۡدِ', 'اِهۡدِ'),
('takhti_11/takhti11_page_1/r01_c03-0', 'takhti_11/takhti11_page_1/r01_c03', 11, 2, 'بَعۡدُ', 'بَعۡدُ'),
('takhti_11/takhti11_page_1/r01_c04-0', 'takhti_11/takhti11_page_1/r01_c04', 11, 3, 'بَطۡشَ', 'بَطۡشَ'),
('takhti_11/takhti11_page_1/r01_c05-0', 'takhti_11/takhti11_page_1/r01_c05', 11, 4, 'سَعَى', 'سَعَى'),
('takhti_11/takhti11_page_1/r02_c01-0', 'takhti_11/takhti11_page_1/r02_c01', 11, 5, 'كُنۡتَ', 'كُنۡتَ'),
('takhti_11/takhti11_page_1/r02_c02-0', 'takhti_11/takhti11_page_1/r02_c02', 11, 6, 'لَسۡتَ', 'لَسۡتَ'),
('takhti_11/takhti11_page_1/r02_c03-0', 'takhti_11/takhti11_page_1/r02_c03', 11, 7, 'أَمۡرُ', 'أَمۡرُ'),
('takhti_11/takhti11_page_1/r02_c04-0', 'takhti_11/takhti11_page_1/r02_c04', 11, 8, 'بَرۡدًا', 'بَرۡدًا'),
('takhti_11/takhti11_page_1/r02_c05-0', 'takhti_11/takhti11_page_1/r02_c05', 11, 9, 'جَمۡعًا', 'جَمۡعًا'),
('takhti_11/takhti11_page_1/r03_c01-0', 'takhti_11/takhti11_page_1/r03_c01', 11, 10, 'جَبَلٌ', 'جَبَلٌ'),
('takhti_11/takhti11_page_1/r03_c02-0', 'takhti_11/takhti11_page_1/r03_c02', 11, 11, 'خُسۡرٍ', 'خُسۡرٍ'),
('takhti_11/takhti11_page_1/r03_c03-0', 'takhti_11/takhti11_page_1/r03_c03', 11, 12, 'خَلۡقًا', 'خَلۡقًا'),
('takhti_11/takhti11_page_1/r03_c04-0', 'takhti_11/takhti11_page_1/r03_c04', 11, 13, 'سَبۡحًا', 'سَبۡحًا'),
('takhti_11/takhti11_page_1/r03_c05-0', 'takhti_11/takhti11_page_1/r03_c05', 11, 14, 'سَبۡقًا', 'سَبۡقًا'),
('takhti_11/takhti11_page_2/r01_c01-0', 'takhti_11/takhti11_page_2/r01_c01', 11, 15, 'شَانٍ', 'شَانٍ'),
('takhti_11/takhti11_page_2/r01_c02-0', 'takhti_11/takhti11_page_2/r01_c02', 11, 16, 'صُبۡحًا', 'صُبۡحًا'),
('takhti_11/takhti11_page_2/r01_c03-0', 'takhti_11/takhti11_page_2/r01_c03', 11, 17, 'ضَبۡحًا', 'ضَبۡحًا'),
('takhti_11/takhti11_page_2/r01_c04-0', 'takhti_11/takhti11_page_2/r01_c04', 11, 18, 'عَبۡدًا', 'عَبۡدًا'),
('takhti_11/takhti11_page_2/r02_c01-0', 'takhti_11/takhti11_page_2/r02_c01', 11, 19, 'عَدَنٍ', 'عَدَنٍ'),
('takhti_11/takhti11_page_2/r02_c02-0', 'takhti_11/takhti11_page_2/r02_c02', 11, 20, 'عَشۡرٍ', 'عَشۡرٍ'),
('takhti_11/takhti11_page_2/r02_c03-0', 'takhti_11/takhti11_page_2/r02_c03', 11, 21, 'عَصۡفٍ', 'عَصۡفٍ'),
('takhti_11/takhti11_page_2/r02_c04-0', 'takhti_11/takhti11_page_2/r02_c04', 11, 22, 'غَرَقًا', 'غَرَقًا'),
('takhti_11/takhti11_page_2/r02_c05-0', 'takhti_11/takhti11_page_2/r02_c05', 11, 23, 'غَلَبًا', 'غَلَبًا'),
('takhti_11/takhti11_page_2/r03_c01-0', 'takhti_11/takhti11_page_2/r03_c01', 11, 24, 'فَصۡلٍ', 'فَصۡلٍ'),
('takhti_11/takhti11_page_2/r03_c02-0', 'takhti_11/takhti11_page_2/r03_c02', 11, 25, 'قَدۡحًا', 'قَدۡحًا'),
('takhti_11/takhti11_page_2/r03_c03-0', 'takhti_11/takhti11_page_2/r03_c03', 11, 26, 'قَضۡبًا', 'قَضۡبًا'),
('takhti_11/takhti11_page_2/r03_c04-0', 'takhti_11/takhti11_page_2/r03_c04', 11, 27, 'كَأۡسًا', 'كَأۡسًا'),
('takhti_11/takhti11_page_2/r03_c05-0', 'takhti_11/takhti11_page_2/r03_c05', 11, 28, 'كَدۡحًا', 'كَدۡحًا'),
('takhti_11/takhti11_page_2/r04_c01-0', 'takhti_11/takhti11_page_2/r04_c01', 11, 29, 'لَغۡوًا', 'لَغۡوًا'),
('takhti_11/takhti11_page_2/r04_c02-0', 'takhti_11/takhti11_page_2/r04_c02', 11, 30, 'مِسۡكٌ', 'مِسۡكٌ'),
('takhti_11/takhti11_page_2/r04_c03-0', 'takhti_11/takhti11_page_2/r04_c03', 11, 31, 'نَخۡلًا', 'نَخۡلًا'),
('takhti_11/takhti11_page_2/r04_c04-0', 'takhti_11/takhti11_page_2/r04_c04', 11, 32, 'نَشۡطًا', 'نَشۡطًا'),
('takhti_11/takhti11_page_2/r04_c05-0', 'takhti_11/takhti11_page_2/r04_c05', 11, 33, 'نَفۡسٍ', 'نَفۡسٍ'),
('takhti_11/takhti11_page_3/r01_c01-0', 'takhti_11/takhti11_page_3/r01_c01', 11, 34, 'نَقۡعًا', 'نَقۡعًا'),
('takhti_11/takhti11_page_3/r01_c02-0', 'takhti_11/takhti11_page_3/r01_c02', 11, 35, 'يُسۡرًا', 'يُسۡرًا'),
('takhti_11/takhti11_page_3/r01_c03-0', 'takhti_11/takhti11_page_3/r01_c03', 11, 36, 'اَبۡقٰى', 'اَبۡقٰى'),
('takhti_11/takhti11_page_3/r01_c04-0', 'takhti_11/takhti11_page_3/r01_c04', 11, 37, 'تَرۡضٰى', 'تَرۡضٰى'),
('takhti_11/takhti11_page_3/r01_c05-0', 'takhti_11/takhti11_page_3/r01_c05', 11, 38, 'تَنۡسٰى', 'تَنۡسٰى'),
('takhti_11/takhti11_page_3/r02_c01-0', 'takhti_11/takhti11_page_3/r02_c01', 11, 39, 'يَخۡشٰى', 'يَخۡشٰى'),
('takhti_11/takhti11_page_3/r02_c02-0', 'takhti_11/takhti11_page_3/r02_c02', 11, 40, 'يَسۡعٰى', 'يَسۡعٰى'),
('takhti_11/takhti11_page_3/r02_c03-0', 'takhti_11/takhti11_page_3/r02_c03', 11, 41, 'يَتۡلُوا', 'يَتۡلُوا'),
('takhti_11/takhti11_page_3/r02_c04-0', 'takhti_11/takhti11_page_3/r02_c04', 11, 42, 'اُدۡعُوا', 'اُدۡعُوا'),
('takhti_11/takhti11_page_3/r02_c05-0', 'takhti_11/takhti11_page_3/r02_c05', 11, 43, 'تَجۡرِي', 'تَجۡرِي'),
('takhti_11/takhti11_page_3/r03_c01-0', 'takhti_11/takhti11_page_3/r03_c01', 11, 44, 'يَهۡدِي', 'يَهۡدِي'),
('takhti_11/takhti11_page_3/r03_c02-0', 'takhti_11/takhti11_page_3/r03_c02', 11, 45, 'يَغۡنِي', 'يَغۡنِي'),
('takhti_11/takhti11_page_3/r03_c03-0', 'takhti_11/takhti11_page_3/r03_c03', 11, 46, 'اَلۡقَتۡ', 'اَلۡقَتۡ'),
('takhti_11/takhti11_page_3/r03_c04-0', 'takhti_11/takhti11_page_3/r03_c04', 11, 47, 'اَمۡهَلۡ', 'اَمۡهَلۡ'),
('takhti_11/takhti11_page_3/r03_c05-0', 'takhti_11/takhti11_page_3/r03_c05', 11, 48, 'اِقۡرَأۡ', 'اِقۡرَأۡ'),
('takhti_11/takhti11_page_4/r01_c01-0', 'takhti_11/takhti11_page_4/r01_c01', 11, 49, 'فَارۡغَبۡ', 'فَارۡغَبۡ'),
('takhti_11/takhti11_page_4/r01_c02-0', 'takhti_11/takhti11_page_4/r01_c02', 11, 50, 'فَانۡصَبۡ', 'فَانۡصَبۡ'),
('takhti_11/takhti11_page_4/r01_c03-0', 'takhti_11/takhti11_page_4/r01_c03', 11, 51, 'وَانۡحَرۡ', 'وَانۡحَرۡ'),
('takhti_11/takhti11_page_4/r01_c04-0', 'takhti_11/takhti11_page_4/r01_c04', 11, 52, 'اَخۡرَجَ', 'اَخۡرَجَ'),
('takhti_11/takhti11_page_4/r02_c01-0', 'takhti_11/takhti11_page_4/r02_c01', 11, 53, 'اَرۡسَلَ', 'اَرۡسَلَ'),
('takhti_11/takhti11_page_4/r02_c02-0', 'takhti_11/takhti11_page_4/r02_c02', 11, 54, 'اَغۡطَشَ', 'اَغۡطَشَ'),
('takhti_11/takhti11_page_4/r02_c03-0', 'takhti_11/takhti11_page_4/r02_c03', 11, 55, 'اَفۡلَحَ', 'اَفۡلَحَ'),
('takhti_11/takhti11_page_4/r02_c04-0', 'takhti_11/takhti11_page_4/r02_c04', 11, 56, 'اَكۡرَمَ', 'اَكۡرَمَ'),
('takhti_11/takhti11_page_4/r03_c01-0', 'takhti_11/takhti11_page_4/r03_c01', 11, 57, 'اَلۡهَمَ', 'اَلۡهَمَ'),
('takhti_11/takhti11_page_4/r03_c02-0', 'takhti_11/takhti11_page_4/r03_c02', 11, 58, 'اَنۡشَرَ', 'اَنۡشَرَ'),
('takhti_11/takhti11_page_4/r03_c03-0', 'takhti_11/takhti11_page_4/r03_c03', 11, 59, 'اَنۡقَضَ', 'اَنۡقَضَ'),
('takhti_11/takhti11_page_4/r03_c04-0', 'takhti_11/takhti11_page_4/r03_c04', 11, 60, 'دَمۡدَمَ', 'دَمۡدَمَ'),
('takhti_11/takhti11_page_4/r04_c01-0', 'takhti_11/takhti11_page_4/r04_c01', 11, 61, 'عَسۡعَسَ', 'عَسۡعَسَ'),
('takhti_11/takhti11_page_4/r04_c02-0', 'takhti_11/takhti11_page_4/r04_c02', 11, 62, 'اَعۡبُدُ', 'اَعۡبُدُ'),
('takhti_11/takhti11_page_4/r04_c03-0', 'takhti_11/takhti11_page_4/r04_c03', 11, 63, 'نَعۡبُدُ', 'نَعۡبُدُ'),
('takhti_11/takhti11_page_4/r04_c04-0', 'takhti_11/takhti11_page_4/r04_c04', 11, 64, 'يَخۡرُجُ', 'يَخۡرُجُ'),
('takhti_11/takhti11_page_4/r05_c01-0', 'takhti_11/takhti11_page_4/r05_c01', 11, 65, 'يَحۡسَبُ', 'يَحۡسَبُ'),
('takhti_11/takhti11_page_4/r05_c02-0', 'takhti_11/takhti11_page_4/r05_c02', 11, 66, 'يَشۡرَبُ', 'يَشۡرَبُ'),
('takhti_11/takhti11_page_4/r05_c03-0', 'takhti_11/takhti11_page_4/r05_c03', 11, 67, 'يَشۡهَدُ', 'يَشۡهَدُ'),
('takhti_11/takhti11_page_4/r05_c04-0', 'takhti_11/takhti11_page_4/r05_c04', 11, 68, 'تَرۡهَقُ', 'تَرۡهَقُ'),
('takhti_11/takhti11_page_5/r01_c01-0', 'takhti_11/takhti11_page_5/r01_c01', 11, 69, 'يَحۡسَبُ', 'يَحۡسَبُ'),
('takhti_11/takhti11_page_5/r01_c02-0', 'takhti_11/takhti11_page_5/r01_c02', 11, 70, 'يَشۡرَبُ', 'يَشۡرَبُ'),
('takhti_11/takhti11_page_5/r01_c03-0', 'takhti_11/takhti11_page_5/r01_c03', 11, 71, 'يَشۡهَدُ', 'يَشۡهَدُ'),
('takhti_11/takhti11_page_5/r01_c04-0', 'takhti_11/takhti11_page_5/r01_c04', 11, 72, 'تَرۡهَقُ', 'تَرۡهَقُ'),
('takhti_11/takhti11_page_5/r02_c01-0', 'takhti_11/takhti11_page_5/r02_c01', 11, 73, 'تَعۡرِفُ', 'تَعۡرِفُ'),
('takhti_11/takhti11_page_5/r02_c02-0', 'takhti_11/takhti11_page_5/r02_c02', 11, 74, 'أُقۡسِمُ', 'أُقۡسِمُ'),
('takhti_11/takhti11_page_5/r02_c03-0', 'takhti_11/takhti11_page_5/r02_c03', 11, 75, 'يُبۡدِى', 'يُبۡدِى'),
('takhti_11/takhti11_page_5/r02_c04-0', 'takhti_11/takhti11_page_5/r02_c04', 11, 76, 'يَنۡفُخُ', 'يَنۡفُخُ'),
('takhti_11/takhti11_page_5/r03_c01-0', 'takhti_11/takhti11_page_5/r03_c01', 11, 77, 'يَنۡقَلِبُ', 'يَنۡقَلِبُ'),
('takhti_11/takhti11_page_5/r03_c02-0', 'takhti_11/takhti11_page_5/r03_c02', 11, 78, 'يُوَسۡوِسُ', 'يُوَسۡوِسُ'),
('takhti_11/takhti11_page_5/r03_c03-0', 'takhti_11/takhti11_page_5/r03_c03', 11, 79, 'ثَقُلَتۡ', 'ثَقُلَتۡ'),
('takhti_11/takhti11_page_5/r03_c04-0', 'takhti_11/takhti11_page_5/r03_c04', 11, 80, 'حُشِرَتۡ', 'حُشِرَتۡ'),
('takhti_11/takhti11_page_5/r04_c01-0', 'takhti_11/takhti11_page_5/r04_c01', 11, 81, 'سُطِحَتۡ', 'سُطِحَتۡ'),
('takhti_11/takhti11_page_5/r04_c02-0', 'takhti_11/takhti11_page_5/r04_c02', 11, 82, 'كُشِطَتۡ', 'كُشِطَتۡ'),
('takhti_11/takhti11_page_5/r04_c03-0', 'takhti_11/takhti11_page_5/r04_c03', 11, 83, 'نُشِرَتۡ', 'نُشِرَتۡ'),
('takhti_11/takhti11_page_5/r05_c01-0', 'takhti_11/takhti11_page_5/r05_c01', 11, 84, 'نُصِبَتۡ', 'نُصِبَتۡ'),
('takhti_11/takhti11_page_5/r05_c02-0', 'takhti_11/takhti11_page_5/r05_c02', 11, 85, 'أَثَرۡنَ', 'أَثَرۡنَ'),
('takhti_11/takhti11_page_5/r05_c03-0', 'takhti_11/takhti11_page_5/r05_c03', 11, 86, 'وَسَطۡنَ', 'وَسَطۡنَ'),
('takhti_11/takhti11_page_5/r05_c04-0', 'takhti_11/takhti11_page_5/r05_c04', 11, 87, 'فَرَغۡتَ', 'فَرَغۡتَ'),
('takhti_11/takhti11_page_5/r06_c01-0', 'takhti_11/takhti11_page_5/r06_c01', 11, 88, 'تَأۡتُونَ', 'تَأۡتُونَ'),
('takhti_11/takhti11_page_5/r06_c02-0', 'takhti_11/takhti11_page_5/r06_c02', 11, 89, 'يُسۡقَونَ', 'يُسۡقَونَ'),
('takhti_11/takhti11_page_5/r06_c03-0', 'takhti_11/takhti11_page_5/r06_c03', 11, 90, 'يَفۡعَلُونَ', 'يَفۡعَلُونَ'),
('takhti_11/takhti11_page_6/r01_c01-0', 'takhti_11/takhti11_page_6/r01_c01', 11, 91, 'يَعۡمَلُونَ', 'يَعۡمَلُونَ'),
('takhti_11/takhti11_page_6/r01_c02-0', 'takhti_11/takhti11_page_6/r01_c02', 11, 92, 'يَعۡلَمُونَ', 'يَعۡلَمُونَ'),
('takhti_11/takhti11_page_6/r01_c03-0', 'takhti_11/takhti11_page_6/r01_c03', 11, 93, 'يَضۡحَكُونَ', 'يَضۡحَكُونَ'),
('takhti_11/takhti11_page_6/r02_c01-0', 'takhti_11/takhti11_page_6/r02_c01', 11, 94, 'يَكۡسِبُونَ', 'يَكۡسِبُونَ'),
('takhti_11/takhti11_page_6/r02_c02-0', 'takhti_11/takhti11_page_6/r02_c02', 11, 95, 'يَدۡخُلُونَ', 'يَدۡخُلُونَ'),
('takhti_11/takhti11_page_6/r02_c03-0', 'takhti_11/takhti11_page_6/r02_c03', 11, 96, 'يَنۡظُرُونَ', 'يَنۡظُرُونَ'),
('takhti_11/takhti11_page_6/r03_c01-0', 'takhti_11/takhti11_page_6/r03_c01', 11, 97, 'تُعِيدُونَ', 'تُعِيدُونَ'),
('takhti_11/takhti11_page_6/r03_c02-0', 'takhti_11/takhti11_page_6/r03_c02', 11, 98, 'أَنۡعَمۡتَ', 'أَنۡعَمۡتَ'),
('takhti_11/takhti11_page_6/r03_c03-0', 'takhti_11/takhti11_page_6/r03_c03', 11, 99, 'أَنۡذَرۡنَا', 'أَنۡذَرۡنَا'),
('takhti_11/takhti11_page_6/r04_c01-0', 'takhti_11/takhti11_page_6/r04_c01', 11, 100, 'أَنۡزَلۡنَا', 'أَنۡزَلۡنَا'),
('takhti_11/takhti11_page_6/r04_c02-0', 'takhti_11/takhti11_page_6/r04_c02', 11, 101, 'خَلَقۡنَا', 'خَلَقۡنَا'),
('takhti_11/takhti11_page_6/r04_c03-0', 'takhti_11/takhti11_page_6/r04_c03', 11, 102, 'رَفَعۡنَا', 'رَفَعۡنَا'),
('takhti_11/takhti11_page_6/r04_c04-0', 'takhti_11/takhti11_page_6/r04_c04', 11, 103, 'وَضَعۡنَا', 'وَضَعۡنَا'),
('takhti_11/takhti11_page_6/r05_c01-0', 'takhti_11/takhti11_page_6/r05_c01', 11, 104, 'نُطۡفَةَ', 'نُطۡفَةَ'),
('takhti_11/takhti11_page_6/r05_c02-0', 'takhti_11/takhti11_page_6/r05_c02', 11, 105, 'عِبۡرَةَ', 'عِبۡرَةَ'),
('takhti_11/takhti11_page_6/r05_c03-0', 'takhti_11/takhti11_page_6/r05_c03', 11, 106, 'زَجۡرَةَ', 'زَجۡرَةَ'),
('takhti_11/takhti11_page_6/r05_c04-0', 'takhti_11/takhti11_page_6/r05_c04', 11, 107, 'تَذۡكِرَةَ', 'تَذۡكِرَةَ'),
('takhti_11/takhti11_page_7/r01_c01-0', 'takhti_11/takhti11_page_7/r01_c01', 11, 108, 'مُسۡفِرَةٌ', 'مُسۡفِرَةٌ'),
('takhti_11/takhti11_page_7/r01_c02-0', 'takhti_11/takhti11_page_7/r01_c02', 11, 109, 'مُؤۡصَدَةٌ', 'مُؤۡصَدَةٌ'),
('takhti_11/takhti11_page_7/r01_c03-0', 'takhti_11/takhti11_page_7/r01_c03', 11, 110, 'مَسۡغَبَةٍ', 'مَسۡغَبَةٍ'),
('takhti_11/takhti11_page_7/r02_c01-0', 'takhti_11/takhti11_page_7/r02_c01', 11, 111, 'مَقۡرَبَةٍ', 'مَقۡرَبَةٍ'),
('takhti_11/takhti11_page_7/r02_c02-0', 'takhti_11/takhti11_page_7/r02_c02', 11, 112, 'مَتۡرَبَةٍ', 'مَتۡرَبَةٍ'),
('takhti_11/takhti11_page_7/r02_c03-0', 'takhti_11/takhti11_page_7/r02_c03', 11, 113, 'تَضۡلِيلٍ', 'تَضۡلِيلٍ'),
('takhti_11/takhti11_page_7/r02_c04-0', 'takhti_11/takhti11_page_7/r02_c04', 11, 114, 'تَقۡوِيمٍ', 'تَقۡوِيمٍ'),
('takhti_11/takhti11_page_7/r03_c01-0', 'takhti_11/takhti11_page_7/r03_c01', 11, 115, 'تَكۡذِيبٍ', 'تَكۡذِيبٍ'),
('takhti_11/takhti11_page_7/r03_c02-0', 'takhti_11/takhti11_page_7/r03_c02', 11, 116, 'تَسۡنِيمٍ', 'تَسۡنِيمٍ'),
('takhti_11/takhti11_page_7/r03_c03-0', 'takhti_11/takhti11_page_7/r03_c03', 11, 117, 'مِسۡكِينًا', 'مِسۡكِينًا'),
('takhti_11/takhti11_page_7/r04_c01-0', 'takhti_11/takhti11_page_7/r04_c01', 11, 118, 'مَسۡنُونٍ', 'مَسۡنُونٍ'),
('takhti_11/takhti11_page_7/r04_c02-0', 'takhti_11/takhti11_page_7/r04_c02', 11, 119, 'مَحۡفُوظٍ', 'مَحۡفُوظٍ'),
('takhti_11/takhti11_page_7/r04_c03-0', 'takhti_11/takhti11_page_7/r04_c03', 11, 120, 'مَخۡتُومٍ', 'مَخۡتُومٍ'),
('takhti_11/takhti11_page_7/r04_c04-0', 'takhti_11/takhti11_page_7/r04_c04', 11, 121, 'مَسۡرُورًا', 'مَسۡرُورًا'),
('takhti_11/takhti11_page_7/r05_c01-0', 'takhti_11/takhti11_page_7/r05_c01', 11, 122, 'مَشۡهُودًا', 'مَشۡهُودًا'),
('takhti_11/takhti11_page_7/r05_c02-0', 'takhti_11/takhti11_page_7/r05_c02', 11, 123, 'أَبۡوَابًا', 'أَبۡوَابًا'),
('takhti_11/takhti11_page_7/r05_c03-0', 'takhti_11/takhti11_page_7/r05_c03', 11, 124, 'مَصۡفُوفَةً', 'مَصۡفُوفَةً'),
('takhti_11/takhti11_page_7/r05_c04-0', 'takhti_11/takhti11_page_7/r05_c04', 11, 125, 'أَزۡوَاجًا', 'أَزۡوَاجًا'),
('takhti_11/takhti11_page_7/r06_c01-0', 'takhti_11/takhti11_page_7/r06_c01', 11, 126, 'أَشۡتَاتًا', 'أَشۡتَاتًا'),
('takhti_11/takhti11_page_7/r06_c02-0', 'takhti_11/takhti11_page_7/r06_c02', 11, 127, 'أَطۡعَمَ', 'أَطۡعَمَ'),
('takhti_11/takhti11_page_7/r06_c03-0', 'takhti_11/takhti11_page_7/r06_c03', 11, 128, 'أَعۡنَابًا', 'أَعۡنَابًا'),
('takhti_11/takhti11_page_7/r06_c04-0', 'takhti_11/takhti11_page_7/r06_c04', 11, 129, 'أَفۡوَاجًا', 'أَفۡوَاجًا'),
('takhti_11/takhti11_page_7/r07_c01-0', 'takhti_11/takhti11_page_7/r07_c01', 11, 130, 'اَلۡفَافًا', 'اَلۡفَافًا'),
('takhti_11/takhti11_page_7/r07_c02-0', 'takhti_11/takhti11_page_7/r07_c02', 11, 131, 'قُرۡاٰنَ', 'قُرۡاٰنَ'),
('takhti_11/takhti11_page_7/r07_c03-0', 'takhti_11/takhti11_page_7/r07_c03', 11, 132, 'اَلۡحَمۡدُ', 'اَلۡحَمۡدُ'),
('takhti_11/takhti11_page_7/r07_c04-0', 'takhti_11/takhti11_page_7/r07_c04', 11, 133, 'وَالۡفَجۡرِ', 'وَالۡفَجۡرِ'),
('takhti_12/takhti12_page_1/r01_c01-0', 'takhti_12/takhti12_page_1/r01_c01', 12, 0, 'اَبَّ', 'اَبَّ'),
('takhti_12/takhti12_page_1/r01_c02-0', 'takhti_12/takhti12_page_1/r01_c02', 12, 1, 'اَبِّ', 'اَبِّ'),
('takhti_12/takhti12_page_1/r01_c03-0', 'takhti_12/takhti12_page_1/r01_c03', 12, 2, 'اَبُّ', 'اَبُّ'),
('takhti_12/takhti12_page_1/r01_c04-0', 'takhti_12/takhti12_page_1/r01_c04', 12, 3, 'اِبَّ', 'اِبَّ'),
('takhti_12/takhti12_page_1/r01_c05-0', 'takhti_12/takhti12_page_1/r01_c05', 12, 4, 'اِبِّ', 'اِبِّ'),
('takhti_12/takhti12_page_1/r02_c01-0', 'takhti_12/takhti12_page_1/r02_c01', 12, 5, 'اِبُّ', 'اِبُّ'),
('takhti_12/takhti12_page_1/r02_c02-0', 'takhti_12/takhti12_page_1/r02_c02', 12, 6, 'اُبَّ', 'اُبَّ'),
('takhti_12/takhti12_page_1/r02_c03-0', 'takhti_12/takhti12_page_1/r02_c03', 12, 7, 'اُبِّ', 'اُبِّ'),
('takhti_12/takhti12_page_1/r02_c04-0', 'takhti_12/takhti12_page_1/r02_c04', 12, 8, 'اُبُّ', 'اُبُّ'),
('takhti_12/takhti12_page_1/r02_c05-0', 'takhti_12/takhti12_page_1/r02_c05', 12, 9, 'اَبًّا', 'اَبًّا'),
('takhti_12/takhti12_page_1/r03_c01-0', 'takhti_12/takhti12_page_1/r03_c01', 12, 10, 'اَبٍّ', 'اَبٍّ'),
('takhti_12/takhti12_page_1/r03_c02-0', 'takhti_12/takhti12_page_1/r03_c02', 12, 11, 'اَبٌّ', 'اَبٌّ'),
('takhti_12/takhti12_page_1/r03_c03-0', 'takhti_12/takhti12_page_1/r03_c03', 12, 12, 'اِبًّا', 'اِبًّا'),
('takhti_12/takhti12_page_1/r03_c04-0', 'takhti_12/takhti12_page_1/r03_c04', 12, 13, 'اِبٍّ', 'اِبٍّ'),
('takhti_12/takhti12_page_1/r03_c05-0', 'takhti_12/takhti12_page_1/r03_c05', 12, 14, 'اِبٌّ', 'اِبٌّ'),
('takhti_12/takhti12_page_1/r04_c01-0', 'takhti_12/takhti12_page_1/r04_c01', 12, 15, 'اُبًّا', 'اُبًّا'),
('takhti_12/takhti12_page_1/r04_c02-0', 'takhti_12/takhti12_page_1/r04_c02', 12, 16, 'اُبٍّ', 'اُبٍّ'),
('takhti_12/takhti12_page_1/r04_c03-0', 'takhti_12/takhti12_page_1/r04_c03', 12, 17, 'اُبٌّ', 'اُبٌّ'),
('takhti_12/takhti12_page_2/r01_c01-0', 'takhti_12/takhti12_page_2/r01_c01', 12, 18, 'اَتَّ', 'اَتَّ'),
('takhti_12/takhti12_page_2/r01_c02-0', 'takhti_12/takhti12_page_2/r01_c02', 12, 19, 'اَتِّ', 'اَتِّ'),
('takhti_12/takhti12_page_2/r01_c03-0', 'takhti_12/takhti12_page_2/r01_c03', 12, 20, 'اَتُّ', 'اَتُّ'),
('takhti_12/takhti12_page_2/r01_c04-0', 'takhti_12/takhti12_page_2/r01_c04', 12, 21, 'اِتَّ', 'اِتَّ'),
('takhti_12/takhti12_page_2/r01_c05-0', 'takhti_12/takhti12_page_2/r01_c05', 12, 22, 'اِتِّ', 'اِتِّ'),
('takhti_12/takhti12_page_2/r02_c01-0', 'takhti_12/takhti12_page_2/r02_c01', 12, 23, 'اِتُّ', 'اِتُّ'),
('takhti_12/takhti12_page_2/r02_c02-0', 'takhti_12/takhti12_page_2/r02_c02', 12, 24, 'اُتَّ', 'اُتَّ'),
('takhti_12/takhti12_page_2/r02_c03-0', 'takhti_12/takhti12_page_2/r02_c03', 12, 25, 'اُتِّ', 'اُتِّ'),
('takhti_12/takhti12_page_2/r02_c04-0', 'takhti_12/takhti12_page_2/r02_c04', 12, 26, 'اُتُّ', 'اُتُّ'),
('takhti_12/takhti12_page_2/r02_c05-0', 'takhti_12/takhti12_page_2/r02_c05', 12, 27, 'اَتًّا', 'اَتًّا'),
('takhti_12/takhti12_page_2/r03_c01-0', 'takhti_12/takhti12_page_2/r03_c01', 12, 28, 'اَتٍّ', 'اَتٍّ'),
('takhti_12/takhti12_page_2/r03_c02-0', 'takhti_12/takhti12_page_2/r03_c02', 12, 29, 'اَتٌّ', 'اَتٌّ'),
('takhti_12/takhti12_page_2/r03_c03-0', 'takhti_12/takhti12_page_2/r03_c03', 12, 30, 'اِتًّا', 'اِتًّا'),
('takhti_12/takhti12_page_2/r03_c04-0', 'takhti_12/takhti12_page_2/r03_c04', 12, 31, 'اِتٍّ', 'اِتٍّ'),
('takhti_12/takhti12_page_2/r03_c05-0', 'takhti_12/takhti12_page_2/r03_c05', 12, 32, 'اِتٌّ', 'اِتٌّ'),
('takhti_12/takhti12_page_2/r04_c01-0', 'takhti_12/takhti12_page_2/r04_c01', 12, 33, 'اُتًّا', 'اُتًّا'),
('takhti_12/takhti12_page_2/r04_c02-0', 'takhti_12/takhti12_page_2/r04_c02', 12, 34, 'اُتٍّ', 'اُتٍّ'),
('takhti_12/takhti12_page_2/r04_c03-0', 'takhti_12/takhti12_page_2/r04_c03', 12, 35, 'اُتٌّ', 'اُتٌّ'),
('takhti_12/takhti12_page_3/r01_c01-0', 'takhti_12/takhti12_page_3/r01_c01', 12, 36, 'اَثَّ', 'اَثَّ'),
('takhti_12/takhti12_page_3/r01_c02-0', 'takhti_12/takhti12_page_3/r01_c02', 12, 37, 'اَثِّ', 'اَثِّ'),
('takhti_12/takhti12_page_3/r01_c03-0', 'takhti_12/takhti12_page_3/r01_c03', 12, 38, 'اَثُّ', 'اَثُّ'),
('takhti_12/takhti12_page_3/r01_c04-0', 'takhti_12/takhti12_page_3/r01_c04', 12, 39, 'اِثَّ', 'اِثَّ'),
('takhti_12/takhti12_page_3/r01_c05-0', 'takhti_12/takhti12_page_3/r01_c05', 12, 40, 'اِثِّ', 'اِثِّ'),
('takhti_12/takhti12_page_3/r02_c01-0', 'takhti_12/takhti12_page_3/r02_c01', 12, 41, 'اِثُّ', 'اِثُّ'),
('takhti_12/takhti12_page_3/r02_c02-0', 'takhti_12/takhti12_page_3/r02_c02', 12, 42, 'اُثَّ', 'اُثَّ'),
('takhti_12/takhti12_page_3/r02_c03-0', 'takhti_12/takhti12_page_3/r02_c03', 12, 43, 'اُثِّ', 'اُثِّ'),
('takhti_12/takhti12_page_3/r02_c04-0', 'takhti_12/takhti12_page_3/r02_c04', 12, 44, 'اُثُّ', 'اُثُّ'),
('takhti_12/takhti12_page_3/r02_c05-0', 'takhti_12/takhti12_page_3/r02_c05', 12, 45, 'اَثًّا', 'اَثًّا'),
('takhti_12/takhti12_page_3/r03_c01-0', 'takhti_12/takhti12_page_3/r03_c01', 12, 46, 'اَثٍّ', 'اَثٍّ'),
('takhti_12/takhti12_page_3/r03_c02-0', 'takhti_12/takhti12_page_3/r03_c02', 12, 47, 'اَثٌّ', 'اَثٌّ'),
('takhti_12/takhti12_page_3/r03_c03-0', 'takhti_12/takhti12_page_3/r03_c03', 12, 48, 'اِثًّا', 'اِثًّا'),
('takhti_12/takhti12_page_3/r03_c04-0', 'takhti_12/takhti12_page_3/r03_c04', 12, 49, 'اِثٍّ', 'اِثٍّ'),
('takhti_12/takhti12_page_3/r03_c05-0', 'takhti_12/takhti12_page_3/r03_c05', 12, 50, 'اِثٌّ', 'اِثٌّ'),
('takhti_12/takhti12_page_3/r04_c01-0', 'takhti_12/takhti12_page_3/r04_c01', 12, 51, 'اُثًّا', 'اُثًّا'),
('takhti_12/takhti12_page_3/r04_c02-0', 'takhti_12/takhti12_page_3/r04_c02', 12, 52, 'اُثٍّ', 'اُثٍّ'),
('takhti_12/takhti12_page_3/r04_c03-0', 'takhti_12/takhti12_page_3/r04_c03', 12, 53, 'اُثٌّ', 'اُثٌّ'),
('takhti_12/takhti12_page_4/r01_c01-0', 'takhti_12/takhti12_page_4/r01_c01', 12, 54, 'اَجَّ', 'اَجَّ'),
('takhti_12/takhti12_page_4/r01_c02-0', 'takhti_12/takhti12_page_4/r01_c02', 12, 55, 'اَجِّ', 'اَجِّ'),
('takhti_12/takhti12_page_4/r01_c03-0', 'takhti_12/takhti12_page_4/r01_c03', 12, 56, 'اَجُّ', 'اَجُّ'),
('takhti_12/takhti12_page_4/r01_c04-0', 'takhti_12/takhti12_page_4/r01_c04', 12, 57, 'اِجَّ', 'اِجَّ'),
('takhti_12/takhti12_page_4/r01_c05-0', 'takhti_12/takhti12_page_4/r01_c05', 12, 58, 'اِجِّ', 'اِجِّ'),
('takhti_12/takhti12_page_4/r02_c01-0', 'takhti_12/takhti12_page_4/r02_c01', 12, 59, 'اِجُّ', 'اِجُّ'),
('takhti_12/takhti12_page_4/r02_c02-0', 'takhti_12/takhti12_page_4/r02_c02', 12, 60, 'اُجَّ', 'اُجَّ'),
('takhti_12/takhti12_page_4/r02_c03-0', 'takhti_12/takhti12_page_4/r02_c03', 12, 61, 'اُجِّ', 'اُجِّ'),
('takhti_12/takhti12_page_4/r02_c04-0', 'takhti_12/takhti12_page_4/r02_c04', 12, 62, 'اُجُّ', 'اُجُّ'),
('takhti_12/takhti12_page_4/r02_c05-0', 'takhti_12/takhti12_page_4/r02_c05', 12, 63, 'اَجًّا', 'اَجًّا'),
('takhti_12/takhti12_page_4/r03_c01-0', 'takhti_12/takhti12_page_4/r03_c01', 12, 64, 'اَجٍّ', 'اَجٍّ'),
('takhti_12/takhti12_page_4/r03_c02-0', 'takhti_12/takhti12_page_4/r03_c02', 12, 65, 'اَجٌّ', 'اَجٌّ'),
('takhti_12/takhti12_page_4/r03_c03-0', 'takhti_12/takhti12_page_4/r03_c03', 12, 66, 'اِجًّا', 'اِجًّا'),
('takhti_12/takhti12_page_4/r03_c04-0', 'takhti_12/takhti12_page_4/r03_c04', 12, 67, 'اِجٍّ', 'اِجٍّ'),
('takhti_12/takhti12_page_4/r03_c05-0', 'takhti_12/takhti12_page_4/r03_c05', 12, 68, 'اِجٌّ', 'اِجٌّ'),
('takhti_12/takhti12_page_4/r04_c01-0', 'takhti_12/takhti12_page_4/r04_c01', 12, 69, 'اُجًّا', 'اُجًّا'),
('takhti_12/takhti12_page_4/r04_c02-0', 'takhti_12/takhti12_page_4/r04_c02', 12, 70, 'اُجٍّ', 'اُجٍّ'),
('takhti_12/takhti12_page_4/r04_c03-0', 'takhti_12/takhti12_page_4/r04_c03', 12, 71, 'اُجٌّ', 'اُجٌّ')
on conflict (id) do nothing;

-- SOURCE: 20260905075244_learning_forecast_and_history.sql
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

commit;
