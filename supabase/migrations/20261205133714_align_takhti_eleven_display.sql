begin;

-- Revision reads the live display text. Published scoring targets stay pinned.
do $$
declare
  corrected_count integer;
begin
  update public.qaida_practice_items as item
  set display_text = correction.display_text
  from (values
    ('takhti_11/item_028-0', 'كَـاۡسًا', 'كَاۡسًا'),
    ('takhti_11/item_049-0', 'اِقْرَأ', 'اِقْرَأْ')
  ) as correction(id, display_text, reference_text)
  where item.id = correction.id
    and item.takhti_number = 11
    and item.reference_text = correction.reference_text
    and item.display_text in (correction.display_text, correction.reference_text);

  get diagnostics corrected_count = row_count;
  if corrected_count <> 2 then
    raise exception 'Expected both Takhti 11 display corrections.';
  end if;
end $$;

commit;
