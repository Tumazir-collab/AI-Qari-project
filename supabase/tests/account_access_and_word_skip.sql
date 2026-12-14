begin;
set local lock_timeout = '8s';
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(1);
insert into auth.users(id,instance_id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at) values
('a1400000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000000','authenticated','authenticated',
 'skip-standard@aiqari.local','{}','{"full_name":"Skip Fixture","account_type":"developer"}',now(),now()),
('a1400000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000000','authenticated','authenticated',
 'skip-developer@aiqari.local','{"account_type":"developer"}','{"full_name":"Developer Fixture"}',now(),now());
insert into public.children(id,parent_id,display_name,current_takhti) values
('a2400000-0000-0000-0000-000000000001','a1400000-0000-0000-0000-000000000001','Skip Learner',1),
('a2400000-0000-0000-0000-000000000002','a1400000-0000-0000-0000-000000000002','Other Learner',1);
select set_config('request.jwt.claims','{"sub":"a1400000-0000-0000-0000-000000000001","role":"authenticated"}',true);
select public.save_study_routine('a2400000-0000-0000-0000-000000000001',array[1,2,3,4,5,6,7],'17:00',30,60,current_date);
select set_config('skip_test.plan',(select id::text from public.study_plan_items
  where child_id='a2400000-0000-0000-0000-000000000001' order by lesson_date limit 1),true);
set local role authenticated;
do $$
declare s jsonb; r jsonb; word text;
begin
  if public.account_capabilities()->>'account_type' <> 'standard' then
    raise exception 'User metadata must not grant developer access'; end if;
  if public.learner_curriculum_summary('a2400000-0000-0000-0000-000000000001')->>'developer_access' <> 'false' then
    raise exception 'Standard curriculum was unlocked'; end if;
  if public.learner_curriculum_summary('a2400000-0000-0000-0000-000000000002') is not null then
    raise exception 'Cross-parent curriculum access'; end if;
  s := public.start_lesson_session(current_setting('skip_test.plan')::uuid);
  perform set_config('skip_test.session',s->>'id',true);
  word := s->>'current_item_id';
  perform set_config('skip_test.word',word,true);
  perform set_config('skip_test.second',s->'scheduled_item_ids'->>1,true);
  begin
    perform public.skip_lesson_item((s->>'id')::uuid,'locked-word');
    raise exception 'Locked-word skip was accepted';
  exception when insufficient_privilege then null; end;
  r := public.skip_lesson_item((s->>'id')::uuid,word);
  if r->>'current_item_id' is distinct from s->'scheduled_item_ids'->>1
    or jsonb_array_length(r->'completed_item_ids') <> 0
    or jsonb_array_length(r->'skipped_item_ids') <> 1
    or not(r->'skipped_word_ids' ? word) then
    raise exception 'Skip must advance and remain separate from mastery'; end if;
  if (select count(*) from public.learner_review_items
    where child_id='a2400000-0000-0000-0000-000000000001' and word_status='skipped') <> 1 then
    raise exception 'Skipped word is unavailable for retry'; end if;
  if public.skip_lesson_item((s->>'id')::uuid,word) is distinct from r then
    raise exception 'Skip retry was not idempotent'; end if;
  r := public.skip_lesson_item((s->>'id')::uuid,current_setting('skip_test.second'));
  if r->>'status' <> 'completed' or r->>'current_item_id' is not null
    or jsonb_array_length(r->'completed_item_ids') <> 0
    or jsonb_array_length(r->'skipped_item_ids') <> 2 then
    raise exception 'Final-word skip did not finish the session correctly'; end if;
  if (select status from public.study_plan_items where id=current_setting('skip_test.plan')::uuid) <> 'completed'
    or (select current_takhti from public.children where id='a2400000-0000-0000-0000-000000000001') <> 1
    or exists(select 1 from public.takhti_completions where child_id='a2400000-0000-0000-0000-000000000001')
    or exists(select 1 from public.learner_reward_events where child_id='a2400000-0000-0000-0000-000000000001')
    or exists(select 1 from public.recitation_attempts where child_id='a2400000-0000-0000-0000-000000000001') then
    raise exception 'Skip falsely recorded assessment, advancement or rewards'; end if;
  perform public.prepare_recitation('a4400000-0000-0000-0000-000000000001',
    current_setting('skip_test.plan')::uuid,word,'lesson');
  begin
    perform public.prepare_recitation('a4400000-0000-0000-0000-000000000003',
      current_setting('skip_test.plan')::uuid,word,'revision');
    raise exception 'An uncleared skipped word was treated as mastery revision';
  exception when insufficient_privilege then null; end;
  s := public.start_lesson_session((select id from public.study_plan_items
    where child_id='a2400000-0000-0000-0000-000000000001' and status='scheduled'
    order by lesson_date limit 1));
  if s->>'current_item_id' in (word,current_setting('skip_test.second')) then
    raise exception 'Skipped words blocked the fresh-word queue'; end if;
end $$;
reset role;

update public.recitation_attempts set status='submitted',processing_token='a5400000-0000-0000-0000-000000000001'
  where id='a4400000-0000-0000-0000-000000000001';
select set_config('skip_test.result', public.finalize_recitation(
  'a4400000-0000-0000-0000-000000000001','a5400000-0000-0000-0000-000000000001',
  jsonb_build_object('provider','modal_ensemble','weak_letters','[]'::jsonb,'raw',jsonb_build_object(
    'item_id',current_setting('skip_test.word'),'status','ok','verdict','match',
    'expected_phonemes','بَااء','observed_phonemes','بَااء','differences','[]'::jsonb,
    'combined_verdict','match','completion_policy','either-model-match-v1')),'[]'::jsonb)->>'id',true);
set local role authenticated;
do $$
declare s jsonb;
begin
  begin
    perform public.complete_lesson_item(current_setting('skip_test.session')::uuid,
      current_setting('skip_test.second'),current_setting('skip_test.result')::uuid);
    raise exception 'A result for a different word cleared the skip';
  exception when insufficient_privilege then null; end;
  s := public.complete_lesson_item(current_setting('skip_test.session')::uuid,
    current_setting('skip_test.word'),current_setting('skip_test.result')::uuid);
  if s->'skipped_word_ids' ? current_setting('skip_test.word')
    or s->'skipped_item_ids' ? current_setting('skip_test.word')
    or not(s->'completed_item_ids' ? current_setting('skip_test.word')) then
    raise exception 'Passing retry did not clear the red marker'; end if;
  if not exists(select 1 from public.learner_review_items
    where child_id='a2400000-0000-0000-0000-000000000001'
      and item_id=current_setting('skip_test.word') and word_status='completed') then
    raise exception 'Cleared skipped word did not become normal revision'; end if;
  if (public.complete_lesson_item(current_setting('skip_test.session')::uuid,
    current_setting('skip_test.word'),current_setting('skip_test.result')::uuid) - 'new_reward')
      is distinct from (s - 'new_reward')
    or (select count(*) from public.qaida_item_progress
      where child_id='a2400000-0000-0000-0000-000000000001'
        and item_id=current_setting('skip_test.word') and status='completed') <> 1 then
    raise exception 'Clearing retry was not idempotent'; end if;
end $$;
reset role;

select set_config('request.jwt.claims','{"sub":"a1400000-0000-0000-0000-000000000002","role":"authenticated"}',true);
set local role authenticated;
do $$
begin
  if public.account_capabilities()->>'account_type' <> 'developer'
    or public.learner_curriculum_summary('a2400000-0000-0000-0000-000000000002')->>'developer_access' <> 'true' then
    raise exception 'Server-owned developer role was not applied'; end if;
  if exists(select 1 from public.learner_skipped_items where child_id='a2400000-0000-0000-0000-000000000001')
    or exists(select 1 from public.learner_review_items where child_id='a2400000-0000-0000-0000-000000000001') then
    raise exception 'Cross-parent retry data access'; end if;
  begin
    perform public.skip_lesson_item(current_setting('skip_test.session')::uuid,current_setting('skip_test.second'));
    raise exception 'Cross-parent skip was accepted';
  exception when insufficient_privilege then null; end;
  begin
    perform public.complete_lesson_item(current_setting('skip_test.session')::uuid,
      current_setting('skip_test.word'),current_setting('skip_test.result')::uuid);
    raise exception 'Cross-parent clear was accepted';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
do $$
begin
  if has_function_privilege('anon','public.skip_lesson_item(uuid,text)','execute')
    or has_function_privilege('anon','public.account_capabilities()','execute')
    or has_table_privilege('authenticated','public.qaida_item_progress','update')
    or has_table_privilege('authenticated','public.lesson_sessions','update') then
    raise exception 'Anonymous or direct-client progress privileges were broadened'; end if;
end $$;
select pass('Account boundaries, skip persistence, progression, clearing and idempotence');
select * from finish();
rollback;
