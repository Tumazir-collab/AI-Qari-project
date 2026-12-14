begin;

alter table public.study_plan_items
  drop constraint study_plan_items_takhti_catalog_range_check,
  add constraint study_plan_items_takhti_catalog_range_check
    check (takhti_number between 1 and 16) not valid;
alter table public.children
  drop constraint children_current_takhti_catalog_range_check,
  add constraint children_current_takhti_catalog_range_check
    check (current_takhti between 1 and 16);
alter table public.qaida_practice_items
  drop constraint qaida_practice_items_takhti_number_check,
  add constraint qaida_practice_items_takhti_number_check
    check (takhti_number between 1 and 16);
alter table public.learner_reward_events
  drop constraint learner_reward_events_takhti_number_check,
  add constraint learner_reward_events_takhti_number_check
    check (takhti_number between 1 and 16);

-- Change the boundary in the current definitions, including admin correction
-- and forecast functions. Fail if the expected migration history has drifted.
do $$
declare
  change record;
  definition text;
begin
  for change in select * from (values
    ('public.learner_curriculum_summary(uuid)', 'between 1 and 10', 'between 1 and 16'),
    ('public.learner_dashboard_summary(uuid,date)', 'takhti_number<=10', 'takhti_number<=16'),
    ('public.learner_dashboard_summary(uuid,date)', 'takhti_number=10', 'takhti_number=16'),
    ('qari_private.start_lesson_session(uuid)', 'takhti_number <= 10', 'takhti_number <= 16'),
    ('qari_private.start_lesson_session(uuid)', 'takhti_number=10', 'takhti_number=16'),
    ('qari_private.apply_learning_credit(uuid)', 'least(10,current_takhti+1)', 'least(16,current_takhti+1)'),
    ('qari_private.routine_projection(uuid,jsonb,date)', 'takhti<10', 'takhti<16'),
    ('qari_private.console_list(text,text,integer,text,timestamp with time zone,integer,text,text)',
      'between 1 and 10', 'between 1 and 16'),
    ('qari_private.correction_preview(uuid,uuid,text,integer)', 'least(10,current_takhti+1)', 'least(16,current_takhti+1)'),
    ('qari_private.commit_correction(uuid,uuid,uuid,text,integer,text,text)', 'least(10,current_takhti+1)', 'least(16,current_takhti+1)')
  ) as changes(signature, previous, expanded) loop
    definition := pg_get_functiondef(change.signature::regprocedure);
    if strpos(definition, change.previous) = 0 then
      raise exception 'Curriculum boundary differs in %', change.signature;
    end if;
    execute replace(definition, change.previous, change.expanded);
  end loop;
end $$;

insert into public.qaida_takhtis (takhti_number, title, sort_order, is_active)
values
  (11, 'Takhti 11 - Jazam in words', 11, true),
  (12, 'Takhti 12 - Tashdeed sounds', 12, true),
  (13, 'Takhti 13 - Tashdeed in words', 13, true),
  (14, 'Takhti 14 - Tashdeed in phrases', 14, true),
  (15, 'Takhti 15 - Tashdeed practice', 15, true),
  (16, 'Takhti 16 - Madd with Tashdeed', 16, true)
on conflict (takhti_number) do update set
  title = excluded.title, description = null,
  sort_order = excluded.sort_order, is_active = excluded.is_active;

-- New practice rows are generated from the bundled Dart catalog.
insert into public.qaida_practice_items
  (id, lesson_item_id, takhti_number, item_order, display_text, reference_text) values
  ('takhti_11/item_001-0', 'takhti_11/item_001', 11, 0, 'اَنۡتَ', 'اَنۡتَ'),
  ('takhti_11/item_002-0', 'takhti_11/item_002', 11, 1, 'اِهۡدِ', 'اِهۡدِ'),
  ('takhti_11/item_003-0', 'takhti_11/item_003', 11, 2, 'بَعۡدُ', 'بَعۡدُ'),
  ('takhti_11/item_004-0', 'takhti_11/item_004', 11, 3, 'بَطۡشَ', 'بَطۡشَ'),
  ('takhti_11/item_005-0', 'takhti_11/item_005', 11, 4, 'سَعۡىَ', 'سَعۡىَ'),
  ('takhti_11/item_006-0', 'takhti_11/item_006', 11, 5, 'كُنۡتُ', 'كُنۡتُ'),
  ('takhti_11/item_007-0', 'takhti_11/item_007', 11, 6, 'لَسۡتَ', 'لَسۡتَ'),
  ('takhti_11/item_008-0', 'takhti_11/item_008', 11, 7, 'اَمۡرٍ', 'اَمۡرٍ'),
  ('takhti_11/item_009-0', 'takhti_11/item_009', 11, 8, 'بَرۡدًا', 'بَرۡدًا'),
  ('takhti_11/item_010-0', 'takhti_11/item_010', 11, 9, 'جَمۡعًا', 'جَمۡعًا'),
  ('takhti_11/item_011-0', 'takhti_11/item_011', 11, 10, 'حَبْلٌ', 'حَبْلٌ'),
  ('takhti_11/item_012-0', 'takhti_11/item_012', 11, 11, 'خُسْرٍ', 'خُسْرٍ'),
  ('takhti_11/item_013-0', 'takhti_11/item_013', 11, 12, 'خَلْقًا', 'خَلْقًا'),
  ('takhti_11/item_014-0', 'takhti_11/item_014', 11, 13, 'سَبْحًا', 'سَبْحًا'),
  ('takhti_11/item_015-0', 'takhti_11/item_015', 11, 14, 'سَبْقًا', 'سَبْقًا'),
  ('takhti_11/item_016-0', 'takhti_11/item_016', 11, 15, 'شَاۡنٌ', 'شَاۡنٌ'),
  ('takhti_11/item_017-0', 'takhti_11/item_017', 11, 16, 'صُبْحًا', 'صُبْحًا'),
  ('takhti_11/item_018-0', 'takhti_11/item_018', 11, 17, 'ضَبْحًا', 'ضَبْحًا'),
  ('takhti_11/item_019-0', 'takhti_11/item_019', 11, 18, 'عَبْدًا', 'عَبْدًا'),
  ('takhti_11/item_020-0', 'takhti_11/item_020', 11, 19, 'عَدْنٍ', 'عَدْنٍ'),
  ('takhti_11/item_021-0', 'takhti_11/item_021', 11, 20, 'عَشْرٍ', 'عَشْرٍ'),
  ('takhti_11/item_022-0', 'takhti_11/item_022', 11, 21, 'عَصْفٍ', 'عَصْفٍ'),
  ('takhti_11/item_023-0', 'takhti_11/item_023', 11, 22, 'غَرْقًا', 'غَرْقًا'),
  ('takhti_11/item_024-0', 'takhti_11/item_024', 11, 23, 'غُلۡبًا', 'غُلۡبًا'),
  ('takhti_11/item_025-0', 'takhti_11/item_025', 11, 24, 'فَصْلٌ', 'فَصْلٌ'),
  ('takhti_11/item_026-0', 'takhti_11/item_026', 11, 25, 'قَدْحًا', 'قَدْحًا'),
  ('takhti_11/item_027-0', 'takhti_11/item_027', 11, 26, 'قَضْبًا', 'قَضْبًا'),
  ('takhti_11/item_028-0', 'takhti_11/item_028', 11, 27, 'كَاۡسًا', 'كَاۡسًا'),
  ('takhti_11/item_029-0', 'takhti_11/item_029', 11, 28, 'كَدْحًا', 'كَدْحًا'),
  ('takhti_11/item_030-0', 'takhti_11/item_030', 11, 29, 'لَغْوًا', 'لَغْوًا'),
  ('takhti_11/item_031-0', 'takhti_11/item_031', 11, 30, 'مِسْكٌ', 'مِسْكٌ'),
  ('takhti_11/item_032-0', 'takhti_11/item_032', 11, 31, 'نَخْلًا', 'نَخْلًا'),
  ('takhti_11/item_033-0', 'takhti_11/item_033', 11, 32, 'نَشْطًا', 'نَشْطًا'),
  ('takhti_11/item_034-0', 'takhti_11/item_034', 11, 33, 'نَفْسٍ', 'نَفْسٍ'),
  ('takhti_11/item_035-0', 'takhti_11/item_035', 11, 34, 'نَقۡعًا', 'نَقۡعًا'),
  ('takhti_11/item_036-0', 'takhti_11/item_036', 11, 35, 'يُسْرًا', 'يُسْرًا'),
  ('takhti_11/item_037-0', 'takhti_11/item_037', 11, 36, 'اَبْقٰى', 'اَبْقٰى'),
  ('takhti_11/item_038-0', 'takhti_11/item_038', 11, 37, 'تَرْضٰى', 'تَرْضٰى'),
  ('takhti_11/item_039-0', 'takhti_11/item_039', 11, 38, 'تَنْسٰى', 'تَنْسٰى'),
  ('takhti_11/item_040-0', 'takhti_11/item_040', 11, 39, 'يَخْشٰى', 'يَخْشٰى'),
  ('takhti_11/item_041-0', 'takhti_11/item_041', 11, 40, 'يَسْعٰى', 'يَسْعٰى'),
  ('takhti_11/item_042-0', 'takhti_11/item_042', 11, 41, 'يَتْلُوْا', 'يَتْلُوْا'),
  ('takhti_11/item_043-0', 'takhti_11/item_043', 11, 42, 'يَدْعُوْا', 'يَدْعُوْا'),
  ('takhti_11/item_044-0', 'takhti_11/item_044', 11, 43, 'تَجْرِىْ', 'تَجْرِىْ'),
  ('takhti_11/item_045-0', 'takhti_11/item_045', 11, 44, 'يَهْدِىْ', 'يَهْدِىْ'),
  ('takhti_11/item_046-0', 'takhti_11/item_046', 11, 45, 'يُغۡنِىۡ', 'يُغۡنِىۡ'),
  ('takhti_11/item_047-0', 'takhti_11/item_047', 11, 46, 'اَلْقَتْ', 'اَلْقَتْ'),
  ('takhti_11/item_048-0', 'takhti_11/item_048', 11, 47, 'اَمْهِلْ', 'اَمْهِلْ'),
  ('takhti_11/item_049-0', 'takhti_11/item_049', 11, 48, 'اِقْرَأْ', 'اِقْرَأْ'),
  ('takhti_11/item_050-0', 'takhti_11/item_050', 11, 49, 'فَارْغَبْ', 'فَارْغَبْ'),
  ('takhti_11/item_051-0', 'takhti_11/item_051', 11, 50, 'فَانْصَبْ', 'فَانْصَبْ'),
  ('takhti_11/item_052-0', 'takhti_11/item_052', 11, 51, 'وَانْحَرْ', 'وَانْحَرْ'),
  ('takhti_11/item_053-0', 'takhti_11/item_053', 11, 52, 'اَخْرَجَ', 'اَخْرَجَ'),
  ('takhti_11/item_054-0', 'takhti_11/item_054', 11, 53, 'اَرْسَلَ', 'اَرْسَلَ'),
  ('takhti_11/item_055-0', 'takhti_11/item_055', 11, 54, 'اَغْطَشَ', 'اَغْطَشَ'),
  ('takhti_11/item_056-0', 'takhti_11/item_056', 11, 55, 'اَفْلَحَ', 'اَفْلَحَ'),
  ('takhti_11/item_057-0', 'takhti_11/item_057', 11, 56, 'اَكْرَمَ', 'اَكْرَمَ'),
  ('takhti_11/item_058-0', 'takhti_11/item_058', 11, 57, 'اَلْهَمَ', 'اَلْهَمَ'),
  ('takhti_11/item_059-0', 'takhti_11/item_059', 11, 58, 'اَنْشَرَ', 'اَنْشَرَ'),
  ('takhti_11/item_060-0', 'takhti_11/item_060', 11, 59, 'اَنْقَضَ', 'اَنْقَضَ'),
  ('takhti_11/item_061-0', 'takhti_11/item_061', 11, 60, 'دَمْدَمَ', 'دَمْدَمَ'),
  ('takhti_11/item_062-0', 'takhti_11/item_062', 11, 61, 'عَسْعَسَ', 'عَسْعَسَ'),
  ('takhti_11/item_063-0', 'takhti_11/item_063', 11, 62, 'اَعْبُدُ', 'اَعْبُدُ'),
  ('takhti_11/item_064-0', 'takhti_11/item_064', 11, 63, 'نَعْبُدُ', 'نَعْبُدُ'),
  ('takhti_11/item_065-0', 'takhti_11/item_065', 11, 64, 'يَخْرُجُ', 'يَخْرُجُ'),
  ('takhti_11/item_066-0', 'takhti_11/item_066', 11, 65, 'يَحْسَبُ', 'يَحْسَبُ'),
  ('takhti_11/item_067-0', 'takhti_11/item_067', 11, 66, 'يَشْرَبُ', 'يَشْرَبُ'),
  ('takhti_11/item_068-0', 'takhti_11/item_068', 11, 67, 'يَشْهَدُ', 'يَشْهَدُ'),
  ('takhti_11/item_069-0', 'takhti_11/item_069', 11, 68, 'تَرْهَقُ', 'تَرْهَقُ'),
  ('takhti_11/item_070-0', 'takhti_11/item_070', 11, 69, 'تَعْرِفُ', 'تَعْرِفُ'),
  ('takhti_11/item_071-0', 'takhti_11/item_071', 11, 70, 'اُقْسِمـُ', 'اُقْسِمُ'),
  ('takhti_11/item_072-0', 'takhti_11/item_072', 11, 71, 'يُبْدِئُ', 'يُبْدِئُ'),
  ('takhti_11/item_073-0', 'takhti_11/item_073', 11, 72, 'يُنْفَخُ', 'يُنْفَخُ'),
  ('takhti_11/item_074-0', 'takhti_11/item_074', 11, 73, 'يَنْقَلِبُ', 'يَنْقَلِبُ'),
  ('takhti_11/item_075-0', 'takhti_11/item_075', 11, 74, 'يُوَسْوِسُ', 'يُوَسْوِسُ'),
  ('takhti_11/item_076-0', 'takhti_11/item_076', 11, 75, 'ثَقُلَتْ', 'ثَقُلَتْ'),
  ('takhti_11/item_077-0', 'takhti_11/item_077', 11, 76, 'حُشِرَتْ', 'حُشِرَتْ'),
  ('takhti_11/item_078-0', 'takhti_11/item_078', 11, 77, 'سُطِحَتْ', 'سُطِحَتْ'),
  ('takhti_11/item_079-0', 'takhti_11/item_079', 11, 78, 'كُشِطَتْ', 'كُشِطَتْ'),
  ('takhti_11/item_080-0', 'takhti_11/item_080', 11, 79, 'نُشِرَتْ', 'نُشِرَتْ'),
  ('takhti_11/item_081-0', 'takhti_11/item_081', 11, 80, 'نُصِبَتْ', 'نُصِبَتْ'),
  ('takhti_11/item_082-0', 'takhti_11/item_082', 11, 81, 'اَثَرْنَ', 'اَثَرْنَ'),
  ('takhti_11/item_083-0', 'takhti_11/item_083', 11, 82, 'وَسَطْنَ', 'وَسَطْنَ'),
  ('takhti_11/item_084-0', 'takhti_11/item_084', 11, 83, 'فَرَغْتَ', 'فَرَغْتَ'),
  ('takhti_11/item_085-0', 'takhti_11/item_085', 11, 84, 'تَاْتُوْنَ', 'تَاْتُوْنَ'),
  ('takhti_11/item_086-0', 'takhti_11/item_086', 11, 85, 'يُسۡقَوۡنَ', 'يُسۡقَوۡنَ'),
  ('takhti_11/item_087-0', 'takhti_11/item_087', 11, 86, 'يَفْعَلُوْنَ', 'يَفْعَلُوْنَ'),
  ('takhti_11/item_088-0', 'takhti_11/item_088', 11, 87, 'يَعۡمَلُوۡنَ', 'يَعۡمَلُوۡنَ'),
  ('takhti_11/item_089-0', 'takhti_11/item_089', 11, 88, 'يَعۡلَمُوۡنَ', 'يَعۡلَمُوۡنَ'),
  ('takhti_11/item_090-0', 'takhti_11/item_090', 11, 89, 'يَضۡحَكُوۡنَ', 'يَضۡحَكُوۡنَ'),
  ('takhti_11/item_091-0', 'takhti_11/item_091', 11, 90, 'يَكۡسِبُوۡنَ', 'يَكۡسِبُوۡنَ'),
  ('takhti_11/item_092-0', 'takhti_11/item_092', 11, 91, 'يَدۡخُلُوۡنَ', 'يَدۡخُلُوۡنَ'),
  ('takhti_11/item_093-0', 'takhti_11/item_093', 11, 92, 'يَنۡظُرُوۡنَ', 'يَنۡظُرُوۡنَ'),
  ('takhti_11/item_094-0', 'takhti_11/item_094', 11, 93, 'تَعۡبُدُوۡنَ', 'تَعۡبُدُوۡنَ'),
  ('takhti_11/item_095-0', 'takhti_11/item_095', 11, 94, 'اَنْعَمْتَ', 'اَنْعَمْتَ'),
  ('takhti_11/item_096-0', 'takhti_11/item_096', 11, 95, 'اَنۡذَرۡنَا', 'اَنۡذَرۡنَا'),
  ('takhti_11/item_097-0', 'takhti_11/item_097', 11, 96, 'اَنۡزَلۡنَا', 'اَنۡزَلۡنَا'),
  ('takhti_11/item_098-0', 'takhti_11/item_098', 11, 97, 'خَلَقْنَا', 'خَلَقْنَا'),
  ('takhti_11/item_099-0', 'takhti_11/item_099', 11, 98, 'رَفَعْنَا', 'رَفَعْنَا'),
  ('takhti_11/item_100-0', 'takhti_11/item_100', 11, 99, 'وَضَعْنَا', 'وَضَعْنَا'),
  ('takhti_11/item_101-0', 'takhti_11/item_101', 11, 100, 'نُطْفَةٍ', 'نُطْفَةٍ'),
  ('takhti_11/item_102-0', 'takhti_11/item_102', 11, 101, 'عِبْرَةٌ', 'عِبْرَةٌ'),
  ('takhti_11/item_103-0', 'takhti_11/item_103', 11, 102, 'زَجْرَةٌ', 'زَجْرَةٌ'),
  ('takhti_11/item_104-0', 'takhti_11/item_104', 11, 103, 'تَذْكِرَةٌ', 'تَذْكِرَةٌ'),
  ('takhti_11/item_105-0', 'takhti_11/item_105', 11, 104, 'مُسْفِرَةٌ', 'مُسْفِرَةٌ'),
  ('takhti_11/item_106-0', 'takhti_11/item_106', 11, 105, 'مُؤْصَدَةٌ', 'مُؤْصَدَةٌ'),
  ('takhti_11/item_107-0', 'takhti_11/item_107', 11, 106, 'مَسْغَبَةٍ', 'مَسْغَبَةٍ'),
  ('takhti_11/item_108-0', 'takhti_11/item_108', 11, 107, 'مَقْرَبَةٍ', 'مَقْرَبَةٍ'),
  ('takhti_11/item_109-0', 'takhti_11/item_109', 11, 108, 'مَتْرَبَةٍ', 'مَتْرَبَةٍ'),
  ('takhti_11/item_110-0', 'takhti_11/item_110', 11, 109, 'تَضْلِيْلٍ', 'تَضْلِيْلٍ'),
  ('takhti_11/item_111-0', 'takhti_11/item_111', 11, 110, 'تَقْوِيْمـٍ', 'تَقْوِيْمٍ'),
  ('takhti_11/item_112-0', 'takhti_11/item_112', 11, 111, 'تَكۡذِيۡبٍ', 'تَكۡذِيۡبٍ'),
  ('takhti_11/item_113-0', 'takhti_11/item_113', 11, 112, 'تَسۡنِيۡمـٍ', 'تَسۡنِيۡمٍ'),
  ('takhti_11/item_114-0', 'takhti_11/item_114', 11, 113, 'مِسۡكِيۡنًـا', 'مِسۡكِيۡنًا'),
  ('takhti_11/item_115-0', 'takhti_11/item_115', 11, 114, 'مَمْنُوْنٍ', 'مَمْنُوْنٍ'),
  ('takhti_11/item_116-0', 'takhti_11/item_116', 11, 115, 'مَحْفُوْظٍ', 'مَحْفُوْظٍ'),
  ('takhti_11/item_117-0', 'takhti_11/item_117', 11, 116, 'مَخْتُوْمٍ', 'مَخْتُوْمٍ'),
  ('takhti_11/item_118-0', 'takhti_11/item_118', 11, 117, 'مَسۡرُوۡرًا', 'مَسۡرُوۡرًا'),
  ('takhti_11/item_119-0', 'takhti_11/item_119', 11, 118, 'مَشْهُوْدٍ', 'مَشْهُوْدٍ'),
  ('takhti_11/item_120-0', 'takhti_11/item_120', 11, 119, 'اَبْوَابًا', 'اَبْوَابًا'),
  ('takhti_11/item_121-0', 'takhti_11/item_121', 11, 120, 'مَصْفُوْفَةٍ', 'مَصْفُوْفَةٍ'),
  ('takhti_11/item_122-0', 'takhti_11/item_122', 11, 121, 'اَزْوَاجًا', 'اَزْوَاجًا'),
  ('takhti_11/item_123-0', 'takhti_11/item_123', 11, 122, 'اَشْتَاتًا', 'اَشْتَاتًا'),
  ('takhti_11/item_124-0', 'takhti_11/item_124', 11, 123, 'اِطْعٰمـٌ', 'اِطْعٰمٌ'),
  ('takhti_11/item_125-0', 'takhti_11/item_125', 11, 124, 'اَعْنَابًا', 'اَعْنَابًا'),
  ('takhti_11/item_126-0', 'takhti_11/item_126', 11, 125, 'اَفْوَاجًا', 'اَفْوَاجًا'),
  ('takhti_11/item_127-0', 'takhti_11/item_127', 11, 126, 'اَلْفَافًا', 'اَلْفَافًا'),
  ('takhti_11/item_128-0', 'takhti_11/item_128', 11, 127, 'قُرْاٰنٌ', 'قُرْاٰنٌ'),
  ('takhti_11/item_129-0', 'takhti_11/item_129', 11, 128, 'اَلْحَمْدُ', 'اَلْحَمْدُ'),
  ('takhti_11/item_130-0', 'takhti_11/item_130', 11, 129, 'وَالْفَجْرِ', 'وَالْفَجْرِ'),
  ('takhti_11/item_131-0', 'takhti_11/item_131', 11, 130, 'وَالْفَتْحُ', 'وَالْفَتْحُ'),
  ('takhti_11/item_132-0', 'takhti_11/item_132', 11, 131, 'وَالْعَصْرِ', 'وَالْعَصْرِ'),
  ('takhti_11/item_133-0', 'takhti_11/item_133', 11, 132, 'مِنَ الْمُعْصِرٰتِ', 'مِنَ الْمُعْصِرٰتِ'),
  ('takhti_11/item_134-0', 'takhti_11/item_134', 11, 133, 'مَعَ الْعُسْرِ', 'مَعَ الْعُسْرِ'),
  ('takhti_11/item_135-0', 'takhti_11/item_135', 11, 134, 'مَا الْقَارِعَةُ', 'مَا الْقَارِعَةُ'),
  ('takhti_11/item_136-0', 'takhti_11/item_136', 11, 135, 'وَاِذَا الۡمَوۡءُوۡدَةُ', 'وَاِذَا الۡمَوۡءُوۡدَةُ'),
  ('takhti_11/item_137-0', 'takhti_11/item_137', 11, 136, 'يَنْظُرُ الْمَرْءُ', 'يَنْظُرُ الْمَرْءُ'),
  ('takhti_11/item_138-0', 'takhti_11/item_138', 11, 137, 'كَالْفَرَاشِ الْمَبْثُوثِ', 'كَالْفَرَاشِ الْمَبْثُوثِ'),
  ('takhti_11/item_139-0', 'takhti_11/item_139', 11, 138, 'كَالْعِهْنِ الْمَنْفُوشِ', 'كَالْعِهْنِ الْمَنْفُوشِ'),
  ('takhti_11/item_140-0', 'takhti_11/item_140', 11, 139, 'لَيْلَةُ الْقَدْرِ', 'لَيْلَةُ الْقَدْرِ'),
  ('takhti_11/item_141-0', 'takhti_11/item_141', 11, 140, 'اَخْرَجَتِ اَلْاَرْضُ', 'اَخْرَجَتِ اَلْاَرْضُ'),
  ('takhti_11/item_142-0', 'takhti_11/item_142', 11, 141, 'مِنْ أَهْلِ الْكِتَابِ', 'مِنْ أَهْلِ الْكِتَابِ'),
  ('takhti_11/item_143-0', 'takhti_11/item_143', 11, 142, 'عِنْدَ ذِى الۡعَرۡشِ', 'عِنْدَ ذِى الۡعَرۡشِ'),
  ('takhti_11/item_144-0', 'takhti_11/item_144', 11, 143, 'يَمۡنَعُوۡنَ الۡمَاعُوۡنَ', 'يَمۡنَعُوۡنَ الۡمَاعُوۡنَ'),
  ('takhti_11/item_145-0', 'takhti_11/item_145', 11, 144, 'وَهُوَ الْغَفُورُ الْوَدُودُ ذُو الْعَرْشِ الْمَجِيدُ', 'وَهُوَ الْغَفُورُ الْوَدُودُ ذُو الْعَرْشِ الْمَجِيدُ'),
  ('takhti_11/item_146-0', 'takhti_11/item_146', 11, 145, 'لَقَدْ خَلَقۡنَا الۡاِنۡسَانَ فِىۡ اَحۡسَنِ تَقۡوِيۡمٍ', 'لَقَدْ خَلَقۡنَا الۡاِنۡسَانَ فِىۡ اَحۡسَنِ تَقۡوِيۡمٍ'),
  ('takhti_11/item_147-0', 'takhti_11/item_147', 11, 146, 'اَعۡطَيۡنٰكَ الۡكَوۡثَرَ', 'اَعۡطَيۡنٰكَ الۡكَوۡثَرَ'),
  ('takhti_11/item_148-0', 'takhti_11/item_148', 11, 147, 'اٰلۡـٰٔنَ', 'اٰلٰۡٔنَ'),
  ('takhti_12/item_001-0', 'takhti_12/item_001', 12, 0, 'اَبَّ', 'اَبَّ'),
  ('takhti_12/item_002-0', 'takhti_12/item_002', 12, 1, 'اَبِّ', 'اَبِّ'),
  ('takhti_12/item_003-0', 'takhti_12/item_003', 12, 2, 'اَبُّ', 'اَبُّ'),
  ('takhti_12/item_004-0', 'takhti_12/item_004', 12, 3, 'اِبَّ', 'اِبَّ'),
  ('takhti_12/item_005-0', 'takhti_12/item_005', 12, 4, 'اِبِّ', 'اِبِّ'),
  ('takhti_12/item_006-0', 'takhti_12/item_006', 12, 5, 'اِبُّ', 'اِبُّ'),
  ('takhti_12/item_007-0', 'takhti_12/item_007', 12, 6, 'اُبَّ', 'اُبَّ'),
  ('takhti_12/item_008-0', 'takhti_12/item_008', 12, 7, 'اُبِّ', 'اُبِّ'),
  ('takhti_12/item_009-0', 'takhti_12/item_009', 12, 8, 'اُبُّ', 'اُبُّ'),
  ('takhti_12/item_010-0', 'takhti_12/item_010', 12, 9, 'اَبًّا', 'اَبًّا'),
  ('takhti_12/item_011-0', 'takhti_12/item_011', 12, 10, 'اَبٍّ', 'اَبٍّ'),
  ('takhti_12/item_012-0', 'takhti_12/item_012', 12, 11, 'اَبٌّ', 'اَبٌّ'),
  ('takhti_12/item_013-0', 'takhti_12/item_013', 12, 12, 'اِبًّا', 'اِبًّا'),
  ('takhti_12/item_014-0', 'takhti_12/item_014', 12, 13, 'اِبٍّ', 'اِبٍّ'),
  ('takhti_12/item_015-0', 'takhti_12/item_015', 12, 14, 'اِبٌّ', 'اِبٌّ'),
  ('takhti_12/item_016-0', 'takhti_12/item_016', 12, 15, 'اُبًّا', 'اُبًّا'),
  ('takhti_12/item_017-0', 'takhti_12/item_017', 12, 16, 'اُبٍّ', 'اُبٍّ'),
  ('takhti_12/item_018-0', 'takhti_12/item_018', 12, 17, 'اُبٌّ', 'اُبٌّ'),
  ('takhti_12/item_019-0', 'takhti_12/item_019', 12, 18, 'اَتَّ', 'اَتَّ'),
  ('takhti_12/item_020-0', 'takhti_12/item_020', 12, 19, 'اَتِّ', 'اَتِّ'),
  ('takhti_12/item_021-0', 'takhti_12/item_021', 12, 20, 'اَتُّ', 'اَتُّ'),
  ('takhti_12/item_022-0', 'takhti_12/item_022', 12, 21, 'اِتَّ', 'اِتَّ'),
  ('takhti_12/item_023-0', 'takhti_12/item_023', 12, 22, 'اِتِّ', 'اِتِّ'),
  ('takhti_12/item_024-0', 'takhti_12/item_024', 12, 23, 'اِتُّ', 'اِتُّ'),
  ('takhti_12/item_025-0', 'takhti_12/item_025', 12, 24, 'اُتَّ', 'اُتَّ'),
  ('takhti_12/item_026-0', 'takhti_12/item_026', 12, 25, 'اُتِّ', 'اُتِّ'),
  ('takhti_12/item_027-0', 'takhti_12/item_027', 12, 26, 'اُتُّ', 'اُتُّ'),
  ('takhti_12/item_028-0', 'takhti_12/item_028', 12, 27, 'اَتًّا', 'اَتًّا'),
  ('takhti_12/item_029-0', 'takhti_12/item_029', 12, 28, 'اَتٍّ', 'اَتٍّ'),
  ('takhti_12/item_030-0', 'takhti_12/item_030', 12, 29, 'اَتٌّ', 'اَتٌّ'),
  ('takhti_12/item_031-0', 'takhti_12/item_031', 12, 30, 'اِتًّا', 'اِتًّا'),
  ('takhti_12/item_032-0', 'takhti_12/item_032', 12, 31, 'اِتٍّ', 'اِتٍّ'),
  ('takhti_12/item_033-0', 'takhti_12/item_033', 12, 32, 'اِتٌّ', 'اِتٌّ'),
  ('takhti_12/item_034-0', 'takhti_12/item_034', 12, 33, 'اُتًّا', 'اُتًّا'),
  ('takhti_12/item_035-0', 'takhti_12/item_035', 12, 34, 'اُتٍّ', 'اُتٍّ'),
  ('takhti_12/item_036-0', 'takhti_12/item_036', 12, 35, 'اُتٌّ', 'اُتٌّ'),
  ('takhti_12/item_037-0', 'takhti_12/item_037', 12, 36, 'اَثَّ', 'اَثَّ'),
  ('takhti_12/item_038-0', 'takhti_12/item_038', 12, 37, 'اَثِّ', 'اَثِّ'),
  ('takhti_12/item_039-0', 'takhti_12/item_039', 12, 38, 'اَثُّ', 'اَثُّ'),
  ('takhti_12/item_040-0', 'takhti_12/item_040', 12, 39, 'اِثَّ', 'اِثَّ'),
  ('takhti_12/item_041-0', 'takhti_12/item_041', 12, 40, 'اِثِّ', 'اِثِّ'),
  ('takhti_12/item_042-0', 'takhti_12/item_042', 12, 41, 'اِثُّ', 'اِثُّ'),
  ('takhti_12/item_043-0', 'takhti_12/item_043', 12, 42, 'اُثَّ', 'اُثَّ'),
  ('takhti_12/item_044-0', 'takhti_12/item_044', 12, 43, 'اُثِّ', 'اُثِّ'),
  ('takhti_12/item_045-0', 'takhti_12/item_045', 12, 44, 'اُثُّ', 'اُثُّ'),
  ('takhti_12/item_046-0', 'takhti_12/item_046', 12, 45, 'اَثًّا', 'اَثًّا'),
  ('takhti_12/item_047-0', 'takhti_12/item_047', 12, 46, 'اَثٍّ', 'اَثٍّ'),
  ('takhti_12/item_048-0', 'takhti_12/item_048', 12, 47, 'اَثٌّ', 'اَثٌّ'),
  ('takhti_12/item_049-0', 'takhti_12/item_049', 12, 48, 'اِثًّا', 'اِثًّا'),
  ('takhti_12/item_050-0', 'takhti_12/item_050', 12, 49, 'اِثٍّ', 'اِثٍّ'),
  ('takhti_12/item_051-0', 'takhti_12/item_051', 12, 50, 'اِثٌّ', 'اِثٌّ'),
  ('takhti_12/item_052-0', 'takhti_12/item_052', 12, 51, 'اُثًّا', 'اُثًّا'),
  ('takhti_12/item_053-0', 'takhti_12/item_053', 12, 52, 'اُثٍّ', 'اُثٍّ'),
  ('takhti_12/item_054-0', 'takhti_12/item_054', 12, 53, 'اُثٌّ', 'اُثٌّ'),
  ('takhti_12/item_055-0', 'takhti_12/item_055', 12, 54, 'اَجَّ', 'اَجَّ'),
  ('takhti_12/item_056-0', 'takhti_12/item_056', 12, 55, 'اَجِّ', 'اَجِّ'),
  ('takhti_12/item_057-0', 'takhti_12/item_057', 12, 56, 'اَجُّ', 'اَجُّ'),
  ('takhti_12/item_058-0', 'takhti_12/item_058', 12, 57, 'اِجَّ', 'اِجَّ'),
  ('takhti_12/item_059-0', 'takhti_12/item_059', 12, 58, 'اِجِّ', 'اِجِّ'),
  ('takhti_12/item_060-0', 'takhti_12/item_060', 12, 59, 'اِجُّ', 'اِجُّ'),
  ('takhti_12/item_061-0', 'takhti_12/item_061', 12, 60, 'اُجَّ', 'اُجَّ'),
  ('takhti_12/item_062-0', 'takhti_12/item_062', 12, 61, 'اُجِّ', 'اُجِّ'),
  ('takhti_12/item_063-0', 'takhti_12/item_063', 12, 62, 'اُجُّ', 'اُجُّ'),
  ('takhti_12/item_064-0', 'takhti_12/item_064', 12, 63, 'اَجًّا', 'اَجًّا'),
  ('takhti_12/item_065-0', 'takhti_12/item_065', 12, 64, 'اَجٍّ', 'اَجٍّ'),
  ('takhti_12/item_066-0', 'takhti_12/item_066', 12, 65, 'اَجٌّ', 'اَجٌّ'),
  ('takhti_12/item_067-0', 'takhti_12/item_067', 12, 66, 'اِجًّا', 'اِجًّا'),
  ('takhti_12/item_068-0', 'takhti_12/item_068', 12, 67, 'اِجٍّ', 'اِجٍّ'),
  ('takhti_12/item_069-0', 'takhti_12/item_069', 12, 68, 'اِجٌّ', 'اِجٌّ'),
  ('takhti_13/item_001-0', 'takhti_13/item_001', 13, 0, 'بُرِّزَ', 'بُرِّزَ'),
  ('takhti_13/item_002-0', 'takhti_13/item_002', 13, 1, 'حُصِّلَ', 'حُصِّلَ'),
  ('takhti_13/item_003-0', 'takhti_13/item_003', 13, 2, 'صَدَّقَ', 'صَدَّقَ'),
  ('takhti_13/item_004-0', 'takhti_13/item_004', 13, 3, 'عَدَّدَ', 'عَدَّدَ'),
  ('takhti_13/item_005-0', 'takhti_13/item_005', 13, 4, 'قَدَّرَ', 'قَدَّرَ'),
  ('takhti_13/item_006-0', 'takhti_13/item_006', 13, 5, 'كَذَّبَ', 'كَذَّبَ'),
  ('takhti_13/item_007-0', 'takhti_13/item_007', 13, 6, 'نَعَّمـَ', 'نَعَّمَ'),
  ('takhti_13/item_008-0', 'takhti_13/item_008', 13, 7, 'يَظُنُّ', 'يَظُنُّ'),
  ('takhti_13/item_009-0', 'takhti_13/item_009', 13, 8, 'يَحُضُّ', 'يَحُضُّ'),
  ('takhti_13/item_010-0', 'takhti_13/item_010', 13, 9, 'جَنَّةٍ', 'جَنَّةٍ'),
  ('takhti_13/item_011-0', 'takhti_13/item_011', 13, 10, 'ذَرَّةٍ', 'ذَرَّةٍ'),
  ('takhti_13/item_012-0', 'takhti_13/item_012', 13, 11, 'كُوَّةٍ', 'كُوَّةٍ'),
  ('takhti_13/item_013-0', 'takhti_13/item_013', 13, 12, 'كَرَّةٌ', 'كَرَّةٌ'),
  ('takhti_13/item_014-0', 'takhti_13/item_014', 13, 13, 'سُعِّرَتْ', 'سُعِّرَتْ'),
  ('takhti_13/item_015-0', 'takhti_13/item_015', 13, 14, 'قَدَّمَتْ', 'قَدَّمَتْ'),
  ('takhti_13/item_016-0', 'takhti_13/item_016', 13, 15, 'كَذَّبَتْ', 'كَذَّبَتْ'),
  ('takhti_13/item_017-0', 'takhti_13/item_017', 13, 16, 'زُوِّجَتْ', 'زُوِّجَتْ'),
  ('takhti_13/item_018-0', 'takhti_13/item_018', 13, 17, 'سُجِّرَتْ', 'سُجِّرَتْ'),
  ('takhti_13/item_019-0', 'takhti_13/item_019', 13, 18, 'فُجِّرَتْ', 'فُجِّرَتْ'),
  ('takhti_13/item_020-0', 'takhti_13/item_020', 13, 19, 'سُيِّرَتۡ', 'سُيِّرَتۡ'),
  ('takhti_13/item_021-0', 'takhti_13/item_021', 13, 20, 'عُطِّلَتۡ', 'عُطِّلَتۡ'),
  ('takhti_13/item_022-0', 'takhti_13/item_022', 13, 21, 'كُوِّرَتۡ', 'كُوِّرَتۡ'),
  ('takhti_13/item_023-0', 'takhti_13/item_023', 13, 22, 'تَطَّلِعُ', 'تَطَّلِعُ'),
  ('takhti_13/item_024-0', 'takhti_13/item_024', 13, 23, 'تُحَدِّثُ', 'تُحَدِّثُ'),
  ('takhti_13/item_025-0', 'takhti_13/item_025', 13, 24, 'نُيَسِّرُهُمـُ', 'نُيَسِّرُهُمُ'),
  ('takhti_13/item_026-0', 'takhti_13/item_026', 13, 25, 'اَلۡبَيِّنَةُ', 'اَلۡبَيِّنَةُ'),
  ('takhti_13/item_027-0', 'takhti_13/item_027', 13, 26, 'قَيِّمَةٌ', 'قَيِّمَةٌ'),
  ('takhti_13/item_028-0', 'takhti_13/item_028', 13, 27, 'عَشِيَّةً', 'عَشِيَّةً'),
  ('takhti_13/item_029-0', 'takhti_13/item_029', 13, 28, 'مُذَكِّرٌ', 'مُذَكِّرٌ'),
  ('takhti_13/item_030-0', 'takhti_13/item_030', 13, 29, 'اَيَّانَ', 'اَيَّانَ'),
  ('takhti_13/item_031-0', 'takhti_13/item_031', 13, 30, 'اِيَّاكَ', 'اِيَّاكَ'),
  ('takhti_13/item_032-0', 'takhti_13/item_032', 13, 31, 'لِلّٰهِ', 'لِلّٰهِ'),
  ('takhti_13/item_033-0', 'takhti_13/item_033', 13, 32, 'تَجَلّٰى', 'تَجَلّٰى'),
  ('takhti_13/item_034-0', 'takhti_13/item_034', 13, 33, 'تَصَدّٰى', 'تَصَدّٰى'),
  ('takhti_13/item_035-0', 'takhti_13/item_035', 13, 34, 'تَذَكّٰى', 'تَذَكّٰى'),
  ('takhti_13/item_036-0', 'takhti_13/item_036', 13, 35, 'تَوَلّٰى', 'تَوَلّٰى'),
  ('takhti_13/item_037-0', 'takhti_13/item_037', 13, 36, 'تَوَّابًا', 'تَوَّابًا'),
  ('takhti_13/item_038-0', 'takhti_13/item_038', 13, 37, 'ثَجَّاجًا', 'ثَجَّاجًا'),
  ('takhti_13/item_039-0', 'takhti_13/item_039', 13, 38, 'غَسَّاقًا', 'غَسَّاقًا'),
  ('takhti_13/item_040-0', 'takhti_13/item_040', 13, 39, 'فَعَّالٌ', 'فَعَّالٌ'),
  ('takhti_13/item_041-0', 'takhti_13/item_041', 13, 40, 'كِذَّابًا', 'كِذَّابًا'),
  ('takhti_13/item_042-0', 'takhti_13/item_042', 13, 41, 'وَهَّاجًا', 'وَهَّاجًا'),
  ('takhti_13/item_043-0', 'takhti_13/item_043', 13, 42, 'مُمَدَّدَةٍ', 'مُمَدَّدَةٍ'),
  ('takhti_13/item_044-0', 'takhti_13/item_044', 13, 43, 'مُكَرَّمَةٍ', 'مُكَرَّمَةٍ'),
  ('takhti_13/item_045-0', 'takhti_13/item_045', 13, 44, 'مُطَهَّرَةٍ', 'مُطَهَّرَةٍ'),
  ('takhti_13/item_046-0', 'takhti_13/item_046', 13, 45, 'وَالسَّمَآءِ', 'وَالسَّمَآءِ'),
  ('takhti_13/item_047-0', 'takhti_13/item_047', 13, 46, 'وَالتَّرَآئِبِ', 'وَالتَّرَآئِبِ'),
  ('takhti_13/item_048-0', 'takhti_13/item_048', 13, 47, 'وَالنّٰشِطٰتِ', 'وَالنّٰشِطٰتِ'),
  ('takhti_13/item_049-0', 'takhti_13/item_049', 13, 48, 'وَالنّٰزِعٰتِ', 'وَالنّٰزِعٰتِ'),
  ('takhti_13/item_050-0', 'takhti_13/item_050', 13, 49, 'وَالسّٰبِحٰتِ', 'وَالسّٰبِحٰتِ'),
  ('takhti_13/item_051-0', 'takhti_13/item_051', 13, 50, 'فَالسَّابِقٰتِ', 'فَالسَّابِقٰتِ'),
  ('takhti_13/item_052-0', 'takhti_13/item_052', 13, 51, 'فَالْمُدَبِّرٰتِ', 'فَالْمُدَبِّرٰتِ'),
  ('takhti_13/item_053-0', 'takhti_13/item_053', 13, 52, 'تُبۡلَى السَّرَآئِرُ', 'تُبۡلَى السَّرَآئِرُ'),
  ('takhti_13/item_054-0', 'takhti_13/item_054', 13, 53, 'فَمَهِّلِ الۡكٰفِرِيۡنَ', 'فَمَهِّلِ الۡكٰفِرِيۡنَ'),
  ('takhti_13/item_055-0', 'takhti_13/item_055', 13, 54, 'بِالۡخُنَّسِ الۡجَوَارِ الۡكُنَّسِ', 'بِالۡخُنَّسِ الۡجَوَارِ الۡكُنَّسِ'),
  ('takhti_13/item_056-0', 'takhti_13/item_056', 13, 55, 'اِهۡدِنَا الصِّرَاطَ الۡمُسۡتَقِيۡمَ', 'اِهۡدِنَا الصِّرَاطَ الۡمُسۡتَقِيۡمَ'),
  ('takhti_14/item_001-0', 'takhti_14/item_001', 14, 0, 'مَرُّوۡا', 'مَرُّوۡا'),
  ('takhti_14/item_002-0', 'takhti_14/item_002', 14, 1, 'رَبِّىۡ', 'رَبِّىۡ'),
  ('takhti_14/item_003-0', 'takhti_14/item_003', 14, 2, 'مُدَّتۡ', 'مُدَّتۡ'),
  ('takhti_14/item_004-0', 'takhti_14/item_004', 14, 3, 'حُقَّتۡ', 'حُقَّتۡ'),
  ('takhti_14/item_005-0', 'takhti_14/item_005', 14, 4, 'خَفَّتۡ', 'خَفَّتۡ'),
  ('takhti_14/item_006-0', 'takhti_14/item_006', 14, 5, 'تَبَّتۡ', 'تَبَّتۡ'),
  ('takhti_14/item_007-0', 'takhti_14/item_007', 14, 6, 'تَخَلَّتۡ', 'تَخَلَّتۡ'),
  ('takhti_14/item_008-0', 'takhti_14/item_008', 14, 7, 'قَدَّمۡتُ', 'قَدَّمۡتُ'),
  ('takhti_14/item_009-0', 'takhti_14/item_009', 14, 8, 'وَالصُّبْحِ', 'وَالصُّبْحِ'),
  ('takhti_14/item_010-0', 'takhti_14/item_010', 14, 9, 'وَالشَّمْسِ', 'وَالشَّمْسِ'),
  ('takhti_14/item_011-0', 'takhti_14/item_011', 14, 10, 'وَالشَّفْعِ', 'وَالشَّفْعِ'),
  ('takhti_14/item_012-0', 'takhti_14/item_012', 14, 11, 'بِالصَّبْرِ', 'بِالصَّبْرِ'),
  ('takhti_14/item_013-0', 'takhti_14/item_013', 14, 12, 'وَالصَّيْفِ', 'وَالصَّيْفِ'),
  ('takhti_14/item_014-0', 'takhti_14/item_014', 14, 13, 'وَالَّيۡلِ', 'وَالَّيۡلِ'),
  ('takhti_14/item_015-0', 'takhti_14/item_015', 14, 14, 'وَالتِّيۡنِ', 'وَالتِّيۡنِ'),
  ('takhti_14/item_016-0', 'takhti_14/item_016', 14, 15, 'وَالزَّيۡتُونِ', 'وَالزَّيۡتُونِ'),
  ('takhti_14/item_017-0', 'takhti_14/item_017', 14, 16, 'سِجِّيۡلٍ', 'سِجِّيۡلٍ'),
  ('takhti_14/item_018-0', 'takhti_14/item_018', 14, 17, 'سِجِّيۡنٌ', 'سِجِّيۡنٌ'),
  ('takhti_14/item_019-0', 'takhti_14/item_019', 14, 18, 'مُنۡفَكِّيۡنَ', 'مُنۡفَكِّيۡنَ'),
  ('takhti_14/item_020-0', 'takhti_14/item_020', 14, 19, 'فَاِنَّ الۡجَنَّةَ', 'فَاِنَّ الۡجَنَّةَ'),
  ('takhti_14/item_021-0', 'takhti_14/item_021', 14, 20, 'لِحُبِّ الۡخَيۡرِ', 'لِحُبِّ الۡخَيۡرِ'),
  ('takhti_14/item_022-0', 'takhti_14/item_022', 14, 21, 'اِذَا السَّمَآءُ انۡشَقَّتۡ', 'اِذَا السَّمَآءُ انۡشَقَّتۡ'),
  ('takhti_14/item_023-0', 'takhti_14/item_023', 14, 22, 'مَا الطَّارِقُ النَّجۡمـُ الثَّاقِبُ', 'مَا الطَّارِقُ النَّجۡمُ الثَّاقِبُ'),
  ('takhti_14/item_024-0', 'takhti_14/item_024', 14, 23, 'مِنۡ شَرِّ الۡوَسۡوَاسِ الۡخَنَّاسِ', 'مِنۡ شَرِّ الۡوَسۡوَاسِ الۡخَنَّاسِ'),
  ('takhti_15/item_001-0', 'takhti_15/item_001', 15, 0, 'يَذَّكّٰى', 'يَذَّكّٰى'),
  ('takhti_15/item_002-0', 'takhti_15/item_002', 15, 1, 'يَذَّكَّرُ', 'يَذَّكَّرُ'),
  ('takhti_15/item_003-0', 'takhti_15/item_003', 15, 2, 'اَلۡمُدَّثِّرُ', 'اَلۡمُدَّثِّرُ'),
  ('takhti_15/item_004-0', 'takhti_15/item_004', 15, 3, 'اَلۡمُزَّمِّلُ', 'اَلۡمُزَّمِّلُ'),
  ('takhti_15/item_005-0', 'takhti_15/item_005', 15, 4, 'عِلِّيِّيۡنَ', 'عِلِّيِّيۡنَ'),
  ('takhti_15/item_006-0', 'takhti_15/item_006', 15, 5, 'عِلِّيُّوۡنَ', 'عِلِّيُّوۡنَ'),
  ('takhti_15/item_007-0', 'takhti_15/item_007', 15, 6, 'اِنَّ الَّذِيۡنَ', 'اِنَّ الَّذِيۡنَ'),
  ('takhti_15/item_008-0', 'takhti_15/item_008', 15, 7, 'اِلَّا الَّذِيۡنَ', 'اِلَّا الَّذِيۡنَ'),
  ('takhti_15/item_009-0', 'takhti_15/item_009', 15, 8, 'مِنۡ شَرِّ النَّفّٰثٰتِ', 'مِنۡ شَرِّ النَّفّٰثٰتِ'),
  ('takhti_15/item_010-0', 'takhti_15/item_010', 15, 9, 'فَعَّالٌ لِّمَا يُرِيۡدُ', 'فَعَّالٌ لِّمَا يُرِيۡدُ'),
  ('takhti_16/item_001-0', 'takhti_16/item_001', 16, 0, 'ضَآلًّا', 'ضَآلًّا'),
  ('takhti_16/item_002-0', 'takhti_16/item_002', 16, 1, 'دَآبَّةٍ', 'دَآبَّةٍ'),
  ('takhti_16/item_003-0', 'takhti_16/item_003', 16, 2, 'حَآجَّكَ', 'حَآجَّكَ'),
  ('takhti_16/item_004-0', 'takhti_16/item_004', 16, 3, 'حَآجُّوۡكَ', 'حَآجُّوۡكَ'),
  ('takhti_16/item_005-0', 'takhti_16/item_005', 16, 4, 'لَضَآلُّوۡنَ', 'لَضَآلُّوۡنَ'),
  ('takhti_16/item_006-0', 'takhti_16/item_006', 16, 5, 'وَلَا الضَّآلِّيۡنَ', 'وَلَا الضَّآلِّيۡنَ'),
  ('takhti_16/item_007-0', 'takhti_16/item_007', 16, 6, 'اَتُحَآجُّوۡٓنِّىۡ', 'اَتُحَآجُّوۡٓنِّىۡ'),
  ('takhti_16/item_008-0', 'takhti_16/item_008', 16, 7, 'وَلَا تَحٰضُّوۡنَ', 'وَلَا تَحٰضُّوۡنَ'),
  ('takhti_16/item_009-0', 'takhti_16/item_009', 16, 8, 'وَالصّٰفّٰتِ', 'وَالصّٰفّٰتِ'),
  ('takhti_16/item_010-0', 'takhti_16/item_010', 16, 9, 'جَآءَتِ الصَّآخَّةُ', 'جَآءَتِ الصَّآخَّةُ'),
  ('takhti_16/item_011-0', 'takhti_16/item_011', 16, 10, 'فَاِذَا جَآءَتِ الطَّآمَّةُ الۡكُبۡرٰى', 'فَاِذَا جَآءَتِ الطَّآمَّةُ الۡكُبۡرٰى');

-- Active learners who already mastered the former final takhti can continue.
update public.children c set current_takhti = 11
where c.current_takhti = 10 and c.is_active and exists (
  select 1 from public.takhti_completions t
  where t.child_id = c.id and t.parent_id = c.parent_id and t.takhti_number = 10
    and t.takhti_completed and t.evidence_source = 'assessment'
);

-- Append to the published snapshot so existing sessions and attempts keep
-- their exact pinned release and target hashes.
do $$
declare
  previous_id uuid;
  next_id uuid;
  next_manifest jsonb;
begin
  select catalog_id into strict previous_id
  from qari_private.published_configuration for update;

  select jsonb_set(r.manifest, '{items}', (select jsonb_agg(
    case when (item->>'takhti_number')::integer in (5, 8, 10)
      and item->>'reference_text' = c.reference_text then item - 'teacher_audio'
      else item end order by ordinality)
    from jsonb_array_elements(r.manifest->'items') with ordinality as entries(item, ordinality)
    join public.qaida_practice_items c on c.id = item->>'id') || (
    select jsonb_agg(to_jsonb(c) order by c.takhti_number, c.item_order)
    from public.qaida_practice_items c where c.takhti_number between 11 and 16
  )) into strict next_manifest from qari_private.catalog_releases r where r.id = previous_id;

  if (select count(*) from jsonb_array_elements(next_manifest->'items')) <>
     (select count(*) from public.qaida_practice_items) then
    raise exception 'Published catalog and practice targets differ.';
  end if;

  update qari_private.catalog_releases set status = 'retired' where id = previous_id;
  insert into qari_private.catalog_releases(title, status, manifest, manifest_sha256, published_at)
  values ('Takhtis 1–16', 'published', next_manifest,
    encode(sha256(convert_to(next_manifest::text, 'UTF8')), 'hex'), now())
  returning id into next_id;
  update qari_private.published_configuration set catalog_id = next_id;
end $$;

-- Drafts and retired releases from before the expansion cannot replace the
-- new catalog unless they include all currently scheduled practice targets.
do $$
declare
  definition text := pg_get_functiondef('qari_private.publish_catalog(uuid,uuid,bigint,text)'::regprocedure);
  marker text := $marker$ if r.service_ack_hash is distinct from r.manifest_sha256 or r.service_revision is null then$marker$;
begin
  if strpos(definition, marker) = 0 then
    raise exception 'Catalog publishing function differs from its migration.';
  end if;
  execute replace(definition, marker, $guard$
 if exists (
   select c.id from public.qaida_practice_items c
   except select item->>'id' from jsonb_array_elements(r.manifest->'items') item
 ) then
   raise exception 'This release is missing current practice targets. Create a draft from the published curriculum.';
 end if;
$guard$ || marker);
end $$;

commit;
