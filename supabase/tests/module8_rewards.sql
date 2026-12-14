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
('81000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000000','authenticated','authenticated','rewards-test@aiqari.local','{}','{"full_name":"Reward Parent","terms_accepted":true}',now(),now()),
('81000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000000','authenticated','authenticated','rewards-other@aiqari.local','{}','{"full_name":"Other Parent","terms_accepted":true}',now(),now());
insert into public.children(id,parent_id,display_name,current_takhti) values
('82000000-0000-0000-0000-000000000001','81000000-0000-0000-0000-000000000001','Reward Learner',3);
select set_config('request.jwt.claims','{"sub":"81000000-0000-0000-0000-000000000001","role":"authenticated"}',true);
select public.save_study_routine('82000000-0000-0000-0000-000000000001',array[1,2,3,4,5],'17:00',30,60,current_date);
select set_config('reward.plan',(select id::text from public.study_plan_items where child_id='82000000-0000-0000-0000-000000000001' order by lesson_date limit 1),true);
select set_config('reward.session',public.start_lesson_session(current_setting('reward.plan')::uuid)->>'id',true);
select is((select count(*) from public.learner_reward_events where child_id='82000000-0000-0000-0000-000000000001'),0::bigint,'Planning and starting a session do not award stars');
select is((select min(effective_from) from public.learner_reward_routines where child_id='82000000-0000-0000-0000-000000000001'),(now() at time zone 'Asia/Karachi')::date+1,'New routines start counting tomorrow');

create function pg_temp.assess_current(p_match boolean) returns jsonb language plpgsql as $$
declare s public.lesson_sessions%rowtype; a jsonb; t uuid:=gen_random_uuid(); r jsonb;
begin
  select * into s from public.lesson_sessions where id=current_setting('reward.session')::uuid;
  a:=public.prepare_recitation(gen_random_uuid(),s.study_plan_item_id,s.current_item_id);
  insert into storage.objects(bucket_id,name) values('recitation-recordings',a->>'storage_path');
  perform public.mark_recitation_uploaded((a->>'id')::uuid);
  perform public.claim_recitation((a->>'id')::uuid,s.parent_id,t);
  r:=public.finalize_recitation((a->>'id')::uuid,t,pg_temp.model_assessment(s.current_item_id,p_match),'[]');
  return r;
end $$;
select set_config('reward.failed',pg_temp.assess_current(false)::text,true);
select is((current_setting('reward.failed')::jsonb->'new_reward'->>'stars')::integer,1,'Failed pronunciation earns the first effort star');
select is((public.learner_rewards_summary('82000000-0000-0000-0000-000000000001')->>'total_stars')::integer,1,'One daily effort star saved');
select ok((public.learner_rewards_summary('82000000-0000-0000-0000-000000000001')->>'first_step')::boolean,'First Step badge derives from first effort event');
select ok((pg_temp.assess_current(false)->'new_reward')='null'::jsonb,'A second assessment that day awards no new stars');
select ok(not(public.claim_recitation((current_setting('reward.failed')::jsonb->>'attempt_id')::uuid,'81000000-0000-0000-0000-000000000001',gen_random_uuid())->'result'?'new_reward'),'Saved-result retrieval has no animation receipt');
select is((public.learner_rewards_summary('82000000-0000-0000-0000-000000000001')->>'total_stars')::integer,1,'Recovery cannot duplicate effort stars');

do $$ declare s public.lesson_sessions%rowtype; r jsonb; done jsonb; p uuid; begin
  loop
    select * into s from public.lesson_sessions where id=current_setting('reward.session')::uuid;
    r:=pg_temp.assess_current(true);
    done:=public.complete_lesson_item(s.id,s.current_item_id,(r->>'id')::uuid);
    if done->'new_reward' is not null and done->'new_reward'<>'null'::jsonb then
      perform set_config('reward.mastery',done::text,true);
      perform set_config('reward.last_result',r::text,true);
      perform set_config('reward.last_item',s.current_item_id,true);
      exit;
    end if;
    if done->>'status'='completed' then
      select id into p from public.study_plan_items where child_id=s.child_id and status in ('scheduled','rescheduled') order by lesson_date limit 1;
      perform set_config('reward.session',public.start_lesson_session(p)->>'id',true);
    end if;
  end loop;
end $$;
select is((current_setting('reward.mastery')::jsonb->'new_reward'->>'stars')::integer,5,'Mastery awards five stars');
select is((public.learner_rewards_summary('82000000-0000-0000-0000-000000000001')->>'total_stars')::integer,6,'Effort plus mastery totals six stars');
select is((public.learner_rewards_summary('82000000-0000-0000-0000-000000000001')->'mastered_takhtis'),'[3]'::jsonb,'Mastered Takhti badge is reported');
select ok(not(public.complete_lesson_item(current_setting('reward.session')::uuid,current_setting('reward.last_item'),(current_setting('reward.last_result')::jsonb->>'id')::uuid)?'new_reward'),'Completion replay awards nothing');
select is((select sum(stars) from public.learner_reward_events where child_id='82000000-0000-0000-0000-000000000001'),6::bigint,'Retry does not multiply mastery rewards');

select set_config('reward.snapshot_count',(select count(*)::text from public.learner_reward_routines where child_id='82000000-0000-0000-0000-000000000001'),true);
update public.study_plan_items set lesson_date=lesson_date+1,status='rescheduled'
where id=(select id from public.study_plan_items where child_id='82000000-0000-0000-0000-000000000001' and status='scheduled' order by lesson_date limit 1);
select is((select count(*) from public.learner_reward_routines where child_id='82000000-0000-0000-0000-000000000001'),current_setting('reward.snapshot_count')::bigint,'Rescheduling does not rewrite streak expectations');

insert into public.children(id,parent_id,display_name) values
('82000000-0000-0000-0000-000000000003','81000000-0000-0000-0000-000000000001','Unassessed Learner');
select public.save_study_routine('82000000-0000-0000-0000-000000000003',array[1,2,3,4,5,6,7],'17:00',30,60,current_date);
select set_config('reward.other_plan',(select id::text from public.study_plan_items where child_id='82000000-0000-0000-0000-000000000003' order by lesson_date limit 1),true);
select set_config('reward.other_session',public.start_lesson_session(current_setting('reward.other_plan')::uuid)::text,true);
select set_config('reward.unassessed',public.prepare_recitation(gen_random_uuid(),current_setting('reward.other_plan')::uuid,current_setting('reward.other_session')::jsonb->>'current_item_id')->>'id',true);
select is((public.learner_rewards_summary('82000000-0000-0000-0000-000000000003')->>'total_stars')::integer,0,'Pending upload earns nothing');
update public.recitation_attempts set status='failed',error_message='No usable speech was assessed. Record again.' where id=current_setting('reward.unassessed')::uuid;
select is((public.learner_rewards_summary('82000000-0000-0000-0000-000000000003')->>'total_stars')::integer,0,'Failed upload or no-speech result earns nothing');
update public.study_plan_items set status='completed' where id=current_setting('reward.other_plan')::uuid;
select is((public.learner_rewards_summary('82000000-0000-0000-0000-000000000003')->>'total_stars')::integer,0,'Manual attendance marking earns nothing');
insert into public.pronunciation_results(attempt_id,parent_id,child_id,provider,provider_payload)
values(current_setting('reward.unassessed')::uuid,'81000000-0000-0000-0000-000000000001','82000000-0000-0000-0000-000000000003','modal_ensemble','{"completion_policy":"either-model-match-v1"}');
update public.recitation_attempts set status='assessed',assessed_at=(select activated_at-interval '1 second' from qari_private.reward_activation) where id=current_setting('reward.unassessed')::uuid;
select is((public.learner_rewards_summary('82000000-0000-0000-0000-000000000003')->>'total_stars')::integer,0,'No backfill for assessment timestamps preceding activation');

create function pg_temp.reject_reward() returns trigger language plpgsql as $$ begin raise exception 'Test reward failure'; end $$;
create trigger test_reject_reward before insert on public.learner_reward_events for each row execute function pg_temp.reject_reward();
select set_config('reward.before_results',(select count(*)::text from public.pronunciation_results),true);
select set_config('reward.before_attempts',(select count(*)::text from public.recitation_attempts),true);
select set_config('reward.session',public.start_lesson_session((select id from public.study_plan_items where child_id='82000000-0000-0000-0000-000000000001' and status in ('scheduled','rescheduled') order by lesson_date limit 1))->>'id',true);
select throws_ok($$select pg_temp.assess_current(false)$$,'P0001','Test reward failure','Award failure rolls back assessment finalization');
select is((select count(*) from public.pronunciation_results),current_setting('reward.before_results')::bigint,'No partially saved assessment on reward failure');
select is((select count(*) from public.recitation_attempts),current_setting('reward.before_attempts')::bigint,'No partially saved attempt from the rolled-back helper');
drop trigger test_reject_reward on public.learner_reward_events;

-- Fixed dates make streak expectations reproducible.
delete from public.learner_reward_routines where child_id='82000000-0000-0000-0000-000000000001';
insert into public.learner_reward_routines(child_id,parent_id,effective_from,study_days,is_active)
values('82000000-0000-0000-0000-000000000001','81000000-0000-0000-0000-000000000001','2026-01-05',array[1,2,3,4,5],true);
update public.learner_reward_events set reward_date='2026-01-05' where child_id='82000000-0000-0000-0000-000000000001' and kind='daily_effort';
insert into public.learner_reward_events(parent_id,child_id,kind,stars,reward_date,result_id)
select '81000000-0000-0000-0000-000000000001','82000000-0000-0000-0000-000000000001','daily_effort',1,d::date,(current_setting('reward.failed')::jsonb->>'id')::uuid
from generate_series('2026-01-06'::date,'2026-01-10'::date,interval '1 day') d;
select is((qari_private.reward_streak('82000000-0000-0000-0000-000000000001','2026-01-09')->>'current_streak')::integer,5,'Five planned days produce a five-day streak');
select is((qari_private.reward_streak('82000000-0000-0000-0000-000000000001','2026-01-11')->>'current_streak')::integer,5,'Weekend preserves streak; bonus-day practice does not increment it');
select is(qari_private.reward_streak('82000000-0000-0000-0000-000000000001','2026-01-11')->>'today_status','day_off','Day off is explicit');
select is((qari_private.reward_streak('82000000-0000-0000-0000-000000000001','2026-01-12')->>'current_streak')::integer,5,'Pending today preserves streak until midnight');
select is(qari_private.reward_streak('82000000-0000-0000-0000-000000000001','2026-01-12')->>'today_status','pending','Planned unpracticed today is pending');
select is((qari_private.reward_streak('82000000-0000-0000-0000-000000000001','2026-01-13')->>'current_streak')::integer,0,'A closed missed planned day breaks the streak');
select is((qari_private.reward_streak('82000000-0000-0000-0000-000000000001','2026-01-13')->>'best_streak')::integer,5,'Best streak and Consistent Learner qualification remain earned');
insert into public.learner_reward_routines(child_id,parent_id,effective_from,study_days,is_active)
values('82000000-0000-0000-0000-000000000001','81000000-0000-0000-0000-000000000001','2026-01-12',array[2],true);
select is((qari_private.reward_streak('82000000-0000-0000-0000-000000000001','2026-01-13')->>'current_streak')::integer,5,'Changed routine uses its effective date without rewriting the earlier week');
insert into public.learner_reward_routines(child_id,parent_id,effective_from,study_days,is_active)
values('82000000-0000-0000-0000-000000000001','81000000-0000-0000-0000-000000000001','2026-01-13','{}',false);
select ok(not(qari_private.reward_streak('82000000-0000-0000-0000-000000000001','2026-01-20')->>'has_active_routine')::boolean,'Inactive routine hides the current streak');
select is((qari_private.reward_streak('82000000-0000-0000-0000-000000000001','2026-01-20')->>'best_streak')::integer,5,'Pausing the routine retains earned consistency');
select is(('2026-01-05 18:59:59+00'::timestamptz at time zone 'Asia/Karachi')::date,'2026-01-05'::date,'Karachi date before midnight');
select is(('2026-01-05 19:00:00+00'::timestamptz at time zone 'Asia/Karachi')::date,'2026-01-06'::date,'Karachi date at midnight');

set local role authenticated;
select lives_ok($$update public.child_study_routines set study_days=array[1,3,5] where child_id='82000000-0000-0000-0000-000000000001'$$,'Routine edits record a new snapshot');
select is((select study_days from public.learner_reward_routines where child_id='82000000-0000-0000-0000-000000000001' and effective_from='2026-01-05'),array[1,2,3,4,5],'Past routine snapshot is unchanged');
select is((select study_days from public.learner_reward_routines where child_id='82000000-0000-0000-0000-000000000001' and effective_from=(now() at time zone 'Asia/Karachi')::date+1),array[1,3,5],'Edited routine applies tomorrow');
select ok(not has_table_privilege('authenticated','public.learner_reward_events','INSERT'),'Parents cannot issue stars');
select ok(not has_table_privilege('authenticated','public.learner_reward_events','UPDATE'),'Parents cannot alter rewards');
select ok(not has_table_privilege('authenticated','public.learner_reward_routines','UPDATE'),'Parents cannot rewrite streak history');
select set_config('request.jwt.claims','{"sub":"81000000-0000-0000-0000-000000000002","role":"authenticated"}',true);
select is((select count(*) from public.learner_reward_events),0::bigint,'Other parent cannot read rewards');
select is((select count(*) from public.learner_reward_routines),0::bigint,'Other parent cannot read routine history');
select is((public.learner_rewards_summary('82000000-0000-0000-0000-000000000001')->>'total_stars')::integer,0,'Summary is isolated by parent');
select is((public.learner_rewards_summary('82000000-0000-0000-0000-000000000001')->>'best_streak')::integer,0,'Streak helper does not leak another learner');
reset role;
select * from finish();
rollback;
