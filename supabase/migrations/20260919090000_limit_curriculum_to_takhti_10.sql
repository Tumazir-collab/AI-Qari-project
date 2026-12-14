-- The learner curriculum now ends at Takhti 10. Preserve completed history,
-- but remove future assignments and active catalog data beyond that boundary.
delete from public.study_plan_items p
where p.takhti_number > 10
  and p.status in ('scheduled', 'rescheduled')
  and not exists (select 1 from public.lesson_sessions s where s.study_plan_item_id = p.id)
  and not exists (select 1 from public.recitation_attempts a where a.study_plan_item_id = p.id)
  and not exists (select 1 from public.qaida_item_progress i where i.study_plan_item_id = p.id)
  and not exists (select 1 from public.takhti_completions t where t.study_plan_item_id = p.id)
  and not exists (select 1 from public.study_session_checklists c where c.study_plan_item_id = p.id);

update public.children set current_takhti = 10 where current_takhti > 10;

-- Attempts retain their expected text and historical plan relationship.
update public.recitation_attempts
set practice_item_id = null
where practice_item_id in (
  select id from public.qaida_practice_items where takhti_number > 10
);

delete from public.qaida_practice_items where takhti_number > 10;
delete from public.qaida_lesson_items where takhti_number > 10;
update public.qaida_takhtis set is_active = false where takhti_number > 10;

-- Canonical corrections against the supplied reference images and
-- noorani_qaida.pdf (Takhti 9 words 14, 34, 64, and 87 checked on pp. 15-17).
-- Stable IDs and historical assessment snapshots are retained.
update public.qaida_practice_items as item
set display_text = correction.display_text,
    reference_text = correction.reference_text
from (values
  ('takhti_2/takhti2_page_1/r02_c03-0', 'لح', 'لَام حَاء'),
  ('takhti_2/takhti2_page_1/r03_c01-0', 'ک', 'كَاف'),
  ('takhti_2/takhti2_page_1/r03_c02-0', 'ك', 'كَاف'),
  ('takhti_2/takhti2_page_1/r03_c04-0', 'كب', 'كَاف بَاء'),
  ('takhti_2/takhti2_page_1/r04_c03-0', 'تكث', 'تَاء كَاف ثَاء'),
  ('takhti_2/takhti2_page_1/r07_c03-0', 'ثس', 'ثَاء سِين'),
  ('takhti_2/takhti2_page_1/r07_c05-0', 'تح', 'تَاء حَاء'),
  ('takhti_2/takhti2_page_2/r01_c01-0', 'نخ', 'نُون خَاء'),
  ('takhti_2/takhti2_page_2/r02_c05-0', 'يى', 'يَاء يَاء'),
  ('takhti_2/takhti2_page_2/r04_c03-0', 'ثثل', 'ثَاء ثَاء لَام'),
  ('takhti_2/takhti2_page_2/r05_c03-0', 'ثثن', 'ثَاء ثَاء نُون'),
  ('takhti_2/takhti2_page_2/r07_c05-0', 'بة', 'بَاء تَاء'),
  ('takhti_2/takhti2_page_2/r08_c03-0', 'نته', 'نُون تَاء هَاء'),
  ('takhti_2/takhti2_page_2/r09_c02-0', 'بہم', 'بَاء هَاء مِيم'),
  ('takhti_2/takhti2_page_2/r10_c01-0', 'خذ', 'خَاء ذَال'),
  ('takhti_2/takhti2_page_2/r10_c02-0', 'ر', 'رَاء'),
  ('takhti_2/takhti2_page_2/r10_c04-0', 'جر', 'جِيم رَاء'),
  ('takhti_2/takhti2_page_3/r04_c04-0', 'ء', 'هَمْزَة'),
  ('takhti_2/takhti2_page_3/r05_c01-0', 'غر', 'غَيْن رَاء'),
  ('takhti_2/takhti2_page_3/r05_c05-0', 'تغذ', 'تَاء غَيْن ذَال'),
  ('takhti_2/takhti2_page_3/r08_c03-0', 'مـ', 'مِيم'),
  ('takhti_2/takhti2_page_3/r09_c01-0', 'تمـ', 'تَاء مِيم'),
  ('takhti_2/takhti2_page_3/r09_c03-0', 'تمت', 'تَاء مِيم تَاء'),
  ('takhti_3/takhti3_page_1/r01_c01-0', 'الٓمّٓ', 'أَلِف لَام مِيم'),
  ('takhti_3/takhti3_page_1/r01_c02-0', 'الٓمّٓصٓ', 'أَلِف لَام مِيم صَاد'),
  ('takhti_3/takhti3_page_1/r01_c04-0', 'الٓمّٓرٰ', 'أَلِف لَام مِيم رَا'),
  ('takhti_3/takhti3_page_1/r02_c01-0', 'كٓهٰيٰعٓصٓ', 'كَاف هَا يَا عَيْن صَاد'),
  ('takhti_3/takhti3_page_1/r02_c03-0', 'طٰسٓمّٓ', 'طَا سِين مِيم'),
  ('takhti_3/takhti3_page_1/r04_c02-0', 'عٓسٓقٓ', 'عَيْن سِين قَاف'),
  ('takhti_5/takhti5_page_1/item_31-0', 'ةً', 'ةً'),
  ('takhti_6/takhti6_page_1/r01_c01-0', 'اَبَدًا', 'اَبَدًا'),
  ('takhti_6/takhti6_page_1/r01_c02-0', 'اَحَدٌ', 'اَحَدٌ'),
  ('takhti_6/takhti6_page_1/r01_c03-0', 'اَخَذَ', 'اَخَذَ'),
  ('takhti_6/takhti6_page_1/r01_c04-0', 'اَذِنَ', 'اَذِنَ'),
  ('takhti_6/takhti6_page_1/r01_c05-0', 'اَمَرَ', 'اَمَرَ'),
  ('takhti_6/takhti6_page_1/r01_c06-0', 'اَنَا', 'اَنَا'),
  ('takhti_6/takhti6_page_1/r02_c09-0', 'سُرُرٌ', 'سُرُرٌ'),
  ('takhti_6/takhti6_page_1/r02_c10-0', 'سَفَرَةٍ', 'سَفَرَةٍ'),
  ('takhti_6/takhti6_page_1/r03_c02-0', 'وَسَطًا', 'وَسَطًا'),
  ('takhti_6/takhti6_page_1/r03_c09-0', 'عَمَدٍ', 'عَمَدٍ'),
  ('takhti_6/takhti6_page_2/r01_c03-0', 'قَتَرَةٌ', 'قَتَرَةٌ'),
  ('takhti_6/takhti6_page_2/r01_c07-0', 'قَسَمٌ', 'قَسَمٌ'),
  ('takhti_6/takhti6_page_2/r03_c01-0', 'نَخِرَةً', 'نَخِرَةً'),
  ('t7_p1_r1_i3-0', 'رٰٖٗ', 'رٰٖٗ'),
  ('t7_p1_r3_i2-0', 'ءٰٖٗ', 'ءٰٖٗ'),
  ('t7_p1_r5_i1-0', 'خٰٖٗ', 'خٰٖٗ'),
  ('t7_p2_r1_i1-0', 'زٰٖٗ', 'زٰٖٗ'),
  ('t7_p2_r4_i3-0', 'هٰٖٗـ', 'هٰٖٗ'),
  ('t7_p2_r5_i2-0', 'هٰٖٗ', 'هٰٖٗ'),
  ('t8_p1_item_002-0', 'بُوۡا', 'بُوۡا'),
  ('t8_p1_item_005-0', 'تُوۡا', 'تُوۡا'),
  ('t8_p1_item_008-0', 'ثُوۡا', 'ثُوۡا'),
  ('t8_p1_item_011-0', 'حُوۡا', 'حُوۡا'),
  ('t8_p1_item_014-0', 'خُوۡا', 'خُوۡا'),
  ('t8_p1_item_017-0', 'رُوۡا', 'رُوۡا'),
  ('t8_p1_item_020-0', 'زُوۡا', 'زُوۡا'),
  ('t8_p1_item_023-0', 'طُوۡا', 'طُوۡا'),
  ('t8_p1_item_026-0', 'ظُوۡا', 'ظُوۡا'),
  ('t8_p2_item_002-0', 'فُوۡا', 'فُوۡا'),
  ('t8_p2_item_005-0', 'هُوۡا', 'هُوۡا'),
  ('t8_p2_item_008-0', 'یُوۡا', 'یُوۡا'),
  ('t8_p2_item_010-0', 'ءَا', 'ءَا'),
  ('t8_p2_item_011-0', 'اُوۡا', 'اُوۡا'),
  ('t8_p2_item_014-0', 'جُوۡا', 'جُوۡا'),
  ('t8_p2_item_017-0', 'دُوۡا', 'دُوۡا'),
  ('t8_p2_item_020-0', 'ذُوۡا', 'ذُوۡا'),
  ('t8_p2_item_023-0', 'سُوۡا', 'سُوۡا'),
  ('t8_p2_item_026-0', 'شُوۡا', 'شُوۡا'),
  ('t8_p2_item_029-0', 'صُوۡا', 'صُوۡا'),
  ('t8_p3_item_002-0', 'ضُوۡا', 'ضُوۡا'),
  ('t8_p3_item_005-0', 'عُوۡا', 'عُوۡا'),
  ('t8_p3_item_008-0', 'غُوۡا', 'غُوۡا'),
  ('t8_p3_item_011-0', 'قُوۡا', 'قُوۡا'),
  ('t8_p3_item_013-0', 'كَا', 'كَا'),
  ('t8_p3_item_014-0', 'كُوۡا', 'كُوۡا'),
  ('t8_p3_item_015-0', 'كِیۡ', 'كِیۡ'),
  ('t8_p3_item_017-0', 'لُوۡا', 'لُوۡا'),
  ('t8_p3_item_020-0', 'مُوۡا', 'مُوۡا'),
  ('t8_p3_item_023-0', 'نُوۡا', 'نُوۡا'),
  ('t8_p3_item_026-0', 'وُوۡا', 'وُوۡا'),
  ('t8_p2_item_047-0', 'كَوۡ', 'كَوۡ'),
  ('t8_p2_item_048-0', 'كَیۡ', 'كَیۡ'),
  ('t9_item_004-0', 'اٖلٰفِ', 'اٖلٰفِ'),
  ('t9_item_005-0', 'اَيْنَ', 'اَيْنَ'),
  ('t9_item_008-0', 'جِایْٓءَ', 'جِایْٓءَ'),
  ('t9_item_012-0', 'دٰوٗدُ', 'دٰوٗدُ'),
  ('t9_item_014-0', 'رَضُوْا', 'رَضُوْا'),
  ('t9_item_016-0', 'مٰلِكِ', 'مٰلِكِ'),
  ('t9_item_034-0', 'مَآءٍ', 'مَآءٍ'),
  ('t9_item_047-0', 'اَعُوْذُ', 'اَعُوْذُ'),
  ('t9_item_048-0', 'اَكِيْدُ', 'اَكِيْدُ'),
  ('t9_item_050-0', 'يَدٰهُ', 'يَدٰهُ'),
  ('t9_item_052-0', 'تُرٰبًا', 'تُرٰبًا'),
  ('t9_item_064-0', 'كِتٰبًا', 'كِتٰبًا'),
  ('t9_item_068-0', 'مَاٰبًا', 'مَاٰبًا'),
  ('t9_item_075-0', 'وِفَاقًا', 'وِفَاقًا'),
  ('t9_item_081-0', 'اَثِيْمٍ', 'اَثِيْمٍ'),
  ('t9_item_082-0', 'اَلِيْمٍ', 'اَلِيْمٍ'),
  ('t9_item_087-0', 'عَظِيْمٍـ', 'عَظِيْمٍ'),
  ('t9_item_089-0', 'كَرِيْمٍـ', 'كَرِيْمٍ'),
  ('t9_item_097-0', 'عِيْشَةٍ', 'عِيْشَةٍ'),
  ('t9_item_098-0', 'مَوْءُدَةٌ', 'مَوْءُدَةٌ')
) as correction(id, display_text, reference_text)
where item.id = correction.id;

alter table public.study_plan_items
  drop constraint if exists study_plan_items_takhti_catalog_range_check;
alter table public.study_plan_items
  add constraint study_plan_items_takhti_catalog_range_check
  check (takhti_number between 1 and 10) not valid;

alter table public.children
  drop constraint if exists children_current_takhti_catalog_range_check;
alter table public.children
  add constraint children_current_takhti_catalog_range_check
  check (current_takhti between 1 and 10);

alter table public.qaida_practice_items
  drop constraint if exists qaida_practice_items_takhti_number_check;
alter table public.qaida_practice_items
  add constraint qaida_practice_items_takhti_number_check
  check (takhti_number between 1 and 10);

create or replace function qari_private.start_lesson_session(p_plan_id uuid) returns jsonb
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
  select * into v_session from public.lesson_sessions where study_plan_item_id=p_plan_id and parent_id=v_parent;
  if found and v_session.status='completed' and v_session.takhti_number <= 10 then return to_jsonb(v_session); end if;
  select * into v_session from public.lesson_sessions
    where child_id=v_child.id and parent_id=v_parent and status <> 'completed' and takhti_number <= 10
    order by created_at,id limit 1 for update;
  if found then return to_jsonb(v_session); end if;
  if v_plan.status in ('missed','skipped','completed') then raise exception 'Reschedule this lesson before starting it.'; end if;
  if exists(select 1 from public.takhti_completions where child_id=v_child.id
    and takhti_number=10 and evidence_source='assessment') then
    raise exception 'Curriculum completed. Open a completed lesson for revision.';
  end if;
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

create or replace function qari_private.refresh_forecast(p_child_id uuid,p_start_date date,p_end_date date)
returns void language plpgsql security definer set search_path='' as $$
declare v_child public.children%rowtype; v_routine public.child_study_routines%rowtype;
  v_date date; v_takhti integer; v_remaining integer; v_capacity integer;
begin
  if p_start_date is null or p_end_date is null then raise exception 'Forecast dates are required.'; end if;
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
  if exists(select 1 from public.takhti_completions where child_id=p_child_id and takhti_number=10 and evidence_source='assessment') then return; end if;
  v_takhti:=v_child.current_takhti;
  v_capacity:=qari_private.queue_size(v_child.learning_pace,v_routine.session_minutes);
  select count(*) into v_remaining from public.qaida_practice_items c where c.takhti_number=v_takhti
    and not exists(select 1 from public.qaida_item_progress p join public.pronunciation_results r on r.id=p.result_id
      where p.child_id=p_child_id and p.item_id=c.id and p.status='completed' and r.passed and r.provider='azure_speech');
  for v_date in select d::date from generate_series(p_start_date::timestamp,p_end_date::timestamp,interval '1 day') d loop
    if not(extract(isodow from v_date)::integer=any(v_routine.study_days)) then continue; end if;
    while v_remaining<=0 and v_takhti<10 loop
      v_takhti:=v_takhti+1;
      select count(*) into v_remaining from public.qaida_practice_items where takhti_number=v_takhti;
    end loop;
    if v_remaining<=0 then exit; end if;
    if exists(select 1 from public.study_plan_items where child_id=p_child_id and lesson_date=v_date and session_time=v_routine.session_time) then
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

create or replace function qari_private.complete_lesson_item(p_session_id uuid,p_item_id text,p_result_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_parent uuid:=auth.uid(); v_session public.lesson_sessions%rowtype;
  v_result public.pronunciation_results%rowtype;
  v_done text[]; v_next text; v_total integer; v_attempts integer; v_average numeric;
begin
  perform 1 from public.children where id=(select child_id from public.lesson_sessions where id=p_session_id and parent_id=v_parent) for update;
  select * into v_session from public.lesson_sessions where id=p_session_id and parent_id=v_parent for update;
  if not found or v_session.takhti_number > 10 then raise exception 'Session unavailable.' using errcode='42501'; end if;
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
  if v_next is null then update public.study_plan_items set status='completed' where id=v_session.study_plan_item_id; end if;
  select count(*) into v_total from public.qaida_practice_items where takhti_number=v_session.takhti_number;
  if v_total>0 and not exists(select 1 from public.qaida_practice_items where takhti_number=v_session.takhti_number and not(id=any(v_done))) then
    select count(*),avg(r.pronunciation_score) into v_attempts,v_average from public.pronunciation_results r
      join public.recitation_attempts a on a.id=r.attempt_id join public.qaida_practice_items c on c.id=a.practice_item_id
      where a.child_id=v_session.child_id and c.takhti_number=v_session.takhti_number and a.status='assessed' and r.provider='azure_speech';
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
      where p.child_id=p_child_id and p.parent_id=auth.uid() and p.takhti_number <= 10 and (s.status='in_progress' or p.status in ('scheduled','rescheduled'))
      order by (s.status='in_progress') desc nulls last,(p.lesson_date>=p_today) desc,p.lesson_date,p.session_time,p.id limit 1))
  || jsonb_build_object('curriculum_completed',exists(select 1 from public.takhti_completions where child_id=p_child_id and parent_id=auth.uid() and takhti_number=10 and takhti_completed and evidence_source='assessment'))
$$;
