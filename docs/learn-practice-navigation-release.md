# Learn, Practice, and five-destination navigation

## Deployment evidence

The database migration `20260905094833_learn_revision_navigation.sql` was applied directly to the authorized AI.QARI hosted database. The four previous manually applied migration versions were reconciled with Supabase CLI only after matching their deployed definitions, policies, constraints, grants, indexes, and all 922 catalog items. Differences in function text were line endings. The hosted `children.preferred_language` column/constraint were preserved.

Evidence files:
- `evidence/navigation-schema-parity.json`: pre-deployment parity of 28 functions and the prior schema/catalog.
- `evidence/navigation-deployment.json`: applied migration version, reconciled versions, target, and SQL checksum.
- `evidence/navigation-deployment-parity.json`: post-deployment match including 29 functions and the revision view.
- `evidence/navigation-live-smoke.json`: live SQL contract checks using isolated synthetic test rows, rolled back completely.

The live test verified curriculum reads, no browse-created attempts, eligible revision context, revision rejection by the completion RPC, queue preservation, started-session preservation during regeneration, revision history labels, reward limits, parent isolation, and migration history. It did **not** capture audio or call Azure Speech. A genuine microphone assessment in the matching app remains a release gate. Synthetic SQL fixtures must not be represented as real recitation validation.

No Edge Function code change was required: the existing function reads attempts created by the database and forwards finalization results. The Flutter client now supplies the recording purpose to `prepare_recitation`. Old three-argument callers remain supported by the default argument; revisiting mastered items is safely classified as revision.

## App behavior

The shell owns Home, Learn, Practice, Plan, and Progress. Practice is the prominent center destination. Settings/account/sign-out live behind the shell account button. One selected learner drives every destination. Visited tabs are retained per learner, and preview/lesson page positions are scoped by learner and cleared on sign-out. Contextual recording/checklist screens remain full-screen.

Learn displays the full catalog and verified progress. Earlier initial placement is not presented as mastery. Preview renders the existing page content/colors and reference playback without starting a lesson, creating checklist records, or requesting the microphone. Reference playback is created only when a card is tapped and stops on page change/disposal.

Practice lists unique verified mastered items in curriculum order with Takhti filtering and bounded pagination. Starting revision revalidates the original plan/session context and opens a fresh visit. It never restores the original passing result as a completed revision. Same-recording retries keep the attempt ID. Revision can be finished after feedback, including a pronunciation retry result, and cannot call the lesson-advancement path. Daily effort stars still follow Module 8 rules.

Home and Learn share the server-resolved Start/Resume action. A missing routine opens Plan; an expired forecast is refreshed only on explicit action. Completed curriculum is presented as completed. Plan and Progress shortcuts select the existing shell rather than pushing duplicate shells. Progress embeds existing history and lifetime rewards without a second app bar.

## Database interfaces

- `learner_curriculum_summary(p_child_id)` is read-only and parent-scoped.
- `learner_revision_items` is an invoker-rights view selecting one eligible original context per mastered item. Inactive learners and unverifiable/obsolete contexts are excluded.
- `recitation_attempts.practice_purpose` defaults existing records to `lesson`; new values are `lesson` or `revision`.
- `prepare_recitation(..., p_purpose default 'lesson')` validates eligibility, preserves existing attempt identity/purpose on retry, and rejects unavailable contexts.
- `complete_lesson_item` accepts only lesson-purpose evidence. A passing revision result cannot advance items or Takhtis.
- Attempt history includes purpose, and dashboard summary includes verified final-curriculum completion.

## Reproduction and fallback

September 5 validation: Flutter analysis is clean; all 270 Flutter tests passed. All 128 local database assertions passed (navigation/revision, reliability, rewards, admin/RLS), as did local database lint, the two-connection reward concurrency check, both Edge Function checks, and two provider-parser tests. All 11 live transactional checks passed and rolled back their synthetic rows. Preview and five-destination layouts were inspected at phone widths, enlarged text, and a wide-screen rail. The configured Android debug APK built successfully using the existing public `.env` configuration. The supplied database password was not found in project sources or documentation. The disposable local database was stopped with its validation volume retained.

Run Flutter analysis/tests, local migration replay, the navigation/reliability/rewards/admin SQL suites, database lint, existing provider parser tests, and an Android build. The project `.env` contains the existing public app configuration; use `flutter build apk --debug --no-pub --dart-define-from-file=.env` for a configured test APK. Never add database credentials or service-role keys to that file or the app.

`tool/check_learning_schema_parity.py`, `tool/deploy_navigation_schema.py`, and `tool/verify_navigation_live.py` accept credentials only through a temporary environment variable. Their reports contain no credentials. The deploy script refuses a changed or unexpected target. It is not intended to be rerun after successful deployment.

`APPLY_LEARN_REVISION_NAVIGATION.sql` is a fallback export for a target where this migration has not been applied. **Do not paste it into the already updated hosted project.** Future authorized migrations should be applied directly when access permits, with migration files and deployment evidence retained.

## Remaining release gate

Install the configured APK, record a genuine new lesson item, confirm saved feedback/history/rewards, and then revise the mastered item. This checks device microphone capture and the deployed speech function together. All SQL-only and widget checks remain explicitly separate from that live audio gate.

## Voice lantern and courtyard continuity — 29 October 2026

The recording control now uses a native emerald-and-gold lantern driven by real
PCM input energy, batched every 50 ms. Recording bytes and limits are unchanged.
Silence/strong input, split samples, reset/disposal and native failure cleanup
have regression coverage. The lantern keeps its microphone symbol, touch hold,
keyboard and accessible actions; reduced motion shows a still recording state.

A child-scoped numbered Takhti sign carries from the Learn bush through
preparation, the overview and focused practice. Child lesson routes retain native
Back and typed outcomes, with zero-duration reduced-motion transitions. Learn's
new courtyard reconstructs seedlings, flowers, lanterns, fountain and arch from
existing saved mastery; previews, starting level and developer access do not grow it.

The [v10049 universal APK](../output/apk/2026-10-29__AI-QARI__v10049__universal__courtyard-lantern-journey.apk)
uses `lib/main.dart`, production logging and the same signing certificate as
v10048. Package verification covers all three ABIs, 16 KiB alignment, 780 runtime
assets, 642 Qaida recordings, 189 unchanged source-file hashes, the journey and
courtyard code in every ABI, and exclusion of the native preview fixture. SHA-256:
`daf6e6f7b76557c47f6b777cf710ed1b20f87febfe68b49ea814975484acb1f3`.
Verification JSON is beside the APK.

All 912 Flutter tests pass and analysis is clean. An isolated Android API 36
fixture exercised courtyard → preparation → overview → focused practice, a
synthetic recording gesture, and phone/tablet/large-text layouts. Evidence is
under `build/wow-review/`; the fixture uses sample progress and synthetic input,
not production family data or an assessment provider. Emulator settings were
restored and the emulator stopped. The release APK was not installed on a phone;
physical microphone feel, TalkBack and release-device frame timing remain unverified.

## Achievements and worker availability — 29 October 2026

The courtyard now lives in the child navigation's Achievements destination,
alongside the existing streak, stars and milestones. Learn retains its Takhti
road. Internal `stars` destination and scroll identifiers are preserved. The
larger courtyard reads saved mastery for the selected child, refreshes when
saved progress changes or the page becomes visible, and offers retry on loading
failure. Its title remains one readable line at 320 dp with 2× text.

The failed Taa attempt spent 112 seconds in assessment while Modal had queued
L4 requests and no running worker. The user approved L4 → A10 fallback with
minimum/buffer zero, maximum four and a 300-second idle window. A clean restart
replaced the stalled deployment; its current regional URL is configured in the
shared Supabase secret. The gateway setup script now requires the deployed URL
rather than silently using the old hardcoded address. Both Edge Functions match
their source, retain JWT authentication, and reject anonymous requests. Current
versions are assessment 22 and diagnostic gateway 10.

The live A10 worker loaded both pinned models in 13.3 seconds. A supplied Taa
reference completed paired inference in 2.97 seconds, and the actual shared
scoring/parser path completed. After the worker naturally scaled to zero, a
second cold start reached both-model readiness in 14.95 seconds. These are
availability/contract checks: the reference produced uncertain recognition, so
they do not establish pronunciation accuracy. Family learning records were not
written by these checks. Runtime and configuration evidence is in
[gpu-fallback-runtime-20261029.json](evidence/gpu-fallback-runtime-20261029.json).

The [v10050 universal APK](../output/apk/2026-10-29__AI-QARI__v10050__universal__achievements.apk)
uses the production entry point and the same signing certificate as v10049.
All three ABIs, 16 KiB alignment, 780 runtime assets, 642 Qaida recordings and
189 frozen source files passed verification. SHA-256:
`09085476862bfd8d77d464d0dc40bad538213a87cf404104d82dddb425a8db76`.

Validation passed: 921 full-suite Flutter tests, ten final Achievements tests,
125 worker tests, clean analysis, and PowerShell endpoint validation. An
isolated Android API 36 fixture confirmed clean Learn, Achievements navigation
and 2× text with sample data. Phone/tablet/landscape widget captures were also
reviewed. Emulator settings were restored and it was stopped. Physical-phone
microphone capture and model calibration remain separate checks.
