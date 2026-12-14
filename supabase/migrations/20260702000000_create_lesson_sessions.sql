create table if not exists public.lesson_sessions (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null references public.profiles(id) on delete cascade,
  child_id uuid not null,
  study_plan_item_id uuid not null references public.study_plan_items(id) on delete cascade,
  takhti_number integer not null check (takhti_number >= 1),
  scheduled_date date not null,
  scheduled_item_ids text[] not null default array[]::text[],
  completed_item_ids text[] not null default array[]::text[],
  current_item_id text,
  status text not null default 'not_started' check (
    status in ('not_started', 'in_progress', 'completed')
  ),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint lesson_sessions_child_parent_fk
    foreign key (child_id, parent_id)
    references public.children(id, parent_id)
    on delete cascade,
  unique (study_plan_item_id, parent_id)
);

create table if not exists public.qaida_item_progress (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null references public.profiles(id) on delete cascade,
  child_id uuid not null,
  study_plan_item_id uuid not null references public.study_plan_items(id) on delete cascade,
  takhti_number integer not null check (takhti_number >= 1),
  item_id text not null,
  status text not null default 'locked' check (
    status in ('locked', 'scheduledNext', 'current', 'completed')
  ),
  pronunciation_score numeric,
  attempts_count integer not null default 0 check (attempts_count >= 0),
  completed_at timestamptz,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint qaida_item_progress_child_parent_fk
    foreign key (child_id, parent_id)
    references public.children(id, parent_id)
    on delete cascade,
  unique (study_plan_item_id, item_id, parent_id)
);

create index if not exists lesson_sessions_parent_child_date_idx
on public.lesson_sessions(parent_id, child_id, scheduled_date desc);

create index if not exists qaida_item_progress_parent_child_takhti_idx
on public.qaida_item_progress(parent_id, child_id, takhti_number);

drop trigger if exists lesson_sessions_set_updated_at on public.lesson_sessions;
create trigger lesson_sessions_set_updated_at
before update on public.lesson_sessions
for each row
execute function public.set_updated_at();

drop trigger if exists qaida_item_progress_set_updated_at on public.qaida_item_progress;
create trigger qaida_item_progress_set_updated_at
before update on public.qaida_item_progress
for each row
execute function public.set_updated_at();

alter table public.lesson_sessions enable row level security;
alter table public.qaida_item_progress enable row level security;

drop policy if exists "Parents can read own lesson sessions" on public.lesson_sessions;
create policy "Parents can read own lesson sessions"
on public.lesson_sessions
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own lesson sessions" on public.lesson_sessions;
create policy "Parents can insert own lesson sessions"
on public.lesson_sessions
for insert
to authenticated
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can update own lesson sessions" on public.lesson_sessions;
create policy "Parents can update own lesson sessions"
on public.lesson_sessions
for update
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id)
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can read own qaida item progress" on public.qaida_item_progress;
create policy "Parents can read own qaida item progress"
on public.qaida_item_progress
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own qaida item progress" on public.qaida_item_progress;
create policy "Parents can insert own qaida item progress"
on public.qaida_item_progress
for insert
to authenticated
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can update own qaida item progress" on public.qaida_item_progress;
create policy "Parents can update own qaida item progress"
on public.qaida_item_progress
for update
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id)
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

grant select, insert, update on public.lesson_sessions to authenticated;
grant select, insert, update on public.qaida_item_progress to authenticated;
