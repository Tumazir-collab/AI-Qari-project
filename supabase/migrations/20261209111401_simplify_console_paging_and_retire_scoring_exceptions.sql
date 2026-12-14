begin;

drop function public.admin_console_list(text,text,integer,text,timestamptz,integer,text,text);
drop function qari_private.console_list(text,text,integer,text,timestamptz,integer,text,text);

create function qari_private.console_list(p_resource text,p_search text,p_page integer,p_filter text,p_since timestamptz,p_takhti integer,p_outcome text,p_processing text,p_page_size integer) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare query text; result jsonb; page_offset integer;
begin
 perform qari_private.require_console(array['viewer','manager','reviewer'],false);
 if p_takhti is not null and p_takhti not between 1 and 16 then raise exception 'Invalid Takhti.'; end if;
 if p_page is null or p_page not between 1 and 10000
    or p_page_size is null or p_page_size not between 1 and 50
    or length(coalesce(p_search,'')) > 120 then
   raise exception 'Invalid page or search.' using errcode='22023';
 end if;
 page_offset := (p_page - 1) * p_page_size;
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
 execute $paging$
   with filtered as materialized (
     select q.id, q.created_at, to_jsonb(q) as row_data
     from ($paging$ || query || $paging$) q
     where to_jsonb(q)::text ilike $1
       and ($2 = 'all' or q.status = $2)
       and ($5 is null or to_jsonb(q)->>'takhti_number' = $5::text)
       and ($6 is null or to_jsonb(q)->>'effective_verdict' = $6)
       and ($7 is null or to_jsonb(q)->>'processing_status' = $7)
   ), page as (
     select id, created_at, row_data
     from filtered
     order by created_at desc nulls last, id
     limit $8 offset $4
   ), totals as (
     select count(*) as total from filtered
   )
   select jsonb_build_object(
     'rows', coalesce((select jsonb_agg(row_data order by created_at desc nulls last, id) from page), '[]'::jsonb),
     'has_more', total > $4 + $8,
     'total', total
   )
   from totals
 $paging$
 into result using '%' || coalesce(p_search,'') || '%',
   coalesce(nullif(p_filter,''),'all'), coalesce(p_since,'-infinity'::timestamptz),
   page_offset, p_takhti, nullif(p_outcome,'all'), nullif(p_processing,'all'), p_page_size;
 return result;
end $$;

create function public.admin_console_list(
  p_resource text, p_search text default '', p_page integer default 1,
  p_filter text default 'all', p_since timestamptz default null,
  p_takhti integer default null, p_outcome text default null,
  p_processing text default null, p_page_size integer default 50
)
returns jsonb language sql security invoker set search_path='' as $$
  select qari_private.console_list(
    p_resource,p_search,p_page,p_filter,p_since,p_takhti,p_outcome,p_processing,p_page_size
  );
$$;

revoke all on function
  public.admin_console_list(text,text,integer,text,timestamptz,integer,text,text,integer),
  qari_private.console_list(text,text,integer,text,timestamptz,integer,text,text,integer)
from public,anon,authenticated;
grant execute on function
  public.admin_console_list(text,text,integer,text,timestamptz,integer,text,text,integer),
  qari_private.console_list(text,text,integer,text,timestamptz,integer,text,text,integer)
to authenticated;

drop function public.admin_withdrawal_manifest();
drop function public.admin_console_capabilities();

do $$
declare
  definition text := replace(pg_get_functiondef('public.finalize_recitation(uuid,uuid,jsonb,jsonb)'::regprocedure), E'\r\n', E'\n');
  previous text := replace($old$v_score:=case when v_raw->>'completion_policy'='either-model-or-scored-match-v2'
    then qari_private.assessment_sound_score(v_raw)
    else qari_private.decision_sound_score(v_raw->'decision') end;$old$, E'\r\n', E'\n');
begin
  if strpos(definition, previous) = 0 then
    raise exception 'Unexpected assessment scoring contract.';
  end if;
  execute replace(definition, previous, $new$v_score:=qari_private.decision_sound_score(v_raw->'decision');$new$);
end $$;

drop function qari_private.assessment_sound_score(jsonb);
drop function qari_private.pronunciation_exception(jsonb,text,boolean);

-- Revision lists only offer exercises in the current curriculum.
create or replace view public.learner_review_items with (security_invoker = true) as
select r.*, 'completed'::text as word_status, null::timestamptz as skipped_at
from public.learner_revision_items r
join public.qaida_practice_items c on c.id = r.item_id and c.is_active
union all
select s.parent_id, s.child_id, s.item_id, s.lesson_item_id, s.takhti_number,
  s.item_order, s.display_text, s.reference_text, s.study_plan_item_id, s.session_id,
  s.routine_id, s.lesson_date, s.session_time, s.session_minutes,
  s.reminder_minutes_before, s.status, null::timestamptz as completed_at,
  'skipped'::text as word_status, s.skipped_at
from public.learner_skipped_items s
join public.qaida_practice_items c on c.id = s.item_id and c.is_active;

commit;
