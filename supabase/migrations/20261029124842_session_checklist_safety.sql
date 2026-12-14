begin;

create policy console_account_active on public.explore_state as restrictive for all to authenticated
 using ((select qari_private.current_session_active()))
 with check ((select qari_private.current_session_active()));
create policy console_account_active on public.explore_mutations as restrictive for all to authenticated
 using ((select qari_private.current_session_active()))
 with check ((select qari_private.current_session_active()));

create function qari_private.lesson_checklist_items(p_child uuid)
returns setof public.child_checklist_items language plpgsql security definer set search_path='' as $$
begin
 perform qari_private.assert_parent_session();
 perform 1 from public.children where id=p_child and parent_id=auth.uid() for update;
 if not found then raise exception 'Learner is unavailable.' using errcode='42501'; end if;
 -- Inactive/custom rows are a parent's saved choices, not an uninitialized checklist.
 if not exists(select 1 from public.child_checklist_items where child_id=p_child and parent_id=auth.uid()) then
  insert into public.child_checklist_items(parent_id,child_id,label,sort_order)
  select auth.uid(),p_child,label,ordinality from unnest(array[
   'Wudu completed','Qaida is ready','Quiet place selected','Sitting properly','Parent is nearby'
  ]) with ordinality as defaults(label,ordinality);
 end if;
 return query select * from public.child_checklist_items where child_id=p_child and parent_id=auth.uid() and is_active
  order by sort_order,created_at,id;
end $$;
create function public.lesson_checklist_items(p_child_id uuid)
returns setof public.child_checklist_items language sql security invoker set search_path='' as $$
 select * from qari_private.lesson_checklist_items(p_child_id)
$$;
revoke all on function qari_private.lesson_checklist_items(uuid),public.lesson_checklist_items(uuid) from public,anon,authenticated;
grant execute on function qari_private.lesson_checklist_items(uuid),public.lesson_checklist_items(uuid) to authenticated;

commit;
