-- Return the preparation data for the plan actually selected by the session
-- starter. Its existing ownership, revision and queue logic remains authoritative.
create or replace function public.start_lesson_session(p_plan_id uuid)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare
  saved jsonb;
  preparation jsonb;
begin
  saved := qari_private.start_lesson_session(p_plan_id);
  select jsonb_build_object(
    'plan', to_jsonb(p),
    'child', to_jsonb(c),
    'takhti', to_jsonb(t),
    'settings', to_jsonb(f),
    'session_checklist', to_jsonb(sc),
    'checklist_items', (
      -- Null requires the existing locked seed operation. An empty array
      -- means the parent has deliberately deactivated every saved item.
      select case when count(*) > 0 then coalesce(
        jsonb_agg(to_jsonb(i) order by i.sort_order,i.created_at,i.id)
          filter (where i.is_active), '[]'::jsonb) end
      from public.child_checklist_items i
      where i.child_id=c.id and i.parent_id=c.parent_id
    )
  ) into strict preparation
  from public.study_plan_items p
  join public.children c on c.id=p.child_id and c.parent_id=p.parent_id
  left join public.qaida_takhtis t on t.takhti_number=(saved->>'takhti_number')::integer and t.is_active
  left join public.family_settings f on f.parent_id=p.parent_id
  left join public.study_session_checklists sc on sc.study_plan_item_id=p.id and sc.parent_id=p.parent_id
  where p.id=(saved->>'study_plan_item_id')::uuid and p.parent_id=(select auth.uid());
  return saved || jsonb_build_object('preparation', preparation);
end $$;
