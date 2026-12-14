begin;

-- Keep the old second part addressable for pinned lessons and recorded attempts.
alter table public.qaida_practice_items add column is_active boolean not null default true;
update public.qaida_practice_items set is_active = false where id = 'takhti_13/item_026-0';

do $$
declare
  corrected integer;
  previous_id uuid;
  next_id uuid;
  next_manifest jsonb;
begin
  update public.qaida_practice_items c set
    display_text = correction.display_text,
    reference_text = coalesce(correction.reference_text, c.reference_text)
  from (values
    ('takhti_11/item_136-0', 'وَاِذَاالۡمَؤُدَةُ', null),
    ('takhti_11/item_142-0', 'مِنۡ اَهۡلِ الۡكِتَابِ', null),
    ('takhti_13/item_012-0', 'قُوَّةٍ', 'قُوَّةٍ'),
    ('takhti_13/item_025-0', 'نُيَسِّرُهُمـُ الۡبَيِّنَةُ', 'نُيَسِّرُهُمُ الۡبَيِّنَةُ')
  ) as correction(id, display_text, reference_text)
  where c.id = correction.id;
  get diagnostics corrected = row_count;
  if corrected <> 4 then raise exception 'Takhti correction targets differ.'; end if;

  select catalog_id into strict previous_id from qari_private.published_configuration for update;
  select jsonb_set(r.manifest, '{items}', (
    select jsonb_agg(case when c.id in (
      'takhti_11/item_136-0', 'takhti_11/item_142-0',
      'takhti_13/item_012-0', 'takhti_13/item_025-0'
    ) then
      (case when c.takhti_number = 13 then e.item - 'teacher_audio' else e.item end)
      || jsonb_build_object('display_text', c.display_text, 'reference_text', c.reference_text)
    else e.item end order by e.ordinality)
    from jsonb_array_elements(r.manifest->'items') with ordinality as e(item, ordinality)
    join public.qaida_practice_items c on c.id = e.item->>'id'
    where c.is_active
  )) into strict next_manifest
  from qari_private.catalog_releases r where r.id = previous_id;
  if jsonb_array_length(next_manifest->'items') <>
    (select count(*) from public.qaida_practice_items where is_active) then
    raise exception 'Published catalog and active practice rows differ.';
  end if;
  update qari_private.catalog_releases set status = 'retired' where id = previous_id;
  insert into qari_private.catalog_releases(title, status, manifest, manifest_sha256, published_at)
  values ('Takhti 11 and 13 corrections', 'published', next_manifest,
    encode(sha256(convert_to(next_manifest::text, 'UTF8')), 'hex'), now())
  returning id into next_id;
  update qari_private.published_configuration set catalog_id = next_id;
end $$;

-- Filter the retired slot from new lessons and totals while preserving old session queues.
do $$
declare
  change record;
  definition text;
begin
  for change in select * from (values
    ('qari_private.start_lesson_session(uuid)',
      'where takhti_number=v_child.current_takhti and not(id=any(v_done))',
      'where is_active and takhti_number=v_child.current_takhti and not(id=any(v_done))'),
    ('public.learner_curriculum_summary(uuid)',
      'where takhti_number between 1 and 16 group by takhti_number',
      'where is_active and takhti_number between 1 and 16 group by takhti_number'),
    ('public.learner_curriculum_summary(uuid)',
      'where i.child_id = ch.id and i.takhti_number = t.takhti_number',
      'where i.child_id = ch.id and i.takhti_number = t.takhti_number and exists (select 1 from public.qaida_practice_items c where c.id=i.item_id and c.is_active)'),
    ('qari_private.routine_projection(uuid,jsonb,date)',
      'from public.qaida_practice_items where takhti_number=takhti',
      'from public.qaida_practice_items where is_active and takhti_number=takhti'),
    ('qari_private.apply_learning_credit(uuid)',
      'from public.qaida_practice_items where takhti_number=s.takhti_number;',
      'from public.qaida_practice_items where is_active and takhti_number=s.takhti_number;'),
    ('qari_private.apply_learning_credit(uuid)',
      'cardinality(v_done)=v_total',
      '(select count(*) from public.qaida_practice_items where is_active and takhti_number=s.takhti_number and id=any(v_done))=v_total'),
    ('qari_private.correction_preview(uuid,uuid,text,integer)',
      'from public.qaida_practice_items where takhti_number=takhti;',
      'from public.qaida_practice_items where is_active and takhti_number=takhti;'),
    ('qari_private.correction_preview(uuid,uuid,text,integer)',
      $old$cardinality(qari_private.credited_items(p_child,takhti)) + case when p_action='restore_credit' then 1 else -1 end$old$,
      $new$(select count(*) from public.qaida_practice_items where is_active and takhti_number=takhti and id=any(qari_private.credited_items(p_child,takhti)))
        + case when not exists(select 1 from public.qaida_practice_items where id=c.item_id and is_active) then 0
               when p_action='restore_credit' then 1 else -1 end$new$),
    ('qari_private.commit_correction(uuid,uuid,uuid,text,integer,text,text)',
      'completed_items=cardinality(qari_private.credited_items(p_child,takhti))',
      'completed_items=(select count(*) from public.qaida_practice_items where is_active and takhti_number=takhti and id=any(qari_private.credited_items(p_child,takhti)))'),
    ('qari_private.commit_correction(uuid,uuid,uuid,text,integer,text,text)',
      $old$if p_action='revoke_credit' then update public.children$old$,
      $new$if p_action='revoke_credit' and exists(select 1 from public.qaida_practice_items where id=credit.item_id and is_active) then update public.children$new$),
    ('qari_private.commit_correction(uuid,uuid,uuid,text,integer,text,text)',
      $old$elsif (impact->>'takhti_mastered_after')::boolean then$old$,
      $new$elsif (impact->>'takhti_mastered_after')::boolean and exists(select 1 from public.qaida_practice_items where id=credit.item_id and is_active) then$new$),
    ('qari_private.publish_catalog(uuid,uuid,bigint,text)',
      'select c.id from public.qaida_practice_items c',
      'select c.id from public.qaida_practice_items c where c.is_active'),
    ('qari_private.publish_catalog(uuid,uuid,bigint,text)',
      $old$if exists (
   select c.id from public.qaida_practice_items c where c.is_active$old$,
      $new$if exists (
   select 1 from jsonb_array_elements(r.manifest->'items') item
   join public.qaida_practice_items c on c.id=item->>'id'
   where not c.is_active
 ) then raise exception 'This release contains retired practice targets.'; end if;
 if exists (
   select c.id from public.qaida_practice_items c where c.is_active$new$)
  ) as changes(signature, previous, revised) loop
    definition := pg_get_functiondef(change.signature::regprocedure);
    if strpos(definition, change.previous) = 0 then
      raise exception 'Unexpected catalog contract in %', change.signature;
    end if;
    execute replace(definition, change.previous, change.revised);
  end loop;
end $$;

commit;
