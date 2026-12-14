delete from public.study_plan_items
where takhti_number > 12;

update public.children
set current_takhti = 12
where current_takhti > 12;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'study_plan_items_takhti_catalog_range_check'
  ) then
    alter table public.study_plan_items
    add constraint study_plan_items_takhti_catalog_range_check
    check (takhti_number between 1 and 12);
  end if;

  if not exists (
    select 1
    from pg_constraint
    where conname = 'children_current_takhti_catalog_range_check'
  ) then
    alter table public.children
    add constraint children_current_takhti_catalog_range_check
    check (current_takhti between 1 and 12);
  end if;
end $$;
