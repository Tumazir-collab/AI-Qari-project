create extension if not exists pgtap with schema extensions;
set local search_path=public,extensions;
select no_plan();

insert into auth.users(id,email,raw_app_meta_data,raw_user_meta_data)
select ('10000000-0000-0000-0000-'||lpad(n::text,12,'0'))::uuid,
 'console-'||n||'@example.test','{}','{"full_name":"Console fixture","terms_accepted":true}'
from generate_series(1,6) n;
insert into auth.sessions(id,user_id)
select ('20000000-0000-0000-0000-'||lpad(n::text,12,'0'))::uuid,
 ('10000000-0000-0000-0000-'||lpad(n::text,12,'0'))::uuid from generate_series(1,6) n;
insert into public.admin_users(user_id,display_name,role)
select ('10000000-0000-0000-0000-'||lpad(n::text,12,'0'))::uuid,'Console fixture',
 (array['owner','manager','reviewer','viewer'])[n] from generate_series(1,4) n;
update qari_private.console_release set writes_enabled=true;
insert into public.children(id,parent_id,display_name) values
 ('30000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000005','Review learner');
insert into public.child_study_routines(id,parent_id,child_id) values
 ('40000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000005','30000000-0000-0000-0000-000000000001');
insert into public.study_plan_items(id,routine_id,parent_id,child_id,takhti_number,lesson_date,session_time,session_minutes)
values('50000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001',
 '10000000-0000-0000-0000-000000000005','30000000-0000-0000-0000-000000000001',1,current_date,'17:00',30);
insert into public.lesson_sessions(id,parent_id,child_id,study_plan_item_id,takhti_number,scheduled_date,
 scheduled_item_ids,completed_item_ids,current_item_id,status,started_at)
values('60000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000005',
 '30000000-0000-0000-0000-000000000001','50000000-0000-0000-0000-000000000001',1,current_date,
 array['takhti-1-alif-0','takhti-1-baa-0'],'{}','takhti-1-alif-0','in_progress',now());
insert into public.recitation_attempts(id,parent_id,child_id,study_plan_item_id,lesson_item_id,practice_item_id,
 expected_text,storage_path,status,audio_sha256)
select '70000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000005',
 '30000000-0000-0000-0000-000000000001','50000000-0000-0000-0000-000000000001',lesson_item_id,id,
 reference_text,'console-fixture/attempt.wav','assessed',repeat('a',64) from public.qaida_practice_items where id='takhti-1-alif-0';
insert into storage.objects(bucket_id,name,metadata) values('recitation-recordings','console-fixture/attempt.wav','{"size":64044}');
insert into public.pronunciation_results(id,attempt_id,parent_id,child_id,accuracy_score,fluency_score,completeness_score,
 pronunciation_score,passed,provider,provider_payload)
values('80000000-0000-0000-0000-000000000001','70000000-0000-0000-0000-000000000001',
 '10000000-0000-0000-0000-000000000005','30000000-0000-0000-0000-000000000001',null,null,null,null,false,
 'modal_ensemble','{"completion_policy":"either-model-match-v1","combined_verdict":"uncertain","item_id":"takhti-1-alif-0"}'::jsonb||jsonb_build_object('audio_sha256',repeat('a',64)));

set local role service_role;
select lives_ok($$select public.claim_recitation('70000000-0000-0000-0000-000000000001',
 '10000000-0000-0000-0000-000000000005',gen_random_uuid())$$,
 'Service claim can check account state and existing reviews');
select throws_ok($$select reason from qari_private.assessment_reviews$$,'42501',null,
 'Service claim permission does not expose private review notes');
reset role;

create function pg_temp.sign_in(n integer) returns text language sql as $$
 select set_config('request.jwt.claims',jsonb_build_object('sub','10000000-0000-0000-0000-'||lpad(n::text,12,'0'),
 'session_id','20000000-0000-0000-0000-'||lpad(n::text,12,'0'),'role','authenticated')::text,true)
$$;
set local role authenticated;
select pg_temp.sign_in(4);
select is(qari_private.console_role(),'viewer','Viewer role comes from database');
select throws_ok($$select public.admin_assessment_detail('70000000-0000-0000-0000-000000000001')$$,
 '42501',null,'Viewer cannot read private review evidence');
select throws_ok($$select * from qari_private.assessment_reviews$$,'42501',null,'No direct review-table access');
select throws_ok($$select public.admin_review_assessment('90000000-0000-0000-0000-000000000001',
 '70000000-0000-0000-0000-000000000001',0,'correct','usable','Listened carefully')$$,'42501',null,'Viewer cannot review');

select pg_temp.sign_in(3);
select is(public.admin_assessment_detail('70000000-0000-0000-0000-000000000001')->'attempt'->>'storage_path',null,'Review response excludes storage path');
select lives_ok($$select public.admin_review_assessment('90000000-0000-0000-0000-000000000001',
 '70000000-0000-0000-0000-000000000001',0,'correct','usable','Listened carefully')$$,'Reviewer can accept an uncertain attempt');
select lives_ok($$select public.admin_review_assessment('90000000-0000-0000-0000-000000000001',
 '70000000-0000-0000-0000-000000000001',0,'correct','usable','Listened carefully')$$,'Duplicate request returns the same result');
select throws_ok($$select public.admin_review_assessment('90000000-0000-0000-0000-000000000002',
 '70000000-0000-0000-0000-000000000001',0,'incorrect','usable','Different sounds')$$,'40001',null,'Stale review conflicts');
select throws_ok($$select public.admin_review_assessment('90000000-0000-0000-0000-000000000001',
 '70000000-0000-0000-0000-000000000001',1,'incorrect','usable','Different sounds')$$,'22023',null,'Request ID cannot be reused for different values');

reset role;
set local role service_role;
select throws_ok($$select public.claim_recitation('70000000-0000-0000-0000-000000000001',
 '10000000-0000-0000-0000-000000000005',gen_random_uuid())$$,'42501',
 'Recording cannot be retried.','Service cannot re-assess a reviewed recording');
reset role;
set local role authenticated;

select pg_temp.sign_in(5);
select is(public.lesson_launch_context('30000000-0000-0000-0000-000000000001',current_date),
 jsonb_build_object('active',true,'routine',true,'next_plan_item',
 public.learner_dashboard_summary('30000000-0000-0000-0000-000000000001',current_date)->'next_plan_item'),
 'Launch resumes the same plan as the dashboard');
select is(public.start_lesson_session('50000000-0000-0000-0000-000000000001')#>>'{preparation,plan,id}',
 '50000000-0000-0000-0000-000000000001','Preparation uses the authoritative session plan');
select is(public.start_lesson_session('50000000-0000-0000-0000-000000000001')#>'{preparation,checklist_items}',
 'null'::jsonb,'An uninitialized checklist is left for the existing atomic seed operation');
select pg_temp.sign_in(6);
select is(public.lesson_launch_context('30000000-0000-0000-0000-000000000001',current_date),null::jsonb,
 'Another active parent cannot look up a lesson');
select throws_ok($$select public.start_lesson_session('50000000-0000-0000-0000-000000000001')$$,
 '42501',null,'Preparation cannot expose another parent''s session data');
select pg_temp.sign_in(5);
select is(public.assessment_effective_result('70000000-0000-0000-0000-000000000001')->>'effective_verdict','correct','App sees reviewed result');
select is(public.assessment_effective_result('70000000-0000-0000-0000-000000000001')->>'learner_feedback','Reviewed and accepted.','App receives safe feedback');
select is(public.assessment_effective_result('70000000-0000-0000-0000-000000000001')->>'reason',null,'Internal notes are private');
select is((select count(*) from public.learner_revision_items),1::bigint,'Reviewed pass appears in revision');
select is((select count(*) from public.learner_reward_events),0::bigint,'Review creates no daily effort reward');
select is((select passed from public.pronunciation_results where id='80000000-0000-0000-0000-000000000001'),false,'Original model outcome is preserved');
select is(public.assessment_judged_attempt_count('70000000-0000-0000-0000-000000000001'),1,'One judged recording, not two review clicks');
select is(public.learner_audio_consent('30000000-0000-0000-0000-000000000001')->>'reference_matching','false','Audio reuse defaults off');
select lives_ok($$select public.save_learner_audio_consent('30000000-0000-0000-0000-000000000001',0,true,false)$$,'Parent can opt into matching only');
select throws_ok($$select public.save_learner_audio_consent('30000000-0000-0000-0000-000000000001',0,true,true)$$,'40001',null,'Stale consent edit conflicts');
select lives_ok($$select public.complete_lesson_item('60000000-0000-0000-0000-000000000001','takhti-1-alif-0','80000000-0000-0000-0000-000000000001')$$,
 'Continuing after reviewed credit is idempotent');

select pg_temp.sign_in(6);
select throws_ok($$select public.assessment_effective_result('70000000-0000-0000-0000-000000000001')$$,'42501',null,'Another family cannot read the result');
select throws_ok($$select public.learner_audio_consent('30000000-0000-0000-0000-000000000001')$$,'42501',null,'Another family cannot read consent');
select pg_temp.sign_in(3);
select lives_ok($$select public.admin_review_assessment('90000000-0000-0000-0000-000000000003',
 '70000000-0000-0000-0000-000000000001',1,'incorrect','usable','Correction after replay')$$,'Reviewer can supersede a review');
select pg_temp.sign_in(5);
select is(public.assessment_effective_result('70000000-0000-0000-0000-000000000001')->>'effective_verdict','incorrect','Latest review is authoritative');
select is((select count(*) from public.learner_revision_items),1::bigint,'Earned progress survives an ordinary review reversal');

select pg_temp.sign_in(1);
select throws_ok($$select public.admin_update_access('90000000-0000-0000-0000-000000000004',
 '10000000-0000-0000-0000-000000000001',0,'viewer',true,'Change owner role')$$,
 'P0001','The last active owner cannot be removed.','Last owner is protected');
reset role;
select is((select count(*) from qari_private.learning_credits),1::bigint,'Only one item credit exists');
select is((select count(*) from qari_private.assessment_reviews),2::bigint,'Review history is append only');

select ok(public.learner_progress_summary('30000000-0000-0000-0000-000000000001') ?& array['daily','suggested_letters','completed_sessions'], 'Progress summary retains all app fields');
select ok(strpos(pg_get_functiondef('public.finalize_recitation(uuid,uuid,jsonb,jsonb)'::regprocedure),'Model target version mismatch')>0,'Finalizer checks pinned target and policy versions');
select ok(strpos(pg_get_functiondef('public.finalize_recitation(uuid,uuid,jsonb,jsonb)'::regprocedure),'perform qari_private.apply_reference_match')>0,'Reference evaluation runs inside finalization');
select is((select public.learner_rewards_summary('30000000-0000-0000-0000-000000000001')->>'total_stars'),'0','Review has not changed star balance');
create temporary table console_values(key text primary key,value jsonb);
grant all on console_values to authenticated;
insert into console_values values('credit',(select jsonb_build_object('id',id) from qari_private.learning_credits limit 1));
set local role authenticated;
select pg_temp.sign_in(4);
select lives_ok($$select public.admin_console_list('reports')$$,'Viewer can read sanitized reports');
select is(jsonb_array_length(public.admin_console_list('curriculum', p_page_size => 5)->'rows'),5,'Client-selected page size is applied in SQL');
select is(public.admin_console_list('curriculum', p_page => 9999, p_page_size => 5)->>'total',
  public.admin_console_list('curriculum', p_page_size => 5)->>'total','Empty pages keep the filtered total');
select throws_ok($$select public.admin_console_list('curriculum', p_page_size => 51)$$,
  '22023','Invalid page or search.','SQL enforces the page-size bound');
select throws_ok($$select public.admin_console_entity('learner','30000000-0000-0000-0000-000000000001')$$,'42501',null,'Viewer cannot edit family information');
select pg_temp.sign_in(2);
select throws_ok($$select public.admin_review_assessment(gen_random_uuid(),'70000000-0000-0000-0000-000000000001',2,'correct','usable','Manager cannot judge')$$,'42501',null,'Manager cannot finalize pronunciation reviews');
select lives_ok($$select public.admin_preview_routine('30000000-0000-0000-0000-000000000001',
 '{"study_days":[1,3,5],"session_time":"18:00","session_minutes":30,"reminder_minutes_before":10,"is_active":true}',current_date)$$,'Manager can preview a routine');
select throws_ok($$select public.admin_commit_routine(gen_random_uuid(),'30000000-0000-0000-0000-000000000001','stale',
 '{"study_days":[1,3,5],"session_time":"18:00","session_minutes":30,"reminder_minutes_before":10,"is_active":true}',current_date,'Routine changed')$$,
 '40001',null,'Stale routine preview is rejected');
insert into console_values select 'draft',public.admin_save_catalog_draft(gen_random_uuid(),null,0,'Integration test draft','takhti-1-alif-0',
 '{"reference_text":"test target","description":"Draft only"}','Prepare a test draft');
select ok((select public.published_catalog((value->>'id')::uuid)->>'sha256' is not null from console_values where key='draft'),'Manager can preview a draft manifest');
select pg_temp.sign_in(5);
select throws_ok(format('select public.published_catalog(%L::uuid)',(select value->>'id' from console_values where key='draft')),'42501',null,'Parent cannot read unpublished targets');
select lives_ok($$select public.app_defaults()$$,'Parent can load supported app defaults');
select pg_temp.sign_in(1);
select throws_ok(format('select public.admin_publish_catalog(gen_random_uuid(),%L::uuid,1,%L)',(select value->>'id' from console_values where key='draft'),'Publish draft'),
 'P0001',null,'Publishing requires an exact pronunciation-service acknowledgement');
select throws_ok($$select public.admin_save_policy(gen_random_uuid(),null,0,'Unsafe matching policy',
 '{"repetitions_per_letter":5,"session_minutes":30,"study_days_per_week":5,"reference_matching":true}',true,'Attempt premature activation')$$,
 'P0001',null,'Policy cannot enable matching without an active validated reference');
insert into console_values select 'correction',public.admin_preview_correction('30000000-0000-0000-0000-000000000001',
 (select (value->>'id')::uuid from console_values where key='credit'),'revoke_credit',0);
select throws_ok(format('select public.admin_commit_correction(gen_random_uuid(),%L::uuid,%L::uuid,%L,0,%L,%L)',
 '30000000-0000-0000-0000-000000000001',(select value->>'id' from console_values where key='credit'),'revoke_credit',
 (select value->>'revision' from console_values where key='correction'),'Owner correction'),'P0001',null,'Owner correction cannot interrupt an active lesson');
reset role;
update public.lesson_sessions set status='completed',completed_at=now() where id='60000000-0000-0000-0000-000000000001';
set local role authenticated;
select pg_temp.sign_in(1);
select throws_ok(format('select public.admin_commit_correction(gen_random_uuid(),%L::uuid,%L::uuid,%L,0,%L,%L)',
 '30000000-0000-0000-0000-000000000001',(select value->>'id' from console_values where key='credit'),'revoke_credit',
 (select value->>'revision' from console_values where key='correction'),'Owner correction'),'40001',null,'Changed session invalidates correction preview');
update console_values set value=public.admin_preview_correction('30000000-0000-0000-0000-000000000001',
 (select (value->>'id')::uuid from console_values where key='credit'),'revoke_credit',0) where key='correction';
select lives_ok(format('select public.admin_commit_correction(gen_random_uuid(),%L::uuid,%L::uuid,%L,0,%L,%L)',
 '30000000-0000-0000-0000-000000000001',(select value->>'id' from console_values where key='credit'),'revoke_credit',
 (select value->>'revision' from console_values where key='correction'),'Owner correction'),'Owner can apply a current correction');
select pg_temp.sign_in(5);
select is((select count(*) from public.learner_revision_items),0::bigint,'Explicit owner correction removes active credit');
select pg_temp.sign_in(3);
select lives_ok($$select public.admin_review_assessment(gen_random_uuid(),'70000000-0000-0000-0000-000000000001',2,'correct','usable','Reviewed original again')$$,'Original recording can still be reviewed after correction');
select pg_temp.sign_in(5);
select is((select count(*) from public.learner_revision_items),0::bigint,'Re-reviewing old evidence does not undo an owner correction');
reset role;
update public.pronunciation_results set provider_payload=provider_payload||jsonb_build_object('target_version',(select target_version from public.recitation_attempts where id=attempt_id),
 'model_revision','fixture-model-v1','expected_phonemes','expected','observed_phonemes','observed','verdict','different','audio_quality',jsonb_build_object('duration_seconds',1))
 where id='80000000-0000-0000-0000-000000000001';
set local role authenticated;
select pg_temp.sign_in(3);
insert into console_values select 'reference',public.admin_propose_reference(gen_random_uuid(),'70000000-0000-0000-0000-000000000001','muaalem','Synthetic reference only');
select is((select value->>'status' from console_values where key='reference'),'candidate','Correct review creates only a reference candidate');
select lives_ok(format('select public.admin_transition_reference(gen_random_uuid(),%L::uuid,0,%L,%L)',(select value->>'id' from console_values where key='reference'),'review','Teacher verifies fixture label'),'Reviewer can verify candidate');
select lives_ok(format('select public.admin_transition_reference(gen_random_uuid(),%L::uuid,1,%L,%L)',(select value->>'id' from console_values where key='reference'),'evaluate','Evaluate held-out evidence'),'Evaluation runs without activating a rule');
select pg_temp.sign_in(1);
select throws_ok(format('select public.admin_transition_reference(gen_random_uuid(),%L::uuid,2,%L,%L)',(select value->>'id' from console_values where key='reference'),'activate','Try activation without data'),
 'P0001',null,'A rule with insufficient held-out evidence cannot activate');
select pg_temp.sign_in(5);
select lives_ok($$select public.save_learner_audio_consent('30000000-0000-0000-0000-000000000001',1,false,false)$$,'Parent can withdraw matching consent');
reset role;
select is((select status from qari_private.pronunciation_references limit 1),'disabled','Withdrawal disables the candidate immediately');
select ok(not exists(select 1 from qari_private.pronunciation_references where status='active'),'Synthetic tests leave no active matching rules');
set local role authenticated;
select pg_temp.sign_in(4);
select is((select count(*) from public.admin_parent_profiles where email is not null),0::bigint,'Viewer receives no parent contact details');
select throws_ok($$select public.admin_cleanup_status()$$,'42501',null,'Viewer cannot read cleanup operations');
select pg_temp.sign_in(3);
select throws_ok($$select public.admin_preview_routine('30000000-0000-0000-0000-000000000001','{}',current_date)$$,'42501',null,'Reviewer cannot manage routines');
select throws_ok($$select public.admin_add_access(gen_random_uuid(),'console-6@example.test','owner','Forged grant')$$,'42501',null,'Reviewer cannot grant access');
reset role;
update public.admin_users set is_active=false where user_id='10000000-0000-0000-0000-000000000003';
set local role authenticated;
select pg_temp.sign_in(3);
select throws_ok($$select public.admin_assessment_detail('70000000-0000-0000-0000-000000000001')$$,'42501',null,'Inactive reviewer cannot read recordings');
reset role;
update public.admin_users set is_active=true where user_id='10000000-0000-0000-0000-000000000003';
insert into qari_private.account_restrictions(user_id,suspended) values('10000000-0000-0000-0000-000000000005',true);
set local role authenticated;
select pg_temp.sign_in(5);
select throws_ok($$select public.learner_audio_consent('30000000-0000-0000-0000-000000000001')$$,'42501',null,'Suspension blocks functions with an existing token');
select is((select count(*) from public.children),0::bigint,'Suspension blocks direct database reads with an existing token');
select is((select count(*) from storage.objects),0::bigint,'Suspension blocks storage reads with an existing token');
reset role;
update qari_private.account_restrictions set suspended=false where user_id='10000000-0000-0000-0000-000000000005';
set local role authenticated;
select pg_temp.sign_in(1);
select lives_ok($$select public.admin_cleanup_status()$$,'Owner can inspect cleanup status');
select throws_ok($$select public.admin_prepare_operation(gen_random_uuid(),'teacher_playback','70000000-0000-0000-0000-000000000001','{}','Listen to example')$$,'P0001',null,'Missing teacher audio remains explicitly unavailable');
select lives_ok($$select public.admin_add_access(gen_random_uuid(),'console-6@example.test','viewer','Grant demo monitoring')$$,'Owner can add an existing account as Viewer');
reset role;
select is(qari_private.dispatch_audio_cleanup(),null::bigint,'Cleanup dispatcher sends nothing without environment credentials');
select ok(exists(select 1 from information_schema.columns where table_schema='qari_private' and table_name='audio_cleanup_jobs' and column_name='export_paths'),'Cleanup keeps artifact paths independently of deleted learners');

insert into public.takhti_completions(parent_id,child_id,study_plan_item_id,takhti_number,completed_items,total_items,total_attempts,evidence_source)
 values('10000000-0000-0000-0000-000000000005','30000000-0000-0000-0000-000000000001','50000000-0000-0000-0000-000000000001',1,1,1,1,'assessment');
insert into qari_private.progress_corrections(child_id,action,reason,impact)
 values('30000000-0000-0000-0000-000000000001','revoke_credit','Synthetic compensation fixture','{}');
insert into public.learner_reward_adjustments(parent_id,child_id,reward_id,correction_id,stars)
 select e.parent_id,e.child_id,e.id,c.id,-5 from public.learner_reward_events e cross join qari_private.progress_corrections c
 where e.child_id='30000000-0000-0000-0000-000000000001' and e.kind='takhti_mastery' and c.reason='Synthetic compensation fixture';
select lives_ok($$select qari_private.restore_reearned_mastery('30000000-0000-0000-0000-000000000001',1,'70000000-0000-0000-0000-000000000001')$$,'Re-earned mastery compensates the previous correction');
select lives_ok($$select qari_private.restore_reearned_mastery('30000000-0000-0000-0000-000000000001',1,'70000000-0000-0000-0000-000000000001')$$,'Repeated mastery reconciliation is safe');
select is((select sum(stars) from public.learner_reward_adjustments where reward_id is not null),0::bigint,'Restored mastery cancels exactly the earlier negative adjustment');
select is((select count(*) from public.learner_reward_events where kind='takhti_mastery'),1::bigint,'Original mastery reward is retained exactly once');

delete from auth.sessions where id='20000000-0000-0000-0000-000000000003';
set local role authenticated;
select pg_temp.sign_in(3);
select throws_ok($$select public.admin_assessment_detail('70000000-0000-0000-0000-000000000001')$$,'42501',null,'Revoked session loses audio-review access');
reset role;
select * from finish();
