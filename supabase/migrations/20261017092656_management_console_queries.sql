begin;
create function qari_private.report_rows(p_since timestamptz) returns table(id text,word text,takhti_number integer,status text,created_at timestamptz,recordings bigint,accepted bigint,practice_again bigint,uncertain bigint,service_failures bigint,reviewed bigint,dataset_labelled bigint,dataset_correct bigint,dataset_incorrect bigint,dataset_uncertain bigint,review_hours numeric)
language sql stable security definer set search_path='' as $$
select i.id,i.display_text as word,i.takhti_number,'summary'::text as status,null::timestamptz as created_at,
     count(a.id) as recordings,count(a.id) filter(where e.value->>'effective_verdict'='correct') as accepted,
     count(a.id) filter(where e.value->>'effective_verdict'='incorrect') as practice_again,
     count(a.id) filter(where e.value->>'effective_verdict'='cannot_judge') as uncertain,
     count(a.id) filter(where a.status='failed') as service_failures,
     count(a.id) filter(where e.value->>'effective_source'='admin_review') as reviewed,
     count(a.id) filter(where c.model_training and v.id is not null) as dataset_labelled,
     count(a.id) filter(where v.decision='correct' and c.model_training) as dataset_correct,
     count(a.id) filter(where v.decision='incorrect' and c.model_training) as dataset_incorrect,
     count(a.id) filter(where v.decision='cannot_judge' and c.model_training) as dataset_uncertain,
     avg(extract(epoch from(v.created_at-a.created_at))/3600) as review_hours
     from public.qaida_practice_items i left join public.recitation_attempts a on a.practice_item_id=i.id and a.created_at>=p_since
     left join lateral(select qari_private.effective_result(a.id) value) e on true
     left join qari_private.learner_consents c on c.child_id=a.child_id
     left join lateral(select * from qari_private.assessment_reviews where attempt_id=a.id order by revision desc limit 1) v on true
     group by i.id
$$;
revoke all on function qari_private.report_rows(timestamptz) from public,anon,authenticated;

create function qari_private.console_list(p_resource text,p_search text,p_page integer,p_filter text,p_since timestamptz,p_takhti integer,p_outcome text,p_processing text) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare query text; result jsonb;
begin
 perform qari_private.require_console(array['viewer','manager','reviewer'],false);
 if p_takhti is not null and p_takhti not between 1 and 10 then raise exception 'Invalid Takhti.'; end if;
 if p_page is null or p_page<1 or p_page>10000 or length(coalesce(p_search,''))>120 then raise exception 'Invalid page or search.'; end if;
 case p_resource
 when 'reviews','library' then
   perform qari_private.require_console(array['reviewer'],false);
   query:=$q$select a.id,a.child_id,c.display_name as learner,a.expected_text as word,i.takhti_number,
     a.created_at,a.status as processing_status,a.decision_revision,
     qari_private.effective_result(a.id)->>'effective_verdict' as effective_verdict,
     qari_private.effective_result(a.id)->>'effective_source' as effective_source,
     case when exists(select 1 from qari_private.assessment_reviews where attempt_id=a.id) then 'reviewed' else 'pending' end as status,
     r.provider_payload->>'combined_verdict' as model_verdict,r.provider_payload->'decision'->'score' as sound_match_score
     from public.recitation_attempts a join public.children c on c.id=a.child_id
     left join public.qaida_practice_items i on i.id=a.practice_item_id
     left join public.pronunciation_results r on r.attempt_id=a.id where a.created_at>=$3$q$;
   if p_resource='reviews' then query:=query||' and (r.passed is not true or exists(select 1 from qari_private.assessment_reviews where attempt_id=a.id))'; end if;
 when 'references' then
   perform qari_private.require_console(array['reviewer'],false);
   query:=$q$select r.id,r.item_id,i.display_text as word,r.recognizer,r.status,r.revision,r.created_at,
     r.expected_phonemes,r.observed_phonemes,
     (select report from qari_private.reference_evaluations where reference_id=r.id order by created_at desc,id desc limit 1) as evaluation
     from qari_private.pronunciation_references r join public.qaida_practice_items i on i.id=r.item_id$q$;
 when 'administrators' then
   perform qari_private.require_console('{}',false);
   query:=$q$select user_id as id,display_name,role,is_active,revision,created_at,
     case when is_active then 'active' else 'inactive' end as status from public.admin_users$q$;
 when 'audit' then
   perform qari_private.require_console('{}',false);
   query:=$q$select id::text,id as sequence,actor_id,action,subject_id,reason,changes,created_at,'recorded'::text as status
     from qari_private.admin_audit where created_at>=$3$q$;
 when 'operations' then
   perform qari_private.require_console('{}',false);
   query:=$q$select id,action,subject_id,status,failure_code,revision,created_at,updated_at from qari_private.admin_operations$q$;
 when 'curriculum' then
   query:=$q$select c.id,c.display_text as word,c.reference_text,c.takhti_number,c.item_order,
     'published'::text as status,null::timestamptz as created_at from public.qaida_practice_items c$q$;
 when 'catalog_releases' then
   perform qari_private.require_console(array['manager'],false);
   query:=$q$select id,title,status,revision,created_at,published_at from qari_private.catalog_releases$q$;
 when 'policies' then
   perform qari_private.require_console('{}',false);
   query:=$q$select id,title,status,revision,created_at,settings from qari_private.assessment_policies$q$;
 when 'reports' then
   query:=$q$select * from qari_private.report_rows($3)$q$;
 else raise exception 'Unknown console resource.' using errcode='22023';
 end case;
 execute 'select jsonb_build_object(''rows'',coalesce(jsonb_agg(row_data),''[]''::jsonb),''has_more'',coalesce(max(total),0)>$4+50,''total'',coalesce(max(total),0))
   from (select to_jsonb(q) as row_data,count(*) over() as total from ('||query||') q
   where to_jsonb(q)::text ilike $1 and ($2=''all'' or q.status=$2) and ($5 is null or to_jsonb(q)->>''takhti_number''=$5::text) and ($6 is null or to_jsonb(q)->>''effective_verdict''=$6) and ($7 is null or to_jsonb(q)->>''processing_status''=$7)
   order by q.created_at desc nulls last,q.id limit 50 offset $4) page'
 into result using '%'||coalesce(p_search,'')||'%',coalesce(nullif(p_filter,''),'all'),coalesce(p_since,'-infinity'::timestamptz),(p_page-1)*50,p_takhti,nullif(p_outcome,'all'),nullif(p_processing,'all');
 return result;
end $$;
create function public.admin_console_list(p_resource text,p_search text default '',p_page integer default 1,
 p_filter text default 'all',p_since timestamptz default null,p_takhti integer default null,p_outcome text default null,p_processing text default null) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.console_list(p_resource,p_search,p_page,p_filter,p_since,p_takhti,p_outcome,p_processing) $$;
create function qari_private.console_entity(p_kind text,p_id uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 perform qari_private.require_console(array['manager'],false);
 if p_kind='learner' then
   select jsonb_build_object('learner',to_jsonb(c),'routine',(select to_jsonb(r) from public.child_study_routines r where child_id=c.id),
    'family',(select jsonb_build_object('id',id,'full_name',full_name,'email',email,'updated_at',updated_at) from public.profiles where id=c.parent_id),
    'credits',coalesce((select jsonb_agg(jsonb_build_object('id',cr.id,'item_id',cr.item_id,'source',cr.source,'revoked',cr.revoked,'created_at',cr.created_at)) from qari_private.learning_credits cr where cr.child_id=c.id),'[]'),
    'rewards',coalesce((select jsonb_agg(to_jsonb(e)) from public.learner_reward_events e where child_id=c.id),'[]'))
   into result from public.children c where id=p_id;
 elsif p_kind='family' then
   select jsonb_build_object('id',p.id,'full_name',p.full_name,'email',p.email,'updated_at',p.updated_at,
     'settings',(select to_jsonb(s) from public.family_settings s where parent_id=p.id),
     'suspended',exists(select 1 from qari_private.account_restrictions where user_id=p.id and suspended))
   into result from public.profiles p where id=p_id and not exists(select 1 from public.admin_users where user_id=p.id);
 else raise exception 'Unknown entity.'; end if;
 return result;
end $$;
create function public.admin_console_entity(p_kind text,p_id uuid) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.console_entity(p_kind,p_id) $$;
create function qari_private.console_overview(p_since timestamptz) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 perform qari_private.require_console(array['viewer','manager','reviewer'],false);
 return jsonb_build_object(
  'pending_reviews',(select count(*) from public.recitation_attempts a left join public.pronunciation_results r on r.attempt_id=a.id
    where r.passed is not true and not exists(select 1 from qari_private.assessment_reviews where attempt_id=a.id)),
  'uncertain',(select count(*) from public.recitation_attempts a where a.created_at>=p_since and qari_private.effective_result(a.id)->>'effective_verdict'='cannot_judge'),
  'unresolved_skips',(select count(distinct (p.child_id,p.item_id)) from public.qaida_item_progress p
    where p.status='skipped' and not exists(select 1 from qari_private.learning_credits c where c.child_id=p.child_id and c.item_id=p.item_id and not c.revoked)),
  'active_learners',(select count(distinct child_id) from public.recitation_attempts where created_at>=p_since),
  'service_failures',(select count(*) from public.recitation_attempts where created_at>=p_since and status='failed'),
  'active_references',(select count(*) from qari_private.pronunciation_references where status='active'));
end $$;
create function public.admin_console_overview(p_since timestamptz) returns jsonb
language sql security invoker set search_path='' as $$ select qari_private.console_overview(p_since) $$;
revoke all on function qari_private.console_list(text,text,integer,text,timestamptz,integer,text,text),qari_private.console_entity(text,uuid),qari_private.console_overview(timestamptz)
 from public,anon,authenticated;
grant execute on function qari_private.console_list(text,text,integer,text,timestamptz,integer,text,text),qari_private.console_entity(text,uuid),qari_private.console_overview(timestamptz) to authenticated;
revoke all on function public.admin_console_list(text,text,integer,text,timestamptz,integer,text,text),public.admin_console_entity(text,uuid),public.admin_console_overview(timestamptz) from public,anon;
grant execute on function public.admin_console_list(text,text,integer,text,timestamptz,integer,text,text),public.admin_console_entity(text,uuid),public.admin_console_overview(timestamptz) to authenticated;
commit;
