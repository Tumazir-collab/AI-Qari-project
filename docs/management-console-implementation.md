# Management console implementation and release gate

Development implementation spans the Flutter repository (database, functions, app,
pronunciation service) and the sibling `ai-qari-admin-panel` repository (Next.js).
The cloud foundation and Android development build are deployed. On 2026-10-17,
the user authorized enabling management editing after verification while keeping
reference matching disabled. Management writes are now enabled; both the matching
release flag and published policy remain false, with no active reference rules.
Password-recovery delivery was explicitly skipped by the user. iOS release and
multi-device behavior are not certified by the Android checks below.

## Implemented development workflows

| Area | Implementation |
| --- | --- |
| Permissions and audit | Server-owned roles, active session/account checks, optimistic revisions, idempotent requests, atomic audit events, last-Owner protection |
| Reviews and progress | Private five-minute playback, append-only decisions, original model evidence, human precedence, single-credit completion, explicit Owner corrections and compensating reward entries |
| App synchronization | Effective results in recovery/history/summaries, safe resume refresh, reviewed feedback, parent-name refresh, consent controls, hash-verified pinned catalog and teacher-asset cache |
| People and planning | Learner creation/edit/archive, Auth-backed parent names/recovery, suspension, 90-day routine preview/commit, protected started work, lesson rescheduling |
| Curriculum and policy | Immutable releases, draft editing, service hash acknowledgement before publication, pinned targets/policies, supported defaults, missing-audio states |
| Operations and reporting | Service probe/retry, bounded CSV, shared screen/export filters, private labelled dataset packages, audited withdrawal exports, tracked cleanup with leases |
| References | Separate proposal/review/evaluation/activation, target/model-specific phonetic patterns, evidence thresholds, withdrawal disablement, exact rule provenance |
| Audio similarity | Offline frozen-feature comparison script; shadow evidence only, no learner-result changes or fine-tuning |

Existing accounts default to Viewer. The designated Owner supplied in the chat is
recorded only in the ignored local handoff file; no personal email is embedded in
a migration. The development database contains only named DEMO fixtures.

## Verification recorded on 2026-10-17

- Final reward-refresh regression: 33 targeted tests pass; fresh grants survive effective-result refresh and are absent on saved-result recovery.
- Full working-copy Flutter suite: 604 passed; the isolated management-only staged tree passes 598 tests. Analysis is clean in both trees. The different counts reflect excluded pre-existing curriculum work.
- SQL: 12 console migrations apply in a rolled-back transaction; 73 authorization, review, progress, consent, publication and correction assertions pass.
- Edge Functions: 37 tests pass; affected entry points type-check.
- Pronunciation: 104 working-copy tests and 103 isolated management-only tests pass across policy, HTTP, comparison, target-version, hosted-retention and shadow distance. Tests ran with the existing pinned transcript dependency in a disposable test directory. These are software tests, not pronunciation-accuracy evidence.
- Admin: 33 tests pass, lint clean, production build passes.
- Real local Edge calls: private playback, unauthorized rejection, dataset archive/manifest, immediate withdrawal denial, hosted-artifact cleanup, bounded CSV.
- Two simultaneous review requests: one succeeds, the other returns SQL conflict `40001`; one credit remains and rewards do not increase.
- Authenticated browser: review acceptance, persisted review defaults, routine preview/commit, stale preview recovery, desktop/mobile layouts. Independent design review cleared its six findings.
- Bundled import dry-run: 782 current working-copy targets, 642 teacher examples, 140 genuine missing examples. No upload or publication performed.

Ignored local evidence is under `tmp/management-validation/`. It contains synthetic
accounts, screenshots and logs and is not release content. The working copy also
contains pre-existing audio/catalog/noise work; scoped management commits must not
silently absorb it. Reconcile those prerequisite changes before a combined release.

## Repeatable local checks

Start a fresh disposable Supabase stack whose project ID is `management-validation`.
Do not run this workflow against a linked cloud project. `tool/validate_management_console.py`
has no remote database option. It snapshots the fresh local baseline into
`console_tests`, applies prerequisite migrations once, and rolls back all console
migrations and assertions after each run. Docker access is required.

```powershell
python tool/validate_management_console.py
flutter test
flutter analyze
npm.cmd exec --package=deno -- deno test --allow-all supabase/functions/admin-operation supabase/functions/assess-recitation supabase/functions/delete-learner
# From services/pronunciation, with requirements installed:
python -m unittest test_evaluator test_catalog test_shadow_compare test_comparison test_hosted_server
# From the sibling admin repository:
npm.cmd test
npm.cmd run lint
npm.cmd run build
```

## Staging setup and promotion order

1. Confirm the actual staging project, schema drift and repository commits. Apply the authoritative app migrations. Both release flags default off.
2. Run `supabase/operations/bootstrap_console_owner.sql` with the user-designated existing account using trusted SQL. Confirm role/session enforcement with direct requests before enabling staging writes.
3. Deploy `admin-operation`, `audio-cleanup`, `assess-recitation`, `delete-learner` and `model-pronunciation`, plus the versioned pronunciation service. Keep service credentials only in server secrets.
4. Configure Vault secrets `console_supabase_url` and `console_service_role_key`, then run `supabase/operations/schedule_audio_cleanup.sql`. Verify cron dispatch, worker execution, failed-job retry and expired-export deletion. Never copy Vault values into source or logs.
5. Point the admin preview and Flutter staging build at the same staging backend. Enable management writes in staging through trusted SQL. Keep matching disabled.
6. Import teacher assets into an unpublished catalog draft, preserving missing recordings. Set `QARI_CONSOLE_CATALOG` to a local path and run `flutter test tool/export_console_catalog_test.dart`. Run `python tool/import_console_catalog.py <path>` first without `--apply`; the apply mode uses an authenticated Owner token, uploads verified teaching audio and creates a draft. Reconcile database/app targets before import. Verify pronunciation-service support in the console, preview, then publish only in staging.
7. Complete the device, browser, service and evaluation gates below. Generate the release manifest from exact commits, migration hashes, service/catalog/policy versions and signed evaluation evidence.
8. Deploy additive backend/services first, supported Flutter second, and admin/Vercel last. Promote the combined release only after authenticated smoke tests. Enable matching only with an active validated rule and published matching policy.

## Gates that remain open

- **Reference data not collected:** the user confirmed there are no consented, teacher-labelled evaluation recordings yet. At least one useful rule must pass 50 correct/100 incorrect held-out examples from at least 10 speakers, zero false approvals, at least 80% correct-variant acceptance, teacher verification and Owner sign-off. All rules remain inactive. Synthetic fixtures cannot satisfy this gate.
- Android debug APK builds with the approved reminder dependencies. Scheduling tests cover Karachi midnight, paused/completed plans, rescheduling, and the 60-reminder limit.
- **Android verified:** build 10030 was installed on the connected physical phone. A synthetic DEMO attempt was reviewed through the Owner RPC; the parent API and app reflected acceptance and continuation. Repeated submission retained one review/credit and zero reward events. USB checks confirmed Baa/2-of-30 remained across offline/resume/reconnect, the stale-data notice appeared and cleared, and a background reminder was posted about 52 seconds after its scheduled time. Multi-device and iOS checks remain separate release work.
- **Reminders:** Android/iOS scheduled notifications are implemented with explicit opt-in, Karachi time, at most 60 upcoming reminders, reboot support on Android, and cancellation on sign-out or successful plan refresh. Admin changes reach a device when it synchronizes; offline devices may retain old reminders until reconnect. Android physical delivery is verified. iOS compilation remains unverified on this Windows host.
- **Cloud foundation deployed (2026-10-17, explicitly approved):** the user manually deployed the themed frontend at `https://ai-qari-admin-panel.vercel.app`. All 12 management migrations and the designated existing Owner bootstrap were rehearsed with rollback, then committed atomically to the existing development Supabase project. Authenticated Owner sign-in and the overview/review queue work. Authorized private playback loaded an existing 1.72-second recording without media errors; review/retry controls were initially disabled until the release checks completed. Management writes were subsequently enabled after the checks below; reference matching remains disabled.
- **Functions deployed:** `admin-operation` v1, `audio-cleanup` v2, `assess-recitation` v19, `delete-learner` v4 and `model-pronunciation` v7; JWT verification remains enabled. Direct anonymous console/function calls return 401/403. Recording, teacher and export buckets remain private.
- **Pronunciation compatibility deployed (explicitly approved):** `catalog-model-comparison-v10`, Modal tag `management-console-v10`, retains no worker recordings. Preserved the already deployed 782 targets, current OpenRouter noise provider, model revisions and GPU limits. The deployment includes the existing uncommitted curriculum/provider prerequisites; its service-source hashes are recorded in the ignored release manifest. The exact database catalog hash verifies, and a bundled teacher example normalized to 16 kHz returns matching target/catalog/policy versions without creating learner progress.
- **Packaging regression fixed:** include `catalog.py` in the Modal image. A dependency-closure test checks bundled service imports; six focused catalog/hosting tests pass.
- **Cleanup verified:** Vault-backed minutely dispatch and worker execution return HTTP 200. A synthetic failed job was retried and its test export removed. The worker now authorizes the caller through the service-role-only claim RPC rather than comparing token strings; anonymous and authenticated-parent requests remain denied. Three regression tests cover authorization and failed-deletion retry.
- **Catalog published:** 782 targets, 642 private teacher examples and 140 genuine missing examples. Three pre-existing Takhti 2 discrepancies (including corrupted Arabic) were reconciled by `20261017122912_reconcile_takhti_two_catalog.sql`. The new immutable release passed exact service-hash verification, browser preview, and ordinary-parent asset/hash checks; historical releases and attempts remain pinned.
- **Routine verified:** DEMO preview/commit, duplicate submission, stale-preview rejection and protected-progress preservation passed against the cloud backend. Android scheduled and delivered the synchronized reminder.
- **Recovery:** function redirect and Auth allow-list now include the existing `aiqari://reset-password` deep link. Email delivery/password change was skipped at the user's request.
- **Activation:** Owner-audited management editing is enabled. A real browser routine save succeeded; the DEMO routine was paused after verification, and USB inspection confirmed its 17:44 reminders were removed while other scheduled reminders remained. Matching is false in both release configuration and the active policy; active reference count is zero. Synthetic demonstration evidence is not eligible validation data.
- **Dataset/artifact retention:** download authorization is immediate; hosted artifact deletion is asynchronous and depends on the configured worker. Already downloaded packages cannot be recalled; use the withdrawal manifest.
- **Release breadth:** the local tests exercise the core contracts, not every device/network/catalog rollback scenario in the acceptance matrix. Complete the remaining matrix in staging before promotion.

## Recording evidence integrity, 29 October 2026

The `20261029120524_recording_integrity.sql` migration restricts parent uploads to their prepared pending attempts and prevents overwriting or directly deleting recordings. Approved service-role learner deletion and cleanup remain available. The app already uses create-only uploads and handles a lost-response duplicate without replacing the original bytes. No direct client deletion is needed for that retry path; denying it also prevents deletion from racing a submitted assessment.

The assessment worker now seals a SHA-256 digest of its downloaded WAV under the current processing lease before inference. A changed recording cannot be retried under that evidence. Saved model payloads and new teacher reviews carry the same digest. Admin playback verifies the current download before signing its URL; dataset preparation excludes unverified history and export verifies the downloaded bytes and finalized manifest against the assessed/reviewed digest.

Historical results, credits, and original reviews are preserved. There is deliberately no digest backfill: today's bytes cannot prove what a past model or reviewer heard. Hashless legacy recordings cannot receive a new correct/incorrect review, trusted admin playback, or dataset export; collect a fresh recording instead. Existing progress and parent-visible history are not removed. A `cannot_judge` review remains possible without verified audio.

Reference nomination, promotion, held-out evaluation, and new reference matches also require matching sealed attempt/model/review digests. Unverified historical examples cannot count toward calibration. Existing rules and earned matches are retained; an unverified old rule cannot grant a new match, and owners may still disable it.

Apply the migration before releasing the changed `assess-recitation` and `admin-operation` functions. Deploy these changes together during a controlled release: the database rejects new unsealed results from an old worker, leaving them retryable rather than silently accepting unverifiable evidence.

Both P1 migrations were rehearsed with rollback, then committed to the existing Supabase project on 29 October 2026. Updated functions are `assess-recitation` v21, `model-pronunciation` v9 and `admin-operation` v3; all are active with JWT verification enabled. Downloaded hosted source matches all eleven local dependency files. Live checks verified the recording policies, evidence triggers, service-only seal/completion privileges, budget RLS and scheduled cleanup. Anonymous requests return 401 for each function. Learning/history/reward counts are unchanged and no new security advisories were introduced. Real authenticated audio, quota-exhaustion and device interaction trials remain unperformed. Local deployment evidence is under `build/p1-deployment-20261029/report.json`.

Local checks: `node tool/test_recording_integrity.mjs`, the recording-integrity and assessment-runner Deno tests, and the management/learning SQL fixture replays. The focused SQL harness uses the existing PGlite installation and never opens a hosted database. Real Storage API behavior and staging review/export flows still require release verification.

Applied follow-up, 29 October 2026: `20261029124842_session_checklist_safety` supplies
the owned, active-session-checked `lesson_checklist_items` RPC. It locks the learner
row before first-use seeding and inserts the five defaults only when no checklist
rows exist. Custom labels, inactive rows and existing intentional duplicates are
preserved; all-inactive checklists are not silently reseeded. The updated app
uses this RPC instead of a client read-then-insert sequence. The migration and
the bounded Tasbih migration were applied before building Android v10048. Hosted
session policies, function permissions and migration contents were verified;
learning, Explore and checklist counts are unchanged. Existing duplicate rows
were not automatically removed. See `build/p2-release-20261029/schema-report.json`.

## Rollback

Disable `qari_private.console_release.writes_enabled` and `matching_enabled` through
trusted SQL. Disable reference rules and restore compatible application versions or
previous published catalog/policy pointers. Retain audit, review, learning-credit,
correction and reward history. Do not reset learning data. Keep cleanup running.
