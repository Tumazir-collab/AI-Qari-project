create table if not exists public.qaida_takhtis (
  takhti_number integer primary key check (takhti_number >= 1),
  title text not null check (char_length(trim(title)) between 2 and 120),
  description text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create table if not exists public.qaida_lesson_items (
  id uuid primary key default gen_random_uuid(),
  takhti_number integer not null references public.qaida_takhtis(takhti_number) on delete cascade,
  item_order integer not null check (item_order >= 1),
  item_type text not null default 'exercise' check (item_type in ('letters', 'words', 'exercise', 'revision')),
  arabic_text text not null check (char_length(trim(arabic_text)) > 0),
  transliteration text,
  instruction text,
  hint_text text,
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  unique (takhti_number, item_order)
);

create table if not exists public.child_checklist_items (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null references public.profiles(id) on delete cascade,
  child_id uuid not null,
  label text not null check (char_length(trim(label)) between 2 and 120),
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint child_checklist_items_child_parent_fk
    foreign key (child_id, parent_id)
    references public.children(id, parent_id)
    on delete cascade
);

create table if not exists public.study_session_checklists (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null references public.profiles(id) on delete cascade,
  child_id uuid not null,
  study_plan_item_id uuid not null references public.study_plan_items(id) on delete cascade,
  checked_item_ids uuid[] not null default array[]::uuid[],
  completed_at timestamptz not null default timezone('utc', now()),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint study_session_checklists_child_parent_fk
    foreign key (child_id, parent_id)
    references public.children(id, parent_id)
    on delete cascade,
  unique (study_plan_item_id, parent_id)
);

create index if not exists qaida_takhtis_active_sort_idx
on public.qaida_takhtis(is_active, sort_order, takhti_number);

create index if not exists qaida_lesson_items_takhti_order_idx
on public.qaida_lesson_items(takhti_number, is_active, item_order);

create index if not exists child_checklist_items_parent_child_order_idx
on public.child_checklist_items(parent_id, child_id, is_active, sort_order);

create index if not exists study_session_checklists_parent_child_plan_idx
on public.study_session_checklists(parent_id, child_id, study_plan_item_id);

drop trigger if exists qaida_takhtis_set_updated_at on public.qaida_takhtis;
create trigger qaida_takhtis_set_updated_at
before update on public.qaida_takhtis
for each row
execute function public.set_updated_at();

drop trigger if exists qaida_lesson_items_set_updated_at on public.qaida_lesson_items;
create trigger qaida_lesson_items_set_updated_at
before update on public.qaida_lesson_items
for each row
execute function public.set_updated_at();

drop trigger if exists child_checklist_items_set_updated_at on public.child_checklist_items;
create trigger child_checklist_items_set_updated_at
before update on public.child_checklist_items
for each row
execute function public.set_updated_at();

drop trigger if exists study_session_checklists_set_updated_at on public.study_session_checklists;
create trigger study_session_checklists_set_updated_at
before update on public.study_session_checklists
for each row
execute function public.set_updated_at();

alter table public.qaida_takhtis enable row level security;
alter table public.qaida_lesson_items enable row level security;
alter table public.child_checklist_items enable row level security;
alter table public.study_session_checklists enable row level security;

drop policy if exists "Authenticated parents can read active Qaida takhtis" on public.qaida_takhtis;
create policy "Authenticated parents can read active Qaida takhtis"
on public.qaida_takhtis
for select
to authenticated
using (is_active = true);

drop policy if exists "Authenticated parents can read active Qaida lesson items" on public.qaida_lesson_items;
create policy "Authenticated parents can read active Qaida lesson items"
on public.qaida_lesson_items
for select
to authenticated
using (is_active = true);

drop policy if exists "Parents can read own child checklist items" on public.child_checklist_items;
create policy "Parents can read own child checklist items"
on public.child_checklist_items
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own child checklist items" on public.child_checklist_items;
create policy "Parents can insert own child checklist items"
on public.child_checklist_items
for insert
to authenticated
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can update own child checklist items" on public.child_checklist_items;
create policy "Parents can update own child checklist items"
on public.child_checklist_items
for update
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id)
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can delete own child checklist items" on public.child_checklist_items;
create policy "Parents can delete own child checklist items"
on public.child_checklist_items
for delete
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can read own session checklists" on public.study_session_checklists;
create policy "Parents can read own session checklists"
on public.study_session_checklists
for select
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can insert own session checklists" on public.study_session_checklists;
create policy "Parents can insert own session checklists"
on public.study_session_checklists
for insert
to authenticated
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can update own session checklists" on public.study_session_checklists;
create policy "Parents can update own session checklists"
on public.study_session_checklists
for update
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id)
with check ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

drop policy if exists "Parents can delete own session checklists" on public.study_session_checklists;
create policy "Parents can delete own session checklists"
on public.study_session_checklists
for delete
to authenticated
using ((select auth.uid()) is not null and (select auth.uid()) = parent_id);

grant usage on schema public to authenticated;
grant select on public.qaida_takhtis to authenticated;
grant select on public.qaida_lesson_items to authenticated;
grant select, insert, update, delete on public.child_checklist_items to authenticated;
grant select, insert, update, delete on public.study_session_checklists to authenticated;

insert into public.qaida_takhtis (takhti_number, title, description, sort_order, is_active)
values
  (1, 'Takhti 1 - Arabic letters', 'Recognize and read individual Arabic letters clearly.', 1, true),
  (2, 'Takhti 2 - Joined letters', 'Practice joined letter shapes and smooth reading.', 2, true),
  (3, 'Takhti 3 - Short vowels', 'Practice zabar, zer, and pesh sounds.', 3, true),
  (4, 'Takhti 4 - Tanween', 'Practice double vowel sounds with simple examples.', 4, true),
  (5, 'Takhti 5 - Sukoon', 'Practice still letters and short pauses.', 5, true),
  (6, 'Takhti 6 - Madd', 'Practice longer vowel stretches.', 6, true),
  (7, 'Takhti 7 - Leen', 'Practice soft sounds with leen letters.', 7, true),
  (8, 'Takhti 8 - Shaddah', 'Practice doubled letters with clear stress.', 8, true),
  (9, 'Takhti 9 - Revision words', 'Revise mixed reading patterns.', 9, true),
  (10, 'Takhti 10 - Fluency practice', 'Build steady reading with short exercises.', 10, true),
  (11, 'Takhti 11 - Mixed practice', 'Read mixed letter and vowel combinations.', 11, true),
  (12, 'Takhti 12 - Final revision', 'Review previous patterns before moving forward.', 12, true)
on conflict (takhti_number) do update
set
  title = excluded.title,
  description = excluded.description,
  sort_order = excluded.sort_order,
  is_active = excluded.is_active;

insert into public.qaida_lesson_items (
  takhti_number,
  item_order,
  item_type,
  arabic_text,
  transliteration,
  instruction,
  hint_text,
  is_active
)
values
  (1, 1, 'letters', 'ا ب ت ث', 'alif, baa, taa, thaa', 'Read each letter separately from right to left.', 'Keep the sound short and clear.', true),
  (1, 2, 'letters', 'ج ح خ د ذ', 'jeem, haa, khaa, daal, zaal', 'Point to each letter before reading it.', 'Do not rush between letters.', true),
  (1, 3, 'letters', 'ر ز س ش ص ض', 'raa, zaa, seen, sheen, saad, daad', 'Repeat the row two times with parent supervision.', 'Notice the difference between light and heavy sounds.', true),
  (2, 1, 'exercise', 'با تا ثا', 'baa, taa, thaa with alif', 'Read each joined shape slowly.', 'Look at how letters connect to alif.', true),
  (2, 2, 'exercise', 'جا حا خا', 'jeem, haa, khaa with alif', 'Read and compare the three similar shapes.', 'Focus on the dots and letter body.', true),
  (2, 3, 'revision', 'دا ذا را زا', 'daal, zaal, raa, zaa with alif', 'Revise the simple joined forms.', 'Keep each sound separate.', true),
  (3, 1, 'exercise', 'بَ بِ بُ', 'ba, bi, bu', 'Practice zabar, zer, and pesh on the same letter.', 'Short vowel signs change the sound quickly.', true),
  (3, 2, 'exercise', 'تَ تِ تُ', 'ta, ti, tu', 'Read the three vowel sounds clearly.', 'Keep the letter sound consistent.', true),
  (3, 3, 'exercise', 'جَ جِ جُ', 'ja, ji, ju', 'Repeat after the parent and then read alone.', 'Start slowly before increasing pace.', true),
  (4, 1, 'exercise', 'بً بٍ بٌ', 'ban, bin, bun', 'Practice double vowel sounds.', 'End the sound with a light noon sound.', true),
  (4, 2, 'exercise', 'تً تٍ تٌ', 'tan, tin, tun', 'Read each tanween form.', 'Keep the ending gentle and clear.', true),
  (4, 3, 'revision', 'جً جٍ جٌ', 'jan, jin, jun', 'Revise tanween with another letter.', 'Read slowly and avoid stretching too much.', true),
  (5, 1, 'exercise', 'اَبْ اَتْ اَثْ', 'ab, at, ath', 'Practice stopping on the letter with sukoon.', 'Do not add an extra vowel after the still letter.', true),
  (5, 2, 'exercise', 'اَجْ اَحْ اَخْ', 'aj, ah, akh', 'Read the still ending clearly.', 'Pause cleanly at the end.', true),
  (5, 3, 'revision', 'اَدْ اَذْ اَرْ', 'ad, az, ar', 'Revise sukoon examples.', 'Keep the first vowel short.', true),
  (6, 1, 'exercise', 'با بو بي', 'baa, boo, bee', 'Practice stretching the madd sound.', 'Stretch evenly without breaking the sound.', true),
  (6, 2, 'exercise', 'تا تو تي', 'taa, too, tee', 'Read each long vowel form.', 'Count a steady two-count stretch.', true),
  (6, 3, 'revision', 'جا جو جي', 'jaa, joo, jee', 'Revise long vowel examples.', 'Do not over-stretch beyond the target.', true),
  (7, 1, 'exercise', 'اَوْ اَيْ', 'aw, ay', 'Practice leen sounds softly.', 'Keep the sound smooth and gentle.', true),
  (7, 2, 'exercise', 'بَوْ بَيْ', 'baw, bay', 'Read each pair twice.', 'Avoid turning the sound into a long madd.', true),
  (7, 3, 'revision', 'تَوْ تَيْ', 'taw, tay', 'Revise leen with another letter.', 'Keep the ending light.', true),
  (8, 1, 'exercise', 'بَّ بِّ بُّ', 'bba, bbi, bbu', 'Practice doubled letters with shaddah.', 'Hold the letter briefly before the vowel.', true),
  (8, 2, 'exercise', 'تَّ تِّ تُّ', 'tta, tti, ttu', 'Read with clear stress.', 'Do not skip the doubled sound.', true),
  (8, 3, 'revision', 'جَّ جِّ جُّ', 'jja, jji, jju', 'Revise shaddah examples.', 'Keep the stress controlled.', true),
  (9, 1, 'words', 'بَابٌ', 'baabun', 'Read the complete word.', 'Use the long alif sound in the middle.', true),
  (9, 2, 'words', 'تِينٌ', 'teenun', 'Read the word and ending carefully.', 'Notice the long ya sound.', true),
  (9, 3, 'words', 'جُودٌ', 'joodun', 'Practice fluency with a short word.', 'Keep the long waw sound steady.', true),
  (10, 1, 'exercise', 'بَ تَ ثَ جَ', 'ba, ta, tha, ja', 'Read the row smoothly.', 'Keep a steady pace.', true),
  (10, 2, 'exercise', 'بِ تِ ثِ جِ', 'bi, ti, thi, ji', 'Read the row with zer.', 'Avoid mixing vowel sounds.', true),
  (10, 3, 'exercise', 'بُ تُ ثُ جُ', 'bu, tu, thu, ju', 'Read the row with pesh.', 'Keep every sound short.', true),
  (11, 1, 'revision', 'بَا بِ بُ بً', 'baa, bi, bu, ban', 'Review mixed signs on one letter.', 'Read each item separately.', true),
  (11, 2, 'revision', 'تَا تِ تُ تٌ', 'taa, ti, tu, tun', 'Review mixed signs on another letter.', 'Check the vowel sign before reading.', true),
  (11, 3, 'revision', 'جَا جِ جُ جٍ', 'jaa, ji, ju, jin', 'Complete the mixed practice row.', 'Slow reading is acceptable for accuracy.', true),
  (12, 1, 'revision', 'ا ب ت ث ج ح خ', 'alif, baa, taa, thaa, jeem, haa, khaa', 'Final letter recognition revision.', 'Point and read from right to left.', true),
  (12, 2, 'revision', 'بَ بِ بُ بً بٍ بٌ', 'ba, bi, bu, ban, bin, bun', 'Final vowel revision.', 'Keep short and double vowels distinct.', true),
  (12, 3, 'revision', 'بَا بُو بِي بَّ', 'baa, boo, bee, bba', 'Final mixed pattern revision.', 'Read slowly with parent supervision.', true)
on conflict (takhti_number, item_order) do update
set
  item_type = excluded.item_type,
  arabic_text = excluded.arabic_text,
  transliteration = excluded.transliteration,
  instruction = excluded.instruction,
  hint_text = excluded.hint_text,
  is_active = excluded.is_active;
