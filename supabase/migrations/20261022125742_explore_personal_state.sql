-- Explore records belong to the parent, never to a selected learner.
create table public.explore_state (
  parent_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  kind text not null check (kind in ('saved','reading','preferences','counter','adhkar')),
  entry_key text not null check (length(entry_key) between 1 and 160),
  value jsonb not null check (jsonb_typeof(value) = 'object' and octet_length(value::text) <= 8192),
  revision bigint not null default 1 check (revision > 0),
  updated_at timestamptz not null default now(),
  primary key (parent_id, kind, entry_key)
);
create table public.explore_mutations (
  parent_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  mutation_id uuid not null,
  result jsonb not null,
  created_at timestamptz not null default now(),
  primary key (parent_id, mutation_id)
);
alter table public.explore_state enable row level security;
alter table public.explore_mutations enable row level security;
create policy "Own Explore state" on public.explore_state for all to authenticated
  using (parent_id = (select auth.uid())) with check (parent_id = (select auth.uid()));
create policy "Own Explore receipts" on public.explore_mutations for all to authenticated
  using (parent_id = (select auth.uid())) with check (parent_id = (select auth.uid()));
revoke all on public.explore_state, public.explore_mutations from anon;
grant select, insert, update on public.explore_state to authenticated;
grant select, insert on public.explore_mutations to authenticated;

create function public.explore_apply_change(
  p_mutation_id uuid, p_kind text, p_key text, p_value jsonb,
  p_base_revision bigint, p_delta integer default null
) returns jsonb language plpgsql security invoker set search_path = '' as $$
declare
  actor uuid := auth.uid();
  current_row public.explore_state;
  receipt jsonb;
  next_value jsonb;
begin
  if actor is null then raise exception 'Authentication required' using errcode = '42501'; end if;
  if p_mutation_id is null or p_kind is null or p_kind not in ('saved','reading','preferences','counter','adhkar')
    or p_key is null or length(p_key) not between 1 and 160
    or p_value is null or jsonb_typeof(p_value) <> 'object' or octet_length(p_value::text) > 8192
    or p_base_revision is null or p_base_revision < 0 then
    raise exception 'Invalid Explore change' using errcode = '22023';
  end if;
  if p_delta is not null and (p_kind <> 'counter' or p_delta not in (-1,1)) then
    raise exception 'Invalid counter change' using errcode = '22023';
  end if;
  -- Serialize retries even when the same operation arrives from two connections.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(actor::text || p_mutation_id::text, 0));
  select result into receipt from public.explore_mutations where parent_id = actor and mutation_id = p_mutation_id;
  if found then return receipt; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(actor::text || p_kind || ':' || p_key, 0));
  select * into current_row from public.explore_state where parent_id = actor and kind = p_kind and entry_key = p_key;
  if p_delta is null and coalesce(current_row.revision, 0) <> p_base_revision then
    return jsonb_build_object('conflict', true, 'row', to_jsonb(current_row));
  end if;
  next_value := p_value;
  if p_delta is not null then
    next_value := coalesce(current_row.value, '{}'::jsonb) || p_value || jsonb_build_object('count',
      greatest(0, coalesce((current_row.value->>'count')::bigint, 0) + p_delta));
  end if;
  insert into public.explore_state(parent_id,kind,entry_key,value,revision)
    values(actor,p_kind,p_key,next_value,1)
    on conflict(parent_id,kind,entry_key) do update
      set value = excluded.value, revision = explore_state.revision + 1, updated_at = now()
    returning * into current_row;
  receipt := jsonb_build_object('conflict', false, 'row', to_jsonb(current_row));
  insert into public.explore_mutations(parent_id,mutation_id,result) values(actor,p_mutation_id,receipt);
  return receipt;
end;
$$;
revoke all on function public.explore_apply_change(uuid,text,text,jsonb,bigint,integer) from public, anon;
grant execute on function public.explore_apply_change(uuid,text,text,jsonb,bigint,integer) to authenticated;
