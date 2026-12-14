alter table public.children
add column if not exists qari_guide_id text not null default 'qari_guide_green';

update public.children
set qari_guide_id = 'qari_guide_green'
where qari_guide_id is null or trim(qari_guide_id) = '';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'children_qari_guide_id_check'
  ) then
    alter table public.children
    add constraint children_qari_guide_id_check
    check (qari_guide_id in (
      'qari_guide_green',
      'qari_guide_gold',
      'qari_guide_blue'
    ));
  end if;
end $$;
