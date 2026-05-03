create table if not exists public.child_study_routines (
  id uuid primary key default gen_random_uuid(),
  child_id uuid not null,
  parent_id uuid not null references public.profiles(id) on delete cascade,
  study_days integer[] not null default array[1, 2, 3, 4, 5],
  session_time time not null default time '17:00',
  session_minutes integer not null default 30 check (session_minutes between 15 and 60),
  reminder_minutes_before integer not null default 60 check (reminder_minutes_before between 0 and 1440),
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint child_study_routines_child_parent_fk
    foreign key (child_id, parent_id)
    references public.children(id, parent_id)
    on delete cascade,
  constraint child_study_routines_days_length_check
    check (cardinality(study_days) between 1 and 7),
  constraint child_study_routines_days_values_check
    check (study_days <@ array[1, 2, 3, 4, 5, 6, 7]),
  unique (child_id, parent_id)
);

create table if not exists public.study_plan_items (
  id uuid primary key default gen_random_uuid(),
  routine_id uuid not null references public.child_study_routines(id) on delete cascade,
  child_id uuid not null,
  parent_id uuid not null references public.profiles(id) on delete cascade,
  takhti_number integer not null check (takhti_number >= 1),
  lesson_date date not null,
  session_time time not null,
  session_minutes integer not null check (session_minutes between 15 and 60),
  reminder_minutes_before integer not null default 60 check (reminder_minutes_before between 0 and 1440),
  status text not null default 'scheduled' check (
    status in ('scheduled', 'completed', 'missed', 'rescheduled', 'skipped')
  ),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint study_plan_items_child_parent_fk
    foreign key (child_id, parent_id)
    references public.children(id, parent_id)
    on delete cascade
);

create index if not exists child_study_routines_parent_child_idx
on public.child_study_routines(parent_id, child_id);

create index if not exists study_plan_items_parent_child_date_idx
on public.study_plan_items(parent_id, child_id, lesson_date, session_time);

drop trigger if exists child_study_routines_set_updated_at on public.child_study_routines;
create trigger child_study_routines_set_updated_at
before update on public.child_study_routines
for each row
execute function public.set_updated_at();

drop trigger if exists study_plan_items_set_updated_at on public.study_plan_items;
create trigger study_plan_items_set_updated_at
before update on public.study_plan_items
for each row
execute function public.set_updated_at();

alter table public.child_study_routines enable row level security;
alter table public.study_plan_items enable row level security;

drop policy if exists "Parents can read own child study routines" on public.child_study_routines;
create policy "Parents can read own child study routines"
on public.child_study_routines
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own child study routines" on public.child_study_routines;
create policy "Parents can insert own child study routines"
on public.child_study_routines
for insert
to authenticated
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can update own child study routines" on public.child_study_routines;
create policy "Parents can update own child study routines"
on public.child_study_routines
for update
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id)
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can delete own child study routines" on public.child_study_routines;
create policy "Parents can delete own child study routines"
on public.child_study_routines
for delete
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can read own study plan items" on public.study_plan_items;
create policy "Parents can read own study plan items"
on public.study_plan_items
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own study plan items" on public.study_plan_items;
create policy "Parents can insert own study plan items"
on public.study_plan_items
for insert
to authenticated
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can update own study plan items" on public.study_plan_items;
create policy "Parents can update own study plan items"
on public.study_plan_items
for update
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id)
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can delete own study plan items" on public.study_plan_items;
create policy "Parents can delete own study plan items"
on public.study_plan_items
for delete
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.child_study_routines to authenticated;
grant select, insert, update, delete on public.study_plan_items to authenticated;
