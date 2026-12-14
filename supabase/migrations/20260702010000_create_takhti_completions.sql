create table if not exists public.takhti_completions (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null references public.profiles(id) on delete cascade,
  child_id uuid not null,
  study_plan_item_id uuid not null references public.study_plan_items(id) on delete cascade,
  takhti_number integer not null check (takhti_number >= 1),
  takhti_completed boolean not null default true,
  completed_items integer not null check (completed_items >= 0),
  total_items integer not null check (total_items > 0),
  total_attempts integer not null default 0 check (total_attempts >= 0),
  average_score numeric check (average_score is null or average_score between 0 and 100),
  weak_letters text[] not null default '{}',
  completed_at timestamptz not null default timezone('utc', now()),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  unique (study_plan_item_id, parent_id),
  constraint takhti_completions_child_parent_fk
    foreign key (child_id, parent_id)
    references public.children(id, parent_id)
    on delete cascade
);

create index if not exists takhti_completions_parent_child_idx
on public.takhti_completions(parent_id, child_id, completed_at desc);

drop trigger if exists takhti_completions_set_updated_at on public.takhti_completions;
create trigger takhti_completions_set_updated_at
before update on public.takhti_completions
for each row
execute function public.set_updated_at();

alter table public.takhti_completions enable row level security;

drop policy if exists "Parents can read own takhti completions" on public.takhti_completions;
create policy "Parents can read own takhti completions"
on public.takhti_completions
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own takhti completions" on public.takhti_completions;
create policy "Parents can insert own takhti completions"
on public.takhti_completions
for insert
to authenticated
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can update own takhti completions" on public.takhti_completions;
create policy "Parents can update own takhti completions"
on public.takhti_completions
for update
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id)
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

grant select, insert, update on public.takhti_completions to authenticated;
