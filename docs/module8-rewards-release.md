# Module 8: rewards and routine-based streaks

## Deployment status

The user reports deploying the preceding reliable-learning SQL and assessment function. On September 5, 2026 a direct read-only database connection independently confirmed the practice catalog, secure completion RPC, and attempt-history view. It found 26 finalized Azure assessments, latest September 4. These older records do not verify a new app assessment after the preceding release. No credentials are stored in this repository.

Module 8 is now present on the hosted database: its definitions were independently verified and its migration history reconciled during the Learn/Practice navigation milestone. Before release, use the current app and an approved test learner to record one actual assessment, regenerate a started session and confirm it survives, and inspect its history. This live smoke test remains a release gate; local SQL tests are not proof of live audio behavior.

## Apply manually

1. Run **APPLY_MODULE8_REWARDS.sql** once in the existing AI.QARI project's SQL Editor. It is incremental and transactional; do not rerun APPLY_RELIABLE_LEARNING.sql.
2. The already supplied `assess-recitation/index.ts` and `assessment.ts` forward the database result object unchanged, including optional `new_reward`. No additional Edge Function change is required if that version is deployed. The parser still rejects unusable speech before database finalization.
3. Install the matching Flutter build and verify an unsuccessful real pronunciation assessment earns one effort star, another assessment that day earns none, and Takhti mastery earns five bonus stars.
4. Check Home and progress for learner isolation and lifetime reward totals. Reopening a saved result must show static earned status, not another award animation.

Manually applying SQL does not record Supabase CLI migration history. Reconcile version `20260905090341` before subsequent CLI deployment. Regenerate this bundle with `python tool/bundle_rewards_sql.py` only when changing an unapplied migration; use a new migration after deployment.

## Rules and implementation

- One effort star per learner per Asia/Karachi day, from the first finalized real assessment, including a pronunciation retry result. Demo, no-speech, failed uploads, and attendance edits earn nothing.
- Five bonus stars per learner per first newly verified Takhti mastery. Unique indexes prevent duplicate grants. First Step and Takhti badges derive from award events; Consistent Learner remains earned once best streak reaches five.
- Events are inserted by private triggers inside the existing finalization/completion transactions. Optional `new_reward` carries `{id, stars, kind}` only on the awarding response. Existing response fields remain valid. Recovery uses persisted totals without another grant receipt.
- `learner_rewards_summary(p_child_id)` returns lifetime stars, today’s effort flag, current/best streak, routine/today state, and badge evidence. Parents have read-only access to their own rows. There is no client-side award endpoint.
- Existing active routines are snapshotted at activation. Subsequent routine creation, weekday edits, pause, or deletion take effect for streaks tomorrow. Multiple edits today replace tomorrow’s snapshot; past/today snapshots are never rewritten.
- Planned weekdays with any real assessment increment the streak. Days off preserve it; off-day practice earns its effort star but does not increment the streak. Today stays pending until midnight. An expired unpracticed planned day resets current streak, while best streak and earned badges remain.
- Rescheduling does not change the recorded routine. With no active routine, show setup guidance; a newly configured routine can show “Routine starts tomorrow.”
- Awards begin at activation; no historical score/completion backfill or user-data reset is performed.

## Validation

September 5 local validation: 254 Flutter tests passed, including reward rendering at 360dp/430dp and 2x text, unsuccessful-pronunciation effort recognition, static recovery, and reduced motion. All 109 database assertions passed (44 rewards, 54 learning reliability, 11 admin/RLS). A separate two-connection concurrency test passed. Flutter analysis, database lint, both Edge Function checks, and two provider-parser tests passed. The Android debug APK built successfully; existing audio plugins emit a future Kotlin Gradle Plugin compatibility warning that does not block this build. The disposable local database is stopped with its data volume retained.

- `flutter analyze --no-pub` and `flutter test --no-pub`.
- Replay all migrations in a disposable local Supabase project; run `supabase/tests/module8_rewards.sql` along with the preceding reliability and admin/RLS tests. pgTAP output must contain no `not ok` assertions.
- `python tool/check_reward_concurrency.py` runs two actual simultaneous finalizers and checks two committed assessments but exactly one star/award receipt. It only accepts a localhost database. It needs the development-only psycopg client; this is not an app dependency.
- Run local database lint for `public,qari_private`, Edge Function checks/parser tests, and an Android build.
- Test UI at 360dp/430dp, normal/enlarged text, failed-pronunciation awards, recovery, and reduced motion.

## Next milestone

After rewards are validated end to end, build distinct Learn and Practice landing screens. Learn should show the curriculum position and contextual lesson access. Practice should start revision from supported items without activating the microphone on navigation. Promote existing history into Progress and then enable Home/Learn/Practice/Plan/Progress navigation together, preserving selected learner and tab state. Keep settings/account outside that bar. This next milestone is planned only, not implemented here.
