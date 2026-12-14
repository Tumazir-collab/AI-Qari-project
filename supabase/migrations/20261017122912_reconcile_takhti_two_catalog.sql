begin;
-- Match the existing Flutter/service catalog. Immutable releases and attempts stay pinned.
update public.qaida_practice_items c set display_text=v.display_text,reference_text=v.reference_text
from (values
 ('takhti_2/takhti2_page_1/r03_c05-0','كا','كَاف أَلِف'),
 ('takhti_2/takhti2_page_3/r08_c04-0','حم','حَاء مِيم'),
 ('takhti_2/takhti2_page_3/r08_c05-0','لم','لَام مِيم')
) as v(id,display_text,reference_text) where c.id=v.id;
do $$ begin
 if (select count(*) from public.qaida_practice_items where
  (id,display_text,reference_text) in (
   ('takhti_2/takhti2_page_1/r03_c05-0','كا','كَاف أَلِف'),
   ('takhti_2/takhti2_page_3/r08_c04-0','حم','حَاء مِيم'),
   ('takhti_2/takhti2_page_3/r08_c05-0','لم','لَام مِيم')))<>3 then
  raise exception 'Expected three reconciled Takhti 2 items.';
 end if;
end $$;
commit;
