-- Keep trigger functions independent of writable schemas.
alter function public.set_updated_at() set search_path = '';
alter function public.handle_new_user() set search_path = '';

-- Repair legacy seed rows that were stored as UTF-8 decoded as Latin-1.
update public.qaida_lesson_items
set arabic_text = convert_from(
  convert_to(
    translate(
      arabic_text,
      chr(8364) || chr(129) || chr(8218) || chr(402) || chr(8222) || chr(8230) ||
      chr(8224) || chr(8225) || chr(710) || chr(8240) || chr(352) || chr(8249) ||
      chr(338) || chr(141) || chr(381) || chr(143) || chr(144) || chr(8216) ||
      chr(8217) || chr(8220) || chr(8221) || chr(8226) || chr(8211) || chr(8212) ||
      chr(732) || chr(8482) || chr(353) || chr(8250) || chr(339) || chr(157) ||
      chr(382) || chr(376),
      chr(128) || chr(129) || chr(130) || chr(131) || chr(132) || chr(133) ||
      chr(134) || chr(135) || chr(136) || chr(137) || chr(138) || chr(139) ||
      chr(140) || chr(141) || chr(142) || chr(143) || chr(144) || chr(145) ||
      chr(146) || chr(147) || chr(148) || chr(149) || chr(150) || chr(151) ||
      chr(152) || chr(153) || chr(154) || chr(155) || chr(156) || chr(157) ||
      chr(158) || chr(159)
    ),
    'LATIN1'
  ),
  'UTF8'
)
where position(chr(216) in arabic_text) > 0
   or position(chr(217) in arabic_text) > 0;

update public.makharij_rules
set letter = convert_from(
  convert_to(
    translate(
      letter,
      chr(8364) || chr(129) || chr(8218) || chr(402) || chr(8222) || chr(8230) ||
      chr(8224) || chr(8225) || chr(710) || chr(8240) || chr(352) || chr(8249) ||
      chr(338) || chr(141) || chr(381) || chr(143) || chr(144) || chr(8216) ||
      chr(8217) || chr(8220) || chr(8221) || chr(8226) || chr(8211) || chr(8212) ||
      chr(732) || chr(8482) || chr(353) || chr(8250) || chr(339) || chr(157) ||
      chr(382) || chr(376),
      chr(128) || chr(129) || chr(130) || chr(131) || chr(132) || chr(133) ||
      chr(134) || chr(135) || chr(136) || chr(137) || chr(138) || chr(139) ||
      chr(140) || chr(141) || chr(142) || chr(143) || chr(144) || chr(145) ||
      chr(146) || chr(147) || chr(148) || chr(149) || chr(150) || chr(151) ||
      chr(152) || chr(153) || chr(154) || chr(155) || chr(156) || chr(157) ||
      chr(158) || chr(159)
    ),
    'LATIN1'
  ),
  'UTF8'
)
where position(chr(216) in letter) > 0
   or position(chr(217) in letter) > 0;

-- Lesson identifiers can come from structured/non-catalog lesson content.
alter table public.recitation_attempts
drop constraint if exists recitation_attempts_lesson_item_id_fkey;

alter table public.recitation_attempts
alter column lesson_item_id type text using lesson_item_id::text;

alter table public.recitation_attempts
drop constraint if exists recitation_attempts_lesson_item_id_nonblank_check;

alter table public.recitation_attempts
add constraint recitation_attempts_lesson_item_id_nonblank_check
check (char_length(btrim(lesson_item_id)) > 0);

-- Assessment output is server-authored. Parents may read it but cannot forge it.
drop policy if exists "Parents can insert own recitation attempts"
on public.recitation_attempts;
create policy "Parents can insert own recitation attempts"
on public.recitation_attempts
for insert
to authenticated
with check (
  (select auth.uid()) = parent_id
  and status = 'pending'
);

drop policy if exists "Parents can update own recitation attempts"
on public.recitation_attempts;
create policy "Parents can update own recitation attempts"
on public.recitation_attempts
for update
to authenticated
  using (
    (select auth.uid()) = parent_id
    and status in ('pending', 'uploaded')
  )
with check (
  (select auth.uid()) = parent_id
  and status in ('uploaded', 'failed')
);

drop policy if exists "Parents can insert own pronunciation results"
on public.pronunciation_results;
drop policy if exists "Parents can update own pronunciation results"
on public.pronunciation_results;
drop policy if exists "Parents can insert their pronunciation letter results"
on public.pronunciation_letter_results;
drop policy if exists "Parents can update their pronunciation letter results"
on public.pronunciation_letter_results;

revoke all privileges on table public.recitation_attempts from authenticated;
grant select, insert on table public.recitation_attempts to authenticated;
grant update (status, error_message) on public.recitation_attempts to authenticated;

revoke all privileges on table public.pronunciation_results from authenticated;
revoke all privileges on table public.pronunciation_letter_results from authenticated;
grant select on table public.pronunciation_results to authenticated;
grant select on table public.pronunciation_letter_results to authenticated;
grant select, insert, update, delete on table public.recitation_attempts
to service_role;
grant select, insert, update, delete on table public.pronunciation_results
to service_role;
grant select, insert, update, delete on table public.pronunciation_letter_results
to service_role;

-- Non-production cleanup before adding tenant-consistent composite keys.
delete from public.pronunciation_letter_results as letter_result
where not exists (
  select 1
  from public.pronunciation_results as result
  where result.id = letter_result.result_id
    and result.child_id = letter_result.child_id
    and result.parent_id = letter_result.parent_id
);

delete from public.pronunciation_results as result
where not exists (
  select 1
  from public.recitation_attempts as attempt
  where attempt.id = result.attempt_id
    and attempt.child_id = result.child_id
    and attempt.parent_id = result.parent_id
);

delete from public.study_session_checklists as checklist
where not exists (
  select 1
  from public.study_plan_items as plan_item
  where plan_item.id = checklist.study_plan_item_id
    and plan_item.child_id = checklist.child_id
    and plan_item.parent_id = checklist.parent_id
);

delete from public.recitation_attempts as attempt
where not exists (
  select 1
  from public.study_plan_items as plan_item
  where plan_item.id = attempt.study_plan_item_id
    and plan_item.child_id = attempt.child_id
    and plan_item.parent_id = attempt.parent_id
);

delete from public.lesson_sessions as lesson_session
where not exists (
  select 1
  from public.study_plan_items as plan_item
  where plan_item.id = lesson_session.study_plan_item_id
    and plan_item.child_id = lesson_session.child_id
    and plan_item.parent_id = lesson_session.parent_id
);

delete from public.qaida_item_progress as item_progress
where not exists (
  select 1
  from public.study_plan_items as plan_item
  where plan_item.id = item_progress.study_plan_item_id
    and plan_item.child_id = item_progress.child_id
    and plan_item.parent_id = item_progress.parent_id
);

delete from public.takhti_completions as completion
where not exists (
  select 1
  from public.study_plan_items as plan_item
  where plan_item.id = completion.study_plan_item_id
    and plan_item.child_id = completion.child_id
    and plan_item.parent_id = completion.parent_id
);

delete from public.study_plan_items as plan_item
where not exists (
  select 1
  from public.child_study_routines as routine
  where routine.id = plan_item.routine_id
    and routine.child_id = plan_item.child_id
    and routine.parent_id = plan_item.parent_id
);

alter table public.child_study_routines
add constraint child_study_routines_id_child_parent_key
unique (id, child_id, parent_id);

alter table public.study_plan_items
add constraint study_plan_items_id_child_parent_key
unique (id, child_id, parent_id);

alter table public.recitation_attempts
add constraint recitation_attempts_id_child_parent_key
unique (id, child_id, parent_id);

alter table public.pronunciation_results
add constraint pronunciation_results_id_child_parent_key
unique (id, child_id, parent_id);

alter table public.study_plan_items
drop constraint if exists study_plan_items_routine_id_fkey;
alter table public.study_plan_items
add constraint study_plan_items_routine_owner_fk
foreign key (routine_id, child_id, parent_id)
references public.child_study_routines (id, child_id, parent_id)
on delete cascade;

alter table public.study_session_checklists
drop constraint if exists study_session_checklists_study_plan_item_id_fkey;
alter table public.study_session_checklists
add constraint study_session_checklists_plan_owner_fk
foreign key (study_plan_item_id, child_id, parent_id)
references public.study_plan_items (id, child_id, parent_id)
on delete cascade;

alter table public.recitation_attempts
drop constraint if exists recitation_attempts_study_plan_item_id_fkey;
alter table public.recitation_attempts
add constraint recitation_attempts_plan_owner_fk
foreign key (study_plan_item_id, child_id, parent_id)
references public.study_plan_items (id, child_id, parent_id)
on delete cascade;

alter table public.lesson_sessions
drop constraint if exists lesson_sessions_study_plan_item_id_fkey;
alter table public.lesson_sessions
add constraint lesson_sessions_plan_owner_fk
foreign key (study_plan_item_id, child_id, parent_id)
references public.study_plan_items (id, child_id, parent_id)
on delete cascade;

alter table public.qaida_item_progress
drop constraint if exists qaida_item_progress_study_plan_item_id_fkey;
alter table public.qaida_item_progress
add constraint qaida_item_progress_plan_owner_fk
foreign key (study_plan_item_id, child_id, parent_id)
references public.study_plan_items (id, child_id, parent_id)
on delete cascade;

alter table public.takhti_completions
drop constraint if exists takhti_completions_study_plan_item_id_fkey;
alter table public.takhti_completions
add constraint takhti_completions_plan_owner_fk
foreign key (study_plan_item_id, child_id, parent_id)
references public.study_plan_items (id, child_id, parent_id)
on delete cascade;

alter table public.pronunciation_results
drop constraint if exists pronunciation_results_attempt_id_fkey;
alter table public.pronunciation_results
add constraint pronunciation_results_attempt_owner_fk
foreign key (attempt_id, child_id, parent_id)
references public.recitation_attempts (id, child_id, parent_id)
on delete cascade;

alter table public.pronunciation_letter_results
drop constraint if exists pronunciation_letter_results_result_id_fkey;
alter table public.pronunciation_letter_results
add constraint pronunciation_letter_results_result_owner_fk
foreign key (result_id, child_id, parent_id)
references public.pronunciation_results (id, child_id, parent_id)
on delete cascade;

-- Persist lesson progress and final Takhti state in one transaction.

create or replace function public.record_lesson_item_result(
  p_session_id uuid,
  p_item_id text,
  p_pronunciation_score numeric,
  p_passed boolean,
  p_total_items integer default null,
  p_total_attempts integer default null,
  p_average_score numeric default null,
  p_weak_letters text[] default null
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_parent_id uuid := auth.uid();
  v_session public.lesson_sessions%rowtype;
  v_completed_item_ids text[];
  v_next_item_id text;
  v_completed_items integer;
begin
  if v_parent_id is null then
    raise exception using
      errcode = '42501',
      message = 'Parent session is required.';
  end if;

  if p_session_id is null
    or p_item_id is null
    or char_length(btrim(p_item_id)) = 0
    or p_passed is null
    or p_pronunciation_score is null
    or p_pronunciation_score < 0
    or p_pronunciation_score > 100
  then
    raise exception using
      errcode = '22023',
      message = 'Lesson result is invalid.';
  end if;

  select *
  into v_session
  from public.lesson_sessions
  where id = p_session_id
    and parent_id = v_parent_id
  for update;

  if not found then
    raise exception using
      errcode = '42501',
      message = 'Lesson session was not found.';
  end if;

  if v_session.current_item_id is distinct from p_item_id then
    if p_passed and p_item_id = any(v_session.completed_item_ids) then
      return to_jsonb(v_session);
    end if;

    raise exception using
      errcode = '22023',
      message = 'Lesson item is not the current session item.';
  end if;

  insert into public.qaida_item_progress as stored_progress (
    parent_id,
    child_id,
    study_plan_item_id,
    takhti_number,
    item_id,
    status,
    pronunciation_score,
    attempts_count,
    completed_at
  )
  values (
    v_parent_id,
    v_session.child_id,
    v_session.study_plan_item_id,
    v_session.takhti_number,
    p_item_id,
    case when p_passed then 'completed' else 'current' end,
    p_pronunciation_score,
    1,
    case when p_passed then timezone('utc', now()) else null end
  )
  on conflict (study_plan_item_id, item_id, parent_id)
  do update set
    status = excluded.status,
    pronunciation_score = excluded.pronunciation_score,
    attempts_count = stored_progress.attempts_count + 1,
    completed_at = case
      when excluded.status = 'completed'
        then coalesce(
          stored_progress.completed_at,
          excluded.completed_at
        )
      else stored_progress.completed_at
    end;

  if not p_passed then
    return to_jsonb(v_session);
  end if;

  select array_agg(item_id order by first_ordinal)
  into v_completed_item_ids
  from (
    select item_id, min(ordinality) as first_ordinal
    from unnest(
      v_session.completed_item_ids || array[p_item_id]
    ) with ordinality as completed(item_id, ordinality)
    group by item_id
  ) as unique_completed;

  select scheduled.item_id
  into v_next_item_id
  from unnest(v_session.scheduled_item_ids)
    with ordinality as scheduled(item_id, ordinality)
  where not (scheduled.item_id = any(v_completed_item_ids))
  order by scheduled.ordinality
  limit 1;

  update public.lesson_sessions
  set
    completed_item_ids = v_completed_item_ids,
    current_item_id = v_next_item_id,
    status = case
      when v_next_item_id is null then 'completed'
      else 'in_progress'
    end
  where id = v_session.id
    and parent_id = v_parent_id
  returning * into v_session;

  if v_next_item_id is not null then
    return to_jsonb(v_session);
  end if;

  update public.study_plan_items
  set status = 'completed'
  where id = v_session.study_plan_item_id
    and child_id = v_session.child_id
    and parent_id = v_parent_id;

  if not found then
    raise exception using
      errcode = '23503',
      message = 'Study plan item was not found.';
  end if;

  if p_total_items is null then
    return to_jsonb(v_session);
  end if;

  if p_total_items <= 0
    or p_total_attempts is null
    or p_total_attempts < 0
    or (
      p_average_score is not null
      and (p_average_score < 0 or p_average_score > 100)
    )
  then
    raise exception using
      errcode = '22023',
      message = 'Takhti completion metrics are invalid.';
  end if;

  select count(distinct item_id)::integer
  into v_completed_items
  from public.qaida_item_progress
  where child_id = v_session.child_id
    and parent_id = v_parent_id
    and takhti_number = v_session.takhti_number
    and status = 'completed';

  if v_completed_items < p_total_items then
    raise exception using
      errcode = '23514',
      message = 'Takhti is not fully completed.';
  end if;

  insert into public.takhti_completions (
    parent_id,
    child_id,
    study_plan_item_id,
    takhti_number,
    takhti_completed,
    completed_items,
    total_items,
    total_attempts,
    average_score,
    weak_letters,
    completed_at
  )
  values (
    v_parent_id,
    v_session.child_id,
    v_session.study_plan_item_id,
    v_session.takhti_number,
    true,
    p_total_items,
    p_total_items,
    p_total_attempts,
    p_average_score,
    coalesce(p_weak_letters, array[]::text[]),
    timezone('utc', now())
  )
  on conflict (study_plan_item_id, parent_id)
  do update set
    takhti_completed = excluded.takhti_completed,
    completed_items = excluded.completed_items,
    total_items = excluded.total_items,
    total_attempts = excluded.total_attempts,
    average_score = excluded.average_score,
    weak_letters = excluded.weak_letters,
    completed_at = excluded.completed_at;

  update public.children
  set current_takhti = greatest(
    current_takhti,
    least(v_session.takhti_number + 1, 12)
  )
  where id = v_session.child_id
    and parent_id = v_parent_id;

  if not found then
    raise exception using
      errcode = '23503',
      message = 'Child profile was not found.';
  end if;

  return to_jsonb(v_session);
end;
$$;

revoke execute on function public.record_lesson_item_result(
  uuid,
  text,
  numeric,
  boolean,
  integer,
  integer,
  numeric,
  text[]
) from public, anon;
grant execute on function public.record_lesson_item_result(
  uuid,
  text,
  numeric,
  boolean,
  integer,
  integer,
  numeric,
  text[]
) to authenticated;

create or replace function public.replace_future_study_plan(
  p_child_id uuid,
  p_start_date date,
  p_rows jsonb
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_parent_id uuid := auth.uid();
begin
  if v_parent_id is null then
    raise exception using
      errcode = '42501',
      message = 'Parent session is required.';
  end if;

  if p_child_id is null or p_start_date is null then
    raise exception using
      errcode = '22023',
      message = 'Child and start date are required.';
  end if;

  if jsonb_typeof(p_rows) is distinct from 'array' then
    raise exception using
      errcode = '22023',
      message = 'Plan rows must be a JSON array.';
  end if;

  perform 1
  from public.children as child
  where child.id = p_child_id
    and child.parent_id = v_parent_id
    and child.is_active
  for update;

  if not found then
    raise exception using
      errcode = '42501',
      message = 'Child does not belong to the current parent.';
  end if;

  if exists (
    select 1
    from jsonb_to_recordset(p_rows) as plan_row(
      routine_id uuid,
      takhti_number integer,
      lesson_date date,
      session_time time,
      session_minutes integer,
      reminder_minutes_before integer
    )
    left join public.child_study_routines as routine
      on routine.id = plan_row.routine_id
      and routine.child_id = p_child_id
      and routine.parent_id = v_parent_id
    where routine.id is null
      or plan_row.takhti_number is null
      or plan_row.lesson_date is null
      or plan_row.lesson_date < p_start_date
      or plan_row.session_time is null
      or plan_row.session_minutes is null
      or plan_row.reminder_minutes_before is null
  ) then
    raise exception using
      errcode = '22023',
      message = 'Plan rows contain invalid or foreign routine data.';
  end if;

  delete from public.study_plan_items
  where child_id = p_child_id
    and parent_id = v_parent_id
    and status = 'scheduled'
    and lesson_date >= p_start_date;

  insert into public.study_plan_items (
    routine_id,
    child_id,
    parent_id,
    takhti_number,
    lesson_date,
    session_time,
    session_minutes,
    reminder_minutes_before,
    status
  )
  select
    plan_row.routine_id,
    p_child_id,
    v_parent_id,
    plan_row.takhti_number,
    plan_row.lesson_date,
    plan_row.session_time,
    plan_row.session_minutes,
    plan_row.reminder_minutes_before,
    'scheduled'
  from jsonb_to_recordset(p_rows) as plan_row(
    routine_id uuid,
    takhti_number integer,
    lesson_date date,
    session_time time,
    session_minutes integer,
    reminder_minutes_before integer
  );
end;
$$;

revoke execute on function public.replace_future_study_plan(uuid, date, jsonb)
from public, anon;
grant execute on function public.replace_future_study_plan(uuid, date, jsonb)
to authenticated;
