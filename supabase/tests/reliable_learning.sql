begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();
create function pg_temp.model_assessment(p_item text,p_match boolean default true) returns jsonb language sql as $$
 select jsonb_build_object('provider','modal_ensemble','feedback','Model feedback','weak_letters','[]'::jsonb,'raw',
 jsonb_build_object('item_id',p_item,'completion_policy','either-model-match-v1','combined_verdict',case when p_match then 'match' else 'different' end,
 'verdict',case when p_match then 'match' else 'different' end,'expected_phonemes','b','observed_phonemes',case when p_match then 'b' else 't' end,
 'differences',case when p_match then '[]'::jsonb else '[{"expected":"b","observed":"t"}]'::jsonb end))
$$;


insert into auth.users(id,instance_id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at)
values ('11000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000000','authenticated','authenticated','learning-one@aiqari.local','{}','{"full_name":"Parent One","terms_accepted":true}',now(),now()),
('11000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000000','authenticated','authenticated','learning-two@aiqari.local','{}','{"full_name":"Parent Two","terms_accepted":true}',now(),now());
insert into public.children(id,parent_id,display_name) values
('22000000-0000-0000-0000-000000000001','11000000-0000-0000-0000-000000000001','Learner One'),
('22000000-0000-0000-0000-000000000002','11000000-0000-0000-0000-000000000002','Learner Two');
insert into public.child_study_routines(id,child_id,parent_id,study_days) values
('33000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','11000000-0000-0000-0000-000000000001',array[1,2,3,4,5,6,7]);
select set_config('request.jwt.claims','{"sub":"11000000-0000-0000-0000-000000000001","role":"authenticated"}',true);
set local role authenticated;
select lives_ok($$select public.replace_future_study_plan('22000000-0000-0000-0000-000000000001',current_date,'[]')$$,'Generate a server-derived forecast');
select is((select count(*) from public.study_plan_items where child_id='22000000-0000-0000-0000-000000000001' and takhti_number=1),
  ((select count(*) from public.qaida_practice_items where takhti_number=1)+1)/2,'Takhti 1 is repeated for its item count');
select set_config('test.plan',(select id::text from public.study_plan_items order by lesson_date limit 1),true);
select set_config('test.session',(public.start_lesson_session(current_setting('test.plan')::uuid)->>'id'),true);
select is((select cardinality(scheduled_item_ids) from public.lesson_sessions where id=current_setting('test.session')::uuid),2,'Standard session queues two items');
select is((public.start_lesson_session((select id from public.study_plan_items order by lesson_date desc limit 1))->>'id'),current_setting('test.session'),'Opening a future lesson resumes unfinished work');
select throws_ok($$update public.children set current_takhti=5 where id='22000000-0000-0000-0000-000000000001'$$,'P0001','Finish the current Takhti before advancing.','Started learner cannot skip ahead');
select ok(not has_table_privilege('authenticated','public.qaida_item_progress','UPDATE'),'Direct progress updates are blocked');
select ok(not has_table_privilege('authenticated','public.lesson_sessions','INSERT'),'Queues are server authored');
select ok(not has_function_privilege('authenticated','public.record_lesson_item_result(uuid,text,numeric,boolean,integer,integer,numeric,text[])','EXECUTE'),'Legacy client score RPC cannot be called');
select ok(not has_function_privilege('authenticated','public.finalize_recitation(uuid,uuid,jsonb,jsonb)','EXECUTE'),'Client cannot author assessments');
select set_config('test.item',(select current_item_id from public.lesson_sessions where id=current_setting('test.session')::uuid),true);
select set_config('test.attempt',gen_random_uuid()::text,true);
select lives_ok($$select public.prepare_recitation(current_setting('test.attempt')::uuid,current_setting('test.plan')::uuid,current_setting('test.item'))$$,'Prepare an immutable attempt');
select lives_ok($$select public.prepare_recitation(current_setting('test.attempt')::uuid,current_setting('test.plan')::uuid,current_setting('test.item'))$$,'Same recording ID is reusable');
select is((select count(*) from public.recitation_attempts),1::bigint,'Retry does not duplicate the attempt');
select is((select expected_text from public.recitation_attempts where id=current_setting('test.attempt')::uuid),
  (select reference_text from public.qaida_practice_items where id=current_setting('test.item')),'Reference text is canonical');

reset role;
insert into storage.objects(bucket_id,name) select 'recitation-recordings',storage_path from public.recitation_attempts where id=current_setting('test.attempt')::uuid;
set local role authenticated;
select lives_ok($$select public.mark_recitation_uploaded(current_setting('test.attempt')::uuid)$$,'Uploaded file can be recovered after a lost response');
reset role;
select set_config('test.token',gen_random_uuid()::text,true);
set local role service_role;
select ok(public.claim_recitation(current_setting('test.attempt')::uuid,'11000000-0000-0000-0000-000000000001',current_setting('test.token')::uuid)?'attempt','Worker acquires lease');
select ok((public.claim_recitation(current_setting('test.attempt')::uuid,'11000000-0000-0000-0000-000000000001',gen_random_uuid())->>'in_progress')::boolean,'Concurrent worker does not assess twice');
select throws_ok($$select public.finalize_recitation(current_setting('test.attempt')::uuid,gen_random_uuid(), '{}','[]')$$,'P0001','Assessment processing lease no longer belongs to this request.','Wrong lease cannot finalize');
select throws_ok($$select public.finalize_recitation(current_setting('test.attempt')::uuid,current_setting('test.token')::uuid,
 '{"provider":"unsupported","raw":{}}','[]')$$,
 '42501','Unsupported or mismatched model assessment.','Unsupported provider cannot finalize');
select is((select count(*) from public.pronunciation_results where attempt_id=current_setting('test.attempt')::uuid),0::bigint,'No partial result survives');
select set_config('test.result',(public.finalize_recitation(current_setting('test.attempt')::uuid,current_setting('test.token')::uuid,
 pg_temp.model_assessment(current_setting('test.item'),false), '[]')->>'id'),true);
select ok(not (select passed from public.pronunciation_results where id=current_setting('test.result')::uuid),'Different sounds do not pass');
select is((public.claim_recitation(current_setting('test.attempt')::uuid,'11000000-0000-0000-0000-000000000001',gen_random_uuid())->'result'->>'id'),current_setting('test.result'),'Lost final response returns the saved result');
reset role;
set local role authenticated;
select throws_ok($$select public.complete_lesson_item(current_setting('test.session')::uuid,current_setting('test.item'),current_setting('test.result')::uuid)$$,
 '42501','A real passing assessment is required.','Non-match cannot advance lessons');
select is((public.learner_progress_summary('22000000-0000-0000-0000-000000000001')->>'assessed_attempts')::integer,1,'Model non-match is included in assessed totals');
select lives_ok($$select public.replace_future_study_plan('22000000-0000-0000-0000-000000000001',current_date,'[]')$$,'Regeneration preserves active sessions');
select is((select count(*) from public.recitation_attempts where id=current_setting('test.attempt')::uuid),1::bigint,'Regeneration retains recording history');
select is((select id::text from public.lesson_sessions where id=current_setting('test.session')::uuid),current_setting('test.session'),'Started session ID is preserved');
select set_config('test.rescheduled',(select id::text from public.study_plan_items where id<>current_setting('test.plan')::uuid order by lesson_date limit 1),true);
update public.study_plan_items set status='rescheduled' where id=current_setting('test.rescheduled')::uuid;
select public.replace_future_study_plan('22000000-0000-0000-0000-000000000001',current_date,'[]');
select is((select status from public.study_plan_items where id=current_setting('test.rescheduled')::uuid),'rescheduled','Explicit reschedule survives regeneration');
select is((select count(*) from public.study_plan_items where (lesson_date,session_time)=(select lesson_date,session_time from public.study_plan_items where id=current_setting('test.rescheduled')::uuid)),1::bigint,'No duplicate is inserted in preserved slots');

reset role;
create function pg_temp.pass_current(p_session uuid) returns uuid language plpgsql as $$
declare s public.lesson_sessions%rowtype; a jsonb; token uuid:=gen_random_uuid(); r jsonb;
begin
  select * into s from public.lesson_sessions where id=p_session;
  a:=public.prepare_recitation(gen_random_uuid(),s.study_plan_item_id,s.current_item_id);
  insert into storage.objects(bucket_id,name) values('recitation-recordings',a->>'storage_path');
  perform public.mark_recitation_uploaded((a->>'id')::uuid);
  perform public.claim_recitation((a->>'id')::uuid,s.parent_id,token);
  r:=public.finalize_recitation((a->>'id')::uuid,token,
    pg_temp.model_assessment(s.current_item_id), '[]');
  perform public.complete_lesson_item(s.id,s.current_item_id,(r->>'id')::uuid);
  return (r->>'id')::uuid;
end $$;
select set_config('test.real_result',pg_temp.pass_current(current_setting('test.session')::uuid)::text,true);
set local role authenticated;
select lives_ok($$select public.complete_lesson_item(current_setting('test.session')::uuid,current_setting('test.item'),current_setting('test.real_result')::uuid)$$,'Repeating completion after a lost response is harmless');
select is((select count(*) from public.qaida_item_progress where result_id=current_setting('test.real_result')::uuid),1::bigint,'Completion evidence is recorded once');
select throws_ok($$select public.complete_lesson_item(current_setting('test.session')::uuid,'wrong-item',current_setting('test.real_result')::uuid)$$,'42501','Assessment does not match this session item.','Mismatched item is rejected');
reset role;
select pg_temp.pass_current(current_setting('test.session')::uuid);
select is((select status from public.lesson_sessions where id=current_setting('test.session')::uuid),'completed','Daily queue completion closes session');
select is((select current_takhti from public.children where id='22000000-0000-0000-0000-000000000001'),1,'Daily completion does not advance the whole Takhti');
select ok((select completed_at is not null and started_at is not null from public.lesson_sessions where id=current_setting('test.session')::uuid),'New session timing is explicit');
do $$
declare p uuid; s jsonb;
begin
  loop
    exit when (select current_takhti from public.children where id='22000000-0000-0000-0000-000000000001')>1;
    select id into p from public.study_plan_items where child_id='22000000-0000-0000-0000-000000000001' and status in ('scheduled','rescheduled') order by lesson_date limit 1;
    s:=public.start_lesson_session(p);
    while (select current_item_id from public.lesson_sessions where id=(s->>'id')::uuid) is not null loop
      perform pg_temp.pass_current((s->>'id')::uuid);
    end loop;
  end loop;
end $$;
select is((select current_takhti from public.children where id='22000000-0000-0000-0000-000000000001'),2,'All canonical items advance exactly one Takhti');
select is((select count(*) from public.takhti_completions where evidence_source='assessment' and child_id='22000000-0000-0000-0000-000000000001'),1::bigint,'One evidenced mastery record');
select is((public.learner_progress_summary('22000000-0000-0000-0000-000000000001')->>'assessed_attempts')::bigint,
  (select count(*) from public.qaida_practice_items where takhti_number=1),'Score totals count real attempts only');

set local role authenticated;
select set_config('request.jwt.claims','{"sub":"11000000-0000-0000-0000-000000000002","role":"authenticated"}',true);
select is((select count(*) from public.learner_attempt_history),0::bigint,'Attempt history is isolated by parent');
select is((select count(*) from public.learner_session_history),0::bigint,'Session history is isolated by parent');
select is((public.learner_progress_summary('22000000-0000-0000-0000-000000000001')->>'assessed_attempts')::integer,0,'Summary cannot leak another family');
select throws_ok($$select public.start_lesson_session(current_setting('test.plan')::uuid)$$,'42501','Lesson does not belong to this parent.','Foreign session access rejected');
select throws_ok($$select public.complete_lesson_item(current_setting('test.session')::uuid,current_setting('test.item'),current_setting('test.real_result')::uuid)$$,'42501','Session unavailable.','Foreign completion rejected');
reset role;
select set_config('request.jwt.claims','{"sub":"11000000-0000-0000-0000-000000000001","role":"authenticated"}',true);
insert into public.children(id,parent_id,display_name,current_takhti) values
('22000000-0000-0000-0000-000000000003','11000000-0000-0000-0000-000000000001','Final Learner',12);
select lives_ok($$select public.save_study_routine('22000000-0000-0000-0000-000000000003',array[1,2,3,4,5,6,7],'17:00',30,60,current_date)$$,'Routine and forecast are saved atomically');
select is((select count(*) from public.study_plan_items where child_id='22000000-0000-0000-0000-000000000003'),
 ((select count(*) from public.qaida_practice_items where takhti_number=12)+1)/2,'Final Takhti gets all required sessions');
do $$ declare p uuid; s jsonb; begin
  loop
    exit when exists(select 1 from public.takhti_completions where child_id='22000000-0000-0000-0000-000000000003' and evidence_source='assessment');
    select id into p from public.study_plan_items where child_id='22000000-0000-0000-0000-000000000003' and status in ('scheduled','rescheduled') order by lesson_date limit 1;
    if p is null then raise exception 'Forecast stranded the learner'; end if;
    s:=public.start_lesson_session(p);
    while (select current_item_id from public.lesson_sessions where id=(s->>'id')::uuid) is not null loop
      perform pg_temp.pass_current((s->>'id')::uuid);
    end loop;
  end loop;
end $$;
select is((select current_takhti from public.children where id='22000000-0000-0000-0000-000000000003'),12,'Completing final Takhti never advances to 13');
select is((select count(*) from public.study_plan_items where child_id='22000000-0000-0000-0000-000000000003' and status='scheduled'),0::bigint,'No redundant lessons after curriculum completion');
select is((select count(*) from public.qaida_practice_items where takhti_number=8),
 (select count(distinct id) from public.qaida_practice_items where takhti_number=8),'Takhti 8 catalog IDs are distinct');
select is(qari_private.queue_size('relaxed',30),1,'Relaxed queue policy');
select is(qari_private.queue_size('accelerated',45),4,'Long accelerated queue policy');

insert into public.takhti_completions(parent_id,child_id,study_plan_item_id,takhti_number,completed_items,total_items,evidence_source)
values('11000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001',current_setting('test.rescheduled')::uuid,7,1,1,'legacy');
select is((public.learner_progress_summary('22000000-0000-0000-0000-000000000001')->>'legacy_completions')::integer,1,'Legacy completion is reported separately');
select is((public.learner_progress_summary('22000000-0000-0000-0000-000000000001')->>'mastered_takhtis')::integer,1,'Legacy completion cannot inflate mastery totals');
select is((public.learner_progress_summary('22000000-0000-0000-0000-000000000001',now()+interval '1 day')->>'assessed_attempts')::integer,0,'Date filters leave periods without results empty');

select set_config('test.next_plan',(select id::text from public.study_plan_items where child_id='22000000-0000-0000-0000-000000000001' and status='scheduled' order by lesson_date limit 1),true);
select set_config('test.next_session',public.start_lesson_session(current_setting('test.next_plan')::uuid)->>'id',true);
select set_config('test.next_attempt',public.prepare_recitation(gen_random_uuid(),current_setting('test.next_plan')::uuid,
 (select current_item_id from public.lesson_sessions where id=current_setting('test.next_session')::uuid))->>'id',true);
insert into storage.objects(bucket_id,name) select 'recitation-recordings',storage_path from public.recitation_attempts where id=current_setting('test.next_attempt')::uuid;
select public.mark_recitation_uploaded(current_setting('test.next_attempt')::uuid);
do $$ begin perform public.claim_recitation(current_setting('test.next_attempt')::uuid,'11000000-0000-0000-0000-000000000001',current_setting('test.token')::uuid); end $$;
update public.recitation_attempts set processing_until=now()-interval '1 minute' where id=current_setting('test.next_attempt')::uuid;
select ok(public.claim_recitation(current_setting('test.next_attempt')::uuid,'11000000-0000-0000-0000-000000000001',gen_random_uuid())?'attempt','Expired processing can be retried');
select throws_ok($$select public.finalize_recitation(current_setting('test.next_attempt')::uuid,current_setting('test.token')::uuid,'{}','[]')$$,
 'P0001','Assessment processing lease no longer belongs to this request.','Expired worker cannot overwrite replacement processing');
select * from finish();
rollback;
