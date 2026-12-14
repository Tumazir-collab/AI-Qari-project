create or replace function qari_private.console_list(p_resource text,p_search text,p_page integer,p_filter text,p_since timestamptz,p_takhti integer,p_outcome text,p_processing text) returns jsonb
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
   query:=$q$select id,action,subject_id,status,failure_code,revision,created_at,updated_at from qari_private.admin_operations where created_at>=$3$q$;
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
