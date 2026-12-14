# Permanent learner deletion

The profile editor now offers **Delete learner** and an explicit irreversible
confirmation. Previously, removal only set `children.is_active = false`.

`FamilyService.deleteChild` calls the authenticated `delete-learner` Edge
Function. The server validates the access token with `auth.getUser`, verifies
the exact child and parent IDs, removes the entire private
`recitation-recordings/<parent>/<child>/` prefix through the Storage API
(including nested folders, pagination, and orphaned uploads), then deletes the
child row. Existing `ON DELETE CASCADE` foreign keys remove this learner's
routine, study plan, checklists, sessions, attempts, assessment results, item
progress, Takhti completions, reward events, and reward routine history.
Other learners and the parent account remain intact. No schema migration is
required by this change.

A read-only hosted audit on 7 October 2026 confirmed that all 13 foreign keys
referencing `public.children` use `ON DELETE CASCADE`, including reward history,
assessment results, routines, plans, sessions, checklists and progress.
Following the user’s approval on 7 October 2026, `delete-learner` was deployed
as version 1 with JWT verification enabled. Hosted integration passed using
an isolated temporary family. Every one of the 13 tables held a synthetic row
before deletion and zero rows afterward. Nested and orphan recordings became
unavailable at the Storage origin; the sibling, sibling recording, and parent
account remained intact. Both temporary accounts were removed, and a separate
read-only Auth audit confirmed zero QA accounts remain.

Evidence: [hosted smoke results](evidence/learner-deletion-hosted-smoke.json).
The reproducible check is `scripts/smoke_learner_deletion.ts`; its privileged
credentials are supplied only through process environment variables and are
never included in the app or evidence. Scores in this test were explicitly
synthetic fixtures, not pronunciation accuracy measurements.

The app updates its learner list only after the endpoint confirms the deleted
ID. It clears that learner's summary and selection, selects the remaining
sibling if applicable, and handles deletion of the last learner.

## Deployment and verification

The deployed endpoint can be updated with:

```powershell
npx --yes supabase functions deploy delete-learner --project-ref gfqzpfcxjkvfubaauzvx --use-api
```

Deployment and destructive integration testing were approved by the user’s
Continue response to the explicit approval request. Only newly created QA
learners and accounts were deleted during this test.

Future destructive integration runs should use the same isolated temporary
family approach and require authorization. Existing families must never be
used as fixtures.

## Failure and concurrency limits

Storage deletion and Postgres deletion cannot share a transaction. If storage
cleanup fails, the child and database records remain available for a retry;
some recordings may already have been removed. If database deletion fails
after successful cleanup, retrying removes the retained profile and records.
Success is never returned on either failure. A lost success response can show
an error until the dashboard refreshes; an absent child is not reported as an
owned successful deletion by the endpoint.

Do not record or upload from another device during deletion. An upload already
in flight can race the final cleanup. If concurrent deletion/recording becomes
a supported workflow, add a durable deletion job and an upload exclusion state
with server-side storage policy enforcement and retryable final cleanup.

## Local checks

```powershell
node --test --test-isolation=none supabase/functions/delete-learner/handler.test.ts supabase/functions/delete-learner/storage_cleanup.test.ts
npx --yes deno check supabase/functions/delete-learner/index.ts
flutter test test/learner_deletion_and_streak_test.dart
```

Handler and cleanup checks cover ownership, authentication, invalid requests,
cleanup/database errors, ordering, nested directories, more than one page,
and isolation from siblings. Flutter checks cover failure preservation,
selection/summary cleanup, last-learner removal, dated reward activity, and
responsive streak layouts. Hosted integration is verified as described above.
The first run saw a previously fetched recording response survive briefly
after metadata deletion; its precise cause was not isolated. The passing run
checked both ordinary and fresh origin requests and confirmed both recordings
were unavailable. Supabase documents possible cache invalidation delays in
[Smart CDN](https://supabase.com/docs/guides/storage/cdn/smart-cdn).


## Matching Android build

The updated app is `output/apk/AI-QARI-learner-delete-game-ui-arm64-2026-10-07.apk`.
Its actual Android version code is **4005**, above the previous delivered 2004;
Flutter's split-ABI build adds the ARM64 offset to build number 2005. It uses
the same package and signing certificate as the previous delivery. ARM64-only
contents, signature, 16 KiB alignment, archive integrity and private-credential
scan passed. The release includes the production app, rather than the
sample-data screenshot harness, with review mode disabled.
Evidence: [APK verification](evidence/learner-delete-apk-verification.json).
Physical-device installation was not performed.
