# Reliable learning and parent history release

This release changes the app/backend contract. The user reports that its SQL and assessment function are deployed. Read-only database checks on September 5 confirmed the catalog, completion RPC, and history view; a fresh live app assessment and regeneration smoke test remains unverified.

Validation on September 5, 2026: 244 Flutter tests, 54 reliable-learning database assertions plus 11 existing admin/RLS assertions, and two provider parser tests passed. Flutter analysis, database lint (public and qari_private), and diff whitespace checks were clean. The Android debug APK built successfully. History layout was inspected at 360dp and 430dp. The local database was stopped with its validation volume retained. Existing audio plugins emitted a future Kotlin Gradle Plugin compatibility warning; the current build succeeded.

## Local verification

- `flutter analyze --no-pub`
- `flutter test --no-pub`
- `npx --yes deno check supabase/functions/assess-recitation/index.ts`
- `npx --yes deno test supabase/functions/assess-recitation/assessment_test.ts`
- Replay the complete migration chain in a disposable **local** Supabase project. Run `supabase/tests/reliable_learning.sql` and `supabase/tests/admin_monitoring_security.sql` through pgTAP/psql with `ON_ERROR_STOP=1`. Both scripts roll back their fixture data. A failed pgTAP assertion prints `not ok`; check this as well as the process exit status.

The validation database used during development is isolated under `%TEMP%/ai-qari-validation-20260905`, with container name `supabase_db_ai-qari-validation-20260905`. Never substitute the linked hosted project when resetting this database.

The generated catalog migration is checked against every Dart item by the test suite. To regenerate it after an intentionally reviewed curriculum identity change, set `CATALOG_SQL` to the intended SQL output path and run `flutter test --no-pub tool/export_practice_catalog_test.dart`. For a deployed catalog, create a new migration instead of rewriting an applied migration.

## Approved rollout order

1. Confirm the hosted project ID and take a provider-supported backup before applying database changes. Inspect existing unfinished sessions, ambiguous Takhti 8 IDs, and legacy mastery counts. No historical rows should be deleted or assigned invented evidence.
2. Use a maintenance/update window: old app versions call the client-score completion RPC, which this release disables. Do not leave an old app accepting practice submissions against the new backend.
3. Apply the three September 5 migrations in order: learning foundation, generated catalog, forecast/history. Deploy `assess-recitation` with its adjacent `assessment.ts` module. Keep existing Azure credentials and JWT verification configuration.
4. Release the matching app. Verify with an approved test learner: create a routine, complete a real assessment, retry after a lost response, regenerate an active plan, reopen a result, and open View progress. Demo-only activity must not advance mastery.
5. Check attempt failures, long-running processing leases, duplicate processing, completion errors, and history totals. Confirm each new mastered item has a saved real result and each family can only read its own history.

If verification fails, pause practice writes and investigate. Do not re-enable the old score-trusting RPC as a rollback shortcut. Keep recordings/history and use a forward repair or restore only through an explicitly approved recovery operation.

## Contract changes

- `start_lesson_session(p_plan_id)` returns the actual resumed/new session. Fetch its plan row and use that resolved plan throughout preparation, content, and recording.
- `prepare_recitation(p_attempt_id, p_plan_id, p_item_id)` derives canonical text, ownership, storage path, and threshold. Reuse the same UUID for the same recording.
- `mark_recitation_uploaded(p_attempt_id)` accepts a stored recording owned by the current parent.
- `assess-recitation` accepts `attempt_id`; repeated calls return a saved result or HTTP 202 while processing. HTTP 422 with `unusable_speech` requests a new recording. An interrupted request remains retryable.
- `claim_recitation` and `finalize_recitation` are service-role only. Claims last two minutes; provider evaluation times out after 45 seconds. Lease tokens prevent a stale worker from overwriting a newer claim. The external provider may still charge for work completed before a response was lost.
- `complete_lesson_item(p_session_id, p_item_id, p_result_id)` validates evidence and commits progress atomically. The old client-score RPC and direct client progress writes are revoked.
- `save_study_routine` saves routine/forecast atomically. `replace_future_study_plan` retains its old wire signature, but ignores supplied assignments and derives its forecast from the server catalog.
- History uses invoker-rights views, bounded 20-row pages, and server aggregate RPCs without raw provider payloads. Calendar-day aggregates use Asia/Karachi.

## Legacy and content handling

Existing learner placement, attempts, sessions, and completions remain stored. Legacy timing is not invented. Legacy mastery remains distinguishable from newly evidenced mastery. Previously unsupported current items may need reassessment, and this is explained in the lesson preparation UI.

Takhti 8 had 30 colliding internal IDs. Only the conflicting later entries are now named `t8_part2_item_001` through `t8_part2_item_030`; the earlier page retains `t8_p2_item_001` through `t8_p2_item_030`. No Arabic words, diacritics, order, or styling changed. Do not backfill ambiguous legacy attempt/progress IDs automatically.

Live Azure pronunciation quality and the correctness of every printed Takhti word are not certified by the automated tests. The optional word-correction work remains excluded.
