-- Each standing vowel is now a separate practice item. Historical recordings,
-- results, completed sessions and progress rows keep their original snapshots.
-- Old grouped passes do not grant mastery of any new individual vowel.
begin;
lock table public.qaida_practice_items, public.recitation_attempts, public.lesson_sessions
  in share row exclusive mode;
create temporary table takhti7_vowels (
  old_id text not null, old_display text not null,
  id text primary key, lesson_item_id text not null, item_order integer not null,
  display_text text not null, reference_text text not null
) on commit drop;
insert into pg_temp.takhti7_vowels values
('t7_p1_r1_i1-0', 'بٰٖٗ', 't7_p1_r1_i1_aa-0', 't7_p1_r1_i1_aa', 0, 'بٰ', 'بٰ'),
('t7_p1_r1_i1-0', 'بٰٖٗ', 't7_p1_r1_i1_ee-0', 't7_p1_r1_i1_ee', 1, 'بٖ', 'بٖ'),
('t7_p1_r1_i1-0', 'بٰٖٗ', 't7_p1_r1_i1_oo-0', 't7_p1_r1_i1_oo', 2, 'بٗ', 'بٗ'),
('t7_p1_r1_i2-0', 'یٰٖٗ', 't7_p1_r1_i2_aa-0', 't7_p1_r1_i2_aa', 3, 'یٰ', 'یٰ'),
('t7_p1_r1_i2-0', 'یٰٖٗ', 't7_p1_r1_i2_ee-0', 't7_p1_r1_i2_ee', 4, 'یٖ', 'یٖ'),
('t7_p1_r1_i2-0', 'یٰٖٗ', 't7_p1_r1_i2_oo-0', 't7_p1_r1_i2_oo', 5, 'یٗ', 'یٗ'),
('t7_p1_r1_i3-0', 'رٰٖٗ', 't7_p1_r1_i3_aa-0', 't7_p1_r1_i3_aa', 6, 'رٰ', 'رٰ'),
('t7_p1_r1_i3-0', 'رٰٖٗ', 't7_p1_r1_i3_ee-0', 't7_p1_r1_i3_ee', 7, 'رٖ', 'رٖ'),
('t7_p1_r1_i3-0', 'رٰٖٗ', 't7_p1_r1_i3_oo-0', 't7_p1_r1_i3_oo', 8, 'رٗ', 'رٗ'),
('t7_p1_r2_i1-0', 'مٰٖٗ', 't7_p1_r2_i1_aa-0', 't7_p1_r2_i1_aa', 9, 'مٰ', 'مٰ'),
('t7_p1_r2_i1-0', 'مٰٖٗ', 't7_p1_r2_i1_ee-0', 't7_p1_r2_i1_ee', 10, 'مٖ', 'مٖ'),
('t7_p1_r2_i1-0', 'مٰٖٗ', 't7_p1_r2_i1_oo-0', 't7_p1_r2_i1_oo', 11, 'مٗ', 'مٗ'),
('t7_p1_r2_i2-0', 'لٰٖٗ', 't7_p1_r2_i2_aa-0', 't7_p1_r2_i2_aa', 12, 'لٰ', 'لٰ'),
('t7_p1_r2_i2-0', 'لٰٖٗ', 't7_p1_r2_i2_ee-0', 't7_p1_r2_i2_ee', 13, 'لٖ', 'لٖ'),
('t7_p1_r2_i2-0', 'لٰٖٗ', 't7_p1_r2_i2_oo-0', 't7_p1_r2_i2_oo', 14, 'لٗ', 'لٗ'),
('t7_p1_r2_i3-0', 'وٰٖٗ', 't7_p1_r2_i3_aa-0', 't7_p1_r2_i3_aa', 15, 'وٰ', 'وٰ'),
('t7_p1_r2_i3-0', 'وٰٖٗ', 't7_p1_r2_i3_ee-0', 't7_p1_r2_i3_ee', 16, 'وٖ', 'وٖ'),
('t7_p1_r2_i3-0', 'وٰٖٗ', 't7_p1_r2_i3_oo-0', 't7_p1_r2_i3_oo', 17, 'وٗ', 'وٗ'),
('t7_p1_r3_i1-0', 'نٰٖٗ', 't7_p1_r3_i1_aa-0', 't7_p1_r3_i1_aa', 18, 'نٰ', 'نٰ'),
('t7_p1_r3_i1-0', 'نٰٖٗ', 't7_p1_r3_i1_ee-0', 't7_p1_r3_i1_ee', 19, 'نٖ', 'نٖ'),
('t7_p1_r3_i1-0', 'نٰٖٗ', 't7_p1_r3_i1_oo-0', 't7_p1_r3_i1_oo', 20, 'نٗ', 'نٗ'),
('t7_p1_r3_i2-0', 'ءٰٖٗ', 't7_p1_r3_i2_aa-0', 't7_p1_r3_i2_aa', 21, 'ءٰ', 'ءٰ'),
('t7_p1_r3_i2-0', 'ءٰٖٗ', 't7_p1_r3_i2_ee-0', 't7_p1_r3_i2_ee', 22, 'ءٖ', 'ءٖ'),
('t7_p1_r3_i2-0', 'ءٰٖٗ', 't7_p1_r3_i2_oo-0', 't7_p1_r3_i2_oo', 23, 'ءٗ', 'ءٗ'),
('t7_p1_r3_i3-0', 'هٰٖٗ', 't7_p1_r3_i3_aa-0', 't7_p1_r3_i3_aa', 24, 'هٰ', 'هٰ'),
('t7_p1_r3_i3-0', 'هٰٖٗ', 't7_p1_r3_i3_ee-0', 't7_p1_r3_i3_ee', 25, 'هٖ', 'هٖ'),
('t7_p1_r3_i3-0', 'هٰٖٗ', 't7_p1_r3_i3_oo-0', 't7_p1_r3_i3_oo', 26, 'هٗ', 'هٗ'),
('t7_p1_r4_i1-0', 'عٰٖٗ', 't7_p1_r4_i1_aa-0', 't7_p1_r4_i1_aa', 27, 'عٰ', 'عٰ'),
('t7_p1_r4_i1-0', 'عٰٖٗ', 't7_p1_r4_i1_ee-0', 't7_p1_r4_i1_ee', 28, 'عٖ', 'عٖ'),
('t7_p1_r4_i1-0', 'عٰٖٗ', 't7_p1_r4_i1_oo-0', 't7_p1_r4_i1_oo', 29, 'عٗ', 'عٗ'),
('t7_p1_r4_i2-0', 'حٰٖٗ', 't7_p1_r4_i2_aa-0', 't7_p1_r4_i2_aa', 30, 'حٰ', 'حٰ'),
('t7_p1_r4_i2-0', 'حٰٖٗ', 't7_p1_r4_i2_ee-0', 't7_p1_r4_i2_ee', 31, 'حٖ', 'حٖ'),
('t7_p1_r4_i2-0', 'حٰٖٗ', 't7_p1_r4_i2_oo-0', 't7_p1_r4_i2_oo', 32, 'حٗ', 'حٗ'),
('t7_p1_r4_i3-0', 'غٰٖٗ', 't7_p1_r4_i3_aa-0', 't7_p1_r4_i3_aa', 33, 'غٰ', 'غٰ'),
('t7_p1_r4_i3-0', 'غٰٖٗ', 't7_p1_r4_i3_ee-0', 't7_p1_r4_i3_ee', 34, 'غٖ', 'غٖ'),
('t7_p1_r4_i3-0', 'غٰٖٗ', 't7_p1_r4_i3_oo-0', 't7_p1_r4_i3_oo', 35, 'غٗ', 'غٗ'),
('t7_p1_r5_i1-0', 'خٰٖٗ', 't7_p1_r5_i1_aa-0', 't7_p1_r5_i1_aa', 36, 'خٰ', 'خٰ'),
('t7_p1_r5_i1-0', 'خٰٖٗ', 't7_p1_r5_i1_ee-0', 't7_p1_r5_i1_ee', 37, 'خٖ', 'خٖ'),
('t7_p1_r5_i1-0', 'خٰٖٗ', 't7_p1_r5_i1_oo-0', 't7_p1_r5_i1_oo', 38, 'خٗ', 'خٗ'),
('t7_p1_r5_i2-0', 'تٰٖٗ', 't7_p1_r5_i2_aa-0', 't7_p1_r5_i2_aa', 39, 'تٰ', 'تٰ'),
('t7_p1_r5_i2-0', 'تٰٖٗ', 't7_p1_r5_i2_ee-0', 't7_p1_r5_i2_ee', 40, 'تٖ', 'تٖ'),
('t7_p1_r5_i2-0', 'تٰٖٗ', 't7_p1_r5_i2_oo-0', 't7_p1_r5_i2_oo', 41, 'تٗ', 'تٗ'),
('t7_p1_r5_i3-0', 'ثٰٖٗ', 't7_p1_r5_i3_aa-0', 't7_p1_r5_i3_aa', 42, 'ثٰ', 'ثٰ'),
('t7_p1_r5_i3-0', 'ثٰٖٗ', 't7_p1_r5_i3_ee-0', 't7_p1_r5_i3_ee', 43, 'ثٖ', 'ثٖ'),
('t7_p1_r5_i3-0', 'ثٰٖٗ', 't7_p1_r5_i3_oo-0', 't7_p1_r5_i3_oo', 44, 'ثٗ', 'ثٗ'),
('t7_p1_r6_i1-0', 'جٰٖٗ', 't7_p1_r6_i1_aa-0', 't7_p1_r6_i1_aa', 45, 'جٰ', 'جٰ'),
('t7_p1_r6_i1-0', 'جٰٖٗ', 't7_p1_r6_i1_ee-0', 't7_p1_r6_i1_ee', 46, 'جٖ', 'جٖ'),
('t7_p1_r6_i1-0', 'جٰٖٗ', 't7_p1_r6_i1_oo-0', 't7_p1_r6_i1_oo', 47, 'جٗ', 'جٗ'),
('t7_p1_r6_i2-0', 'دٰٖٗ', 't7_p1_r6_i2_aa-0', 't7_p1_r6_i2_aa', 48, 'دٰ', 'دٰ'),
('t7_p1_r6_i2-0', 'دٰٖٗ', 't7_p1_r6_i2_ee-0', 't7_p1_r6_i2_ee', 49, 'دٖ', 'دٖ'),
('t7_p1_r6_i2-0', 'دٰٖٗ', 't7_p1_r6_i2_oo-0', 't7_p1_r6_i2_oo', 50, 'دٗ', 'دٗ'),
('t7_p1_r6_i3-0', 'ذٰٖٗ', 't7_p1_r6_i3_aa-0', 't7_p1_r6_i3_aa', 51, 'ذٰ', 'ذٰ'),
('t7_p1_r6_i3-0', 'ذٰٖٗ', 't7_p1_r6_i3_ee-0', 't7_p1_r6_i3_ee', 52, 'ذٖ', 'ذٖ'),
('t7_p1_r6_i3-0', 'ذٰٖٗ', 't7_p1_r6_i3_oo-0', 't7_p1_r6_i3_oo', 53, 'ذٗ', 'ذٗ'),
('t7_p2_r1_i1-0', 'زٰٖٗ', 't7_p2_r1_i1_aa-0', 't7_p2_r1_i1_aa', 54, 'زٰ', 'زٰ'),
('t7_p2_r1_i1-0', 'زٰٖٗ', 't7_p2_r1_i1_ee-0', 't7_p2_r1_i1_ee', 55, 'زٖ', 'زٖ'),
('t7_p2_r1_i1-0', 'زٰٖٗ', 't7_p2_r1_i1_oo-0', 't7_p2_r1_i1_oo', 56, 'زٗ', 'زٗ'),
('t7_p2_r1_i2-0', 'سٰٖٗ', 't7_p2_r1_i2_aa-0', 't7_p2_r1_i2_aa', 57, 'سٰ', 'سٰ'),
('t7_p2_r1_i2-0', 'سٰٖٗ', 't7_p2_r1_i2_ee-0', 't7_p2_r1_i2_ee', 58, 'سٖ', 'سٖ'),
('t7_p2_r1_i2-0', 'سٰٖٗ', 't7_p2_r1_i2_oo-0', 't7_p2_r1_i2_oo', 59, 'سٗ', 'سٗ'),
('t7_p2_r1_i3-0', 'شٰٖٗ', 't7_p2_r1_i3_aa-0', 't7_p2_r1_i3_aa', 60, 'شٰ', 'شٰ'),
('t7_p2_r1_i3-0', 'شٰٖٗ', 't7_p2_r1_i3_ee-0', 't7_p2_r1_i3_ee', 61, 'شٖ', 'شٖ'),
('t7_p2_r1_i3-0', 'شٰٖٗ', 't7_p2_r1_i3_oo-0', 't7_p2_r1_i3_oo', 62, 'شٗ', 'شٗ'),
('t7_p2_r2_i1-0', 'صٰٖٗ', 't7_p2_r2_i1_aa-0', 't7_p2_r2_i1_aa', 63, 'صٰ', 'صٰ'),
('t7_p2_r2_i1-0', 'صٰٖٗ', 't7_p2_r2_i1_ee-0', 't7_p2_r2_i1_ee', 64, 'صٖ', 'صٖ'),
('t7_p2_r2_i1-0', 'صٰٖٗ', 't7_p2_r2_i1_oo-0', 't7_p2_r2_i1_oo', 65, 'صٗ', 'صٗ'),
('t7_p2_r2_i2-0', 'ضٰٖٗ', 't7_p2_r2_i2_aa-0', 't7_p2_r2_i2_aa', 66, 'ضٰ', 'ضٰ'),
('t7_p2_r2_i2-0', 'ضٰٖٗ', 't7_p2_r2_i2_ee-0', 't7_p2_r2_i2_ee', 67, 'ضٖ', 'ضٖ'),
('t7_p2_r2_i2-0', 'ضٰٖٗ', 't7_p2_r2_i2_oo-0', 't7_p2_r2_i2_oo', 68, 'ضٗ', 'ضٗ'),
('t7_p2_r2_i3-0', 'طٰٖٗ', 't7_p2_r2_i3_aa-0', 't7_p2_r2_i3_aa', 69, 'طٰ', 'طٰ'),
('t7_p2_r2_i3-0', 'طٰٖٗ', 't7_p2_r2_i3_ee-0', 't7_p2_r2_i3_ee', 70, 'طٖ', 'طٖ'),
('t7_p2_r2_i3-0', 'طٰٖٗ', 't7_p2_r2_i3_oo-0', 't7_p2_r2_i3_oo', 71, 'طٗ', 'طٗ'),
('t7_p2_r3_i1-0', 'ظٰٖٗ', 't7_p2_r3_i1_aa-0', 't7_p2_r3_i1_aa', 72, 'ظٰ', 'ظٰ'),
('t7_p2_r3_i1-0', 'ظٰٖٗ', 't7_p2_r3_i1_ee-0', 't7_p2_r3_i1_ee', 73, 'ظٖ', 'ظٖ'),
('t7_p2_r3_i1-0', 'ظٰٖٗ', 't7_p2_r3_i1_oo-0', 't7_p2_r3_i1_oo', 74, 'ظٗ', 'ظٗ'),
('t7_p2_r3_i2-0', 'فٰٖٗ', 't7_p2_r3_i2_aa-0', 't7_p2_r3_i2_aa', 75, 'فٰ', 'فٰ'),
('t7_p2_r3_i2-0', 'فٰٖٗ', 't7_p2_r3_i2_ee-0', 't7_p2_r3_i2_ee', 76, 'فٖ', 'فٖ'),
('t7_p2_r3_i2-0', 'فٰٖٗ', 't7_p2_r3_i2_oo-0', 't7_p2_r3_i2_oo', 77, 'فٗ', 'فٗ'),
('t7_p2_r3_i3-0', 'قٰٖٗ', 't7_p2_r3_i3_aa-0', 't7_p2_r3_i3_aa', 78, 'قٰ', 'قٰ'),
('t7_p2_r3_i3-0', 'قٰٖٗ', 't7_p2_r3_i3_ee-0', 't7_p2_r3_i3_ee', 79, 'قٖ', 'قٖ'),
('t7_p2_r3_i3-0', 'قٰٖٗ', 't7_p2_r3_i3_oo-0', 't7_p2_r3_i3_oo', 80, 'قٗ', 'قٗ'),
('t7_p2_r4_i1-0', 'كٰٖٗ', 't7_p2_r4_i1_aa-0', 't7_p2_r4_i1_aa', 81, 'كٰ', 'كٰ'),
('t7_p2_r4_i1-0', 'كٰٖٗ', 't7_p2_r4_i1_ee-0', 't7_p2_r4_i1_ee', 82, 'كٖ', 'كٖ'),
('t7_p2_r4_i1-0', 'كٰٖٗ', 't7_p2_r4_i1_oo-0', 't7_p2_r4_i1_oo', 83, 'كٗ', 'كٗ'),
('t7_p2_r4_i2-0', 'اٰٖٗ', 't7_p2_r4_i2_aa-0', 't7_p2_r4_i2_aa', 84, 'اٰ', 'اٰ'),
('t7_p2_r4_i2-0', 'اٰٖٗ', 't7_p2_r4_i2_ee-0', 't7_p2_r4_i2_ee', 85, 'اٖ', 'اٖ'),
('t7_p2_r4_i2-0', 'اٰٖٗ', 't7_p2_r4_i2_oo-0', 't7_p2_r4_i2_oo', 86, 'اٗ', 'اٗ'),
('t7_p2_r4_i3-0', 'هٰٖٗـ', 't7_p2_r4_i3_aa-0', 't7_p2_r4_i3_aa', 87, 'هٰـ', 'هٰ'),
('t7_p2_r4_i3-0', 'هٰٖٗـ', 't7_p2_r4_i3_ee-0', 't7_p2_r4_i3_ee', 88, 'هٖـ', 'هٖ'),
('t7_p2_r4_i3-0', 'هٰٖٗـ', 't7_p2_r4_i3_oo-0', 't7_p2_r4_i3_oo', 89, 'هٗـ', 'هٗ'),
('t7_p2_r5_i1-0', 'وٰٖٗ', 't7_p2_r5_i1_aa-0', 't7_p2_r5_i1_aa', 90, 'وٰ', 'وٰ'),
('t7_p2_r5_i1-0', 'وٰٖٗ', 't7_p2_r5_i1_ee-0', 't7_p2_r5_i1_ee', 91, 'وٖ', 'وٖ'),
('t7_p2_r5_i1-0', 'وٰٖٗ', 't7_p2_r5_i1_oo-0', 't7_p2_r5_i1_oo', 92, 'وٗ', 'وٗ'),
('t7_p2_r5_i2-0', 'هٰٖٗ', 't7_p2_r5_i2_aa-0', 't7_p2_r5_i2_aa', 93, 'هٰ', 'هٰ'),
('t7_p2_r5_i2-0', 'هٰٖٗ', 't7_p2_r5_i2_ee-0', 't7_p2_r5_i2_ee', 94, 'هٖ', 'هٖ'),
('t7_p2_r5_i2-0', 'هٰٖٗ', 't7_p2_r5_i2_oo-0', 't7_p2_r5_i2_oo', 95, 'هٗ', 'هٗ'),
('t7_p2_r5_i3-0', 'ءٰٖٗ', 't7_p2_r5_i3_aa-0', 't7_p2_r5_i3_aa', 96, 'ءٰ', 'ءٰ'),
('t7_p2_r5_i3-0', 'ءٰٖٗ', 't7_p2_r5_i3_ee-0', 't7_p2_r5_i3_ee', 97, 'ءٖ', 'ءٖ'),
('t7_p2_r5_i3-0', 'ءٰٖٗ', 't7_p2_r5_i3_oo-0', 't7_p2_r5_i3_oo', 98, 'ءٗ', 'ءٗ');

do $$ begin
  if (select count(*) from public.qaida_practice_items where takhti_number=7) <> 33
    or exists(select 1 from pg_temp.takhti7_vowels v
      left join public.qaida_practice_items c on c.id=v.old_id
      where c.id is null or c.takhti_number<>7 or c.display_text is distinct from v.old_display) then
    raise exception 'Takhti 7 catalog differs from the grouped source; inspect before applying.';
  end if;
  if exists(select 1 from public.recitation_attempts a
    join pg_temp.takhti7_vowels v on v.old_id=a.practice_item_id
    where a.status='submitted' and a.processing_until>now()) then
    raise exception 'Wait for the active Takhti 7 assessment before applying this migration.';
  end if;
end $$;

-- Carry uncleared skips to each individual sound, retaining the original rows.
insert into public.qaida_item_progress
  (parent_id,child_id,study_plan_item_id,takhti_number,item_id,status,attempts_count,skipped_at)
select s.parent_id,s.child_id,s.study_plan_item_id,7,v.id,'skipped',0,s.skipped_at
from public.learner_skipped_items s join pg_temp.takhti7_vowels v on v.old_id=s.item_id;

-- Detach retired catalog IDs; expected-text/audio/result snapshots remain intact.
update public.recitation_attempts a set
  status=case when a.status in ('pending','submitted') then 'failed' else a.status end,
  error_message=case when a.status in ('pending','submitted')
    then 'Takhti 7 now checks each vowel separately. Record a new attempt.' else a.error_message end,
  processing_token=null, processing_until=null, practice_item_id=null
where a.practice_item_id in (select old_id from pg_temp.takhti7_vowels);
delete from public.qaida_practice_items where takhti_number=7;
insert into public.qaida_practice_items
  (id,lesson_item_id,takhti_number,item_order,display_text,reference_text)
select id,lesson_item_id,7,item_order,display_text,reference_text from pg_temp.takhti7_vowels;

-- Active queues restart their grouped sounds as individual, uncredited targets.
-- Completed-session arrays and all historical progress remain unchanged.
update public.lesson_sessions s set
  scheduled_item_ids=array(select coalesce(v.id,q.id)
    from unnest(s.scheduled_item_ids) with ordinality q(id,ord)
    left join pg_temp.takhti7_vowels v on v.old_id=q.id order by q.ord,v.item_order),
  skipped_item_ids=array(select coalesce(v.id,q.id)
    from unnest(s.skipped_item_ids) with ordinality q(id,ord)
    left join pg_temp.takhti7_vowels v on v.old_id=q.id order by q.ord,v.item_order)
where s.takhti_number=7 and s.status in ('not_started','in_progress');
update public.lesson_sessions s set current_item_id=(select q.id
  from unnest(s.scheduled_item_ids) with ordinality q(id,ord)
  where not(q.id=any(s.completed_item_ids)) and not(q.id=any(s.skipped_item_ids))
  order by q.ord limit 1)
where s.takhti_number=7 and s.status in ('not_started','in_progress');
do $$ begin
  if exists(select 1 from public.lesson_sessions s
    where s.takhti_number=7 and s.status='in_progress'
      and (s.current_item_id is null or exists(select 1
        from unnest(s.scheduled_item_ids) q(id)
        left join public.qaida_practice_items c on c.id=q.id
        where c.id is null or c.takhti_number<>7))) then
    raise exception 'An active Takhti 7 queue cannot be converted safely; close it before migrating.';
  end if;
end $$;
commit;
