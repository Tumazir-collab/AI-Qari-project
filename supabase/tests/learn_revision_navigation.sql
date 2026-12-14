begin;
create extension if not exists pgtap with schema extensions;
set local search_path=public,extensions;
select no_plan();
create function pg_temp.model_assessment(p_item text,p_match boolean default true) returns jsonb language sql as $$
 select jsonb_build_object('provider','modal_ensemble','feedback','Model feedback','weak_letters','[]'::jsonb,'raw',
 jsonb_build_object('item_id',p_item,'completion_policy','either-model-match-v1','combined_verdict',case when p_match then 'match' else 'different' end,
 'verdict',case when p_match then 'match' else 'different' end,'expected_phonemes','b','observed_phonemes',case when p_match then 'b' else 't' end,
 'differences',case when p_match then '[]'::jsonb else '[{"expected":"b","observed":"t"}]'::jsonb end))
$$;

insert into auth.users(id,instance_id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at) values
('91000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000000','authenticated','authenticated','nav-test@aiqari.local','{}','{"full_name":"Navigation Parent","terms_accepted":true}',now(),now()),
('91000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000000','authenticated','authenticated','nav-other@aiqari.local','{}','{"full_name":"Other Parent","terms_accepted":true}',now(),now());
insert into public.children(id,parent_id,display_name,current_takhti) values
('92000000-0000-0000-0000-000000000001','91000000-0000-0000-0000-000000000001','Navigation Learner',3);
select set_config('request.jwt.claims','{"sub":"91000000-0000-0000-0000-000000000001","role":"authenticated"}',true);
select public.save_study_routine('92000000-0000-0000-0000-000000000001',array[1,2,3,4,5,6,7],'17:00',30,60,current_date);
select set_config('nav.plan',(select id::text from public.study_plan_items where child_id='92000000-0000-0000-0000-000000000001' order by lesson_date limit 1),true);
select set_config('nav.session',public.start_lesson_session(current_setting('nav.plan')::uuid)::text,true);
select set_config('nav.item',current_setting('nav.session')::jsonb->>'current_item_id',true);
set local role authenticated;
select is(jsonb_array_length(public.learner_curriculum_summary('92000000-0000-0000-0000-000000000001')->'takhtis'),12,'Learn includes all twelve Takhtis');
select ok(not(select (t->>'mastered')::boolean from jsonb_array_elements(public.learner_curriculum_summary('92000000-0000-0000-0000-000000000001')->'takhtis') t where t->>'takhti_number'='1'),'Earlier placement is not invented mastery');
select is((select count(*) from public.learner_revision_items),0::bigint,'No revision before evidence exists');
select set_config('nav.before',jsonb_build_array((select count(*) from public.lesson_sessions),(select count(*) from public.study_session_checklists),(select count(*) from public.recitation_attempts),(select count(*) from public.qaida_item_progress),(select count(*) from public.learner_reward_events))::text,true);
select public.learner_curriculum_summary('92000000-0000-0000-0000-000000000001') is not null;
select count(*) from public.qaida_practice_items where takhti_number=12;
select count(*) from public.learner_revision_items;
select is(jsonb_build_array((select count(*) from public.lesson_sessions),(select count(*) from public.study_session_checklists),(select count(*) from public.recitation_attempts),(select count(*) from public.qaida_item_progress),(select count(*) from public.learner_reward_events)),current_setting('nav.before')::jsonb,'Browse/preview read interfaces do not create learning records');
select throws_ok($$select public.prepare_recitation(gen_random_uuid(),current_setting('nav.plan')::uuid,current_setting('nav.item'),'revision')$$,'42501','This revision item is no longer available.','Unmastered revision targets are rejected');

reset role;
create function pg_temp.nav_assess(p_purpose text,p_attempt uuid default gen_random_uuid()) returns jsonb language plpgsql as $$
declare a jsonb; token uuid:=gen_random_uuid(); begin
  a:=public.prepare_recitation(p_attempt,current_setting('nav.plan')::uuid,current_setting('nav.item'),p_purpose);
  insert into storage.objects(bucket_id,name) values('recitation-recordings',a->>'storage_path');
  perform public.mark_recitation_uploaded(p_attempt);
  perform public.claim_recitation(p_attempt,'91000000-0000-0000-0000-000000000001',token);
  return public.finalize_recitation(p_attempt,token,pg_temp.model_assessment(current_setting('nav.item')),'[]');
end $$;
select set_config('nav.lesson_result',pg_temp.nav_assess('lesson')::text,true);
select public.complete_lesson_item((current_setting('nav.session')::jsonb->>'id')::uuid,current_setting('nav.item'),(current_setting('nav.lesson_result')::jsonb->>'id')::uuid) is not null;
select is((select count(*) from public.learner_revision_items),1::bigint,'A verified completed item is available for revision');
select is((select study_plan_item_id::text from public.learner_revision_items),current_setting('nav.plan'),'Revision retains original plan context');
select is((public.prepare_recitation((current_setting('nav.lesson_result')::jsonb->>'attempt_id')::uuid,current_setting('nav.plan')::uuid,current_setting('nav.item'))->>'practice_purpose'),'lesson','Original recording retry preserves purpose after progress moves');
select set_config('nav.progress_before',jsonb_build_object('session',(select to_jsonb(s) from public.lesson_sessions s where id=(current_setting('nav.session')::jsonb->>'id')::uuid),'plan',(select status from public.study_plan_items where id=current_setting('nav.plan')::uuid),'takhti',(select current_takhti from public.children where id='92000000-0000-0000-0000-000000000001'),'masteries',(select count(*) from public.takhti_completions),'stars',(select sum(stars) from public.learner_reward_events))::text,true);
select set_config('nav.revision_result',pg_temp.nav_assess('revision')::text,true);
select is((select practice_purpose from public.recitation_attempts where id=(current_setting('nav.revision_result')::jsonb->>'attempt_id')::uuid),'revision','Revision purpose is persisted');
select is((select practice_purpose from public.learner_attempt_history where id=(current_setting('nav.revision_result')::jsonb->>'attempt_id')::uuid),'revision','History identifies revision attempts');
select is(jsonb_build_object('session',(select to_jsonb(s) from public.lesson_sessions s where id=(current_setting('nav.session')::jsonb->>'id')::uuid),'plan',(select status from public.study_plan_items where id=current_setting('nav.plan')::uuid),'takhti',(select current_takhti from public.children where id='92000000-0000-0000-0000-000000000001'),'masteries',(select count(*) from public.takhti_completions),'stars',(select sum(stars) from public.learner_reward_events)),current_setting('nav.progress_before')::jsonb,'Revision does not alter queue, attendance, Takhti mastery, or duplicate daily rewards');
set local role authenticated;
select throws_ok($$select public.complete_lesson_item((current_setting('nav.session')::jsonb->>'id')::uuid,current_setting('nav.item'),(current_setting('nav.revision_result')::jsonb->>'id')::uuid)$$,'42501','Assessment does not match this session item.','A passing revision assessment cannot advance lessons');
select is((public.prepare_recitation((current_setting('nav.revision_result')::jsonb->>'attempt_id')::uuid,current_setting('nav.plan')::uuid,current_setting('nav.item'),'lesson')->>'practice_purpose'),'revision','A retry cannot relabel revision as lesson evidence');
select is((public.prepare_recitation(gen_random_uuid(),current_setting('nav.plan')::uuid,current_setting('nav.item'))->>'practice_purpose'),'revision','Older clients revisiting mastered items are classified safely');
select set_config('request.jwt.claims','{"sub":"91000000-0000-0000-0000-000000000002","role":"authenticated"}',true);
select ok(public.learner_curriculum_summary('92000000-0000-0000-0000-000000000001') is null,'Other parent cannot read learner curriculum');
select is((select count(*) from public.learner_revision_items),0::bigint,'Other parent cannot read revision items');
select throws_ok($$select public.prepare_recitation(gen_random_uuid(),current_setting('nav.plan')::uuid,current_setting('nav.item'),'revision')$$,'42501','Start the lesson before recording.','Other parent cannot start revision');
reset role;
select set_config('request.jwt.claims','{"sub":"91000000-0000-0000-0000-000000000001","role":"authenticated"}',true);
update public.children set is_active=false where id='92000000-0000-0000-0000-000000000001';
select is((select count(*) from public.learner_revision_items),0::bigint,'Deactivated learner revision links become unavailable');
select throws_ok($$select public.prepare_recitation(gen_random_uuid(),current_setting('nav.plan')::uuid,current_setting('nav.item'),'revision')$$,'42501','Learner is unavailable.','Stale revision cannot start a recording attempt');
select * from finish();
rollback;
