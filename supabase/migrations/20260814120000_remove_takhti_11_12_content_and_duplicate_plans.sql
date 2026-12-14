-- Takhti 11 and 12 have no lesson content in the learner app. Remove any
-- legacy database rows so they cannot reappear through a database fallback.
delete from public.qaida_lesson_items
where takhti_number between 11 and 12;

-- The old 90-day generator kept scheduling Takhti 12 after reaching the end
-- of the catalog. Keep each child's earliest actionable Takhti 12 plan item
-- and remove only the redundant future scheduled items.
with ranked_takhti_twelve as (
  select
    id,
    row_number() over (
      partition by child_id, parent_id
      order by lesson_date, session_time, created_at, id
    ) as row_number
  from public.study_plan_items
  where takhti_number = 12
    and status in ('scheduled', 'rescheduled')
)
delete from public.study_plan_items as plan_item
using ranked_takhti_twelve as ranked
where plan_item.id = ranked.id
  and ranked.row_number > 1;
