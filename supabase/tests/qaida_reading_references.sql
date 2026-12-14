begin;
create extension if not exists pgtap with schema extensions;
set local search_path=public,extensions;
select no_plan();
select is((select count(*) from public.qaida_practice_items),922::bigint,'Catalog retains all 922 items');
select is((select reference_text from public.qaida_practice_items where id='takhti_3/takhti3_page_1/r01_c01-0'),'أَلِف لَام مِيم','Muqattaat uses separate letter names');
select is((select display_text from public.qaida_practice_items where id='takhti_3/takhti3_page_1/r01_c01-0'),'الٓمّٰ','Printed Muqattaat and marks are preserved');
select is((select reference_text from public.qaida_practice_items where id='takhti_3/takhti3_page_1/r02_c01-0'),'كَاف هَا يَا عَيْن صَاد','Five-letter group includes every name');
select is((select reference_text from public.qaida_practice_items where id='takhti_2/takhti2_page_3/r09_c01-0'),'تَاء مِيم وَاو','Joined letters use names instead of a connected word');
insert into auth.users(id,instance_id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at) values
('a1000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000000','authenticated','authenticated','reference-test@aiqari.local','{}','{"full_name":"Reference Test","terms_accepted":true}',now(),now());
insert into public.children(id,parent_id,display_name,current_takhti) values
('a2000000-0000-0000-0000-000000000001','a1000000-0000-0000-0000-000000000001','Reference Learner',3);
select set_config('request.jwt.claims','{"sub":"a1000000-0000-0000-0000-000000000001","role":"authenticated"}',true);
select public.save_study_routine('a2000000-0000-0000-0000-000000000001',array[1,2,3,4,5,6,7],'17:00',30,60,current_date);
select set_config('ref.plan',(select id::text from public.study_plan_items where child_id='a2000000-0000-0000-0000-000000000001' order by lesson_date limit 1),true);
select public.start_lesson_session(current_setting('ref.plan')::uuid) is not null;
select set_config('ref.attempt',gen_random_uuid()::text,true);
set local role authenticated;
with changed as (update public.qaida_practice_items set reference_text='unauthorized' where id='takhti_3/takhti3_page_1/r01_c01-0' returning id)
select is((select count(*) from changed),0::bigint,'RLS prevents parents changing assessment references');
select is(public.prepare_recitation(current_setting('ref.attempt')::uuid,current_setting('ref.plan')::uuid,'takhti_3/takhti3_page_1/r01_c01-0')->>'expected_text','أَلِف لَام مِيم','New recordings are graded against the corrected server reference');
reset role;
update public.qaida_practice_items set reference_text='test later reference' where id='takhti_3/takhti3_page_1/r01_c01-0';
set local role authenticated;
select is(public.prepare_recitation(current_setting('ref.attempt')::uuid,current_setting('ref.plan')::uuid,'takhti_3/takhti3_page_1/r01_c01-0')->>'expected_text','أَلِف لَام مِيم','Retry retains the original recording reference snapshot');
select is((select count(*) from public.recitation_attempts where child_id='a2000000-0000-0000-0000-000000000001'),1::bigint,'Reference recovery does not duplicate attempts');
reset role;
select * from finish();
rollback;
