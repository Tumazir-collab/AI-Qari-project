-- The launch button needs a plan and forecast eligibility, not assessment history.
create function public.lesson_launch_context(p_child_id uuid, p_today date)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'next_plan_item', (
      select to_jsonb(p) from public.study_plan_items p
      left join public.lesson_sessions s on s.study_plan_item_id = p.id
      where p.child_id = c.id and p.parent_id = c.parent_id and p.takhti_number <= 16
        and (s.status = 'in_progress' or p.status in ('scheduled', 'rescheduled'))
      order by (s.status = 'in_progress') desc nulls last,
        (p.lesson_date >= p_today) desc, p.lesson_date, p.session_time, p.id
      limit 1
    ),
    'active', exists (
      select from public.lesson_sessions where child_id = c.id
        and parent_id = c.parent_id and status = 'in_progress'
    ),
    'routine', exists (
      select from public.child_study_routines where child_id = c.id
        and parent_id = c.parent_id and is_active
    )
  ) from public.children c where c.id = p_child_id and c.parent_id = (select auth.uid())
$$;
revoke all on function public.lesson_launch_context(uuid,date) from public, anon;
grant execute on function public.lesson_launch_context(uuid,date) to authenticated;
