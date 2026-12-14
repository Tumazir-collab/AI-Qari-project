# Assessment interrupted diagnostic

The screenshot's Check result action selects `_recoverLatest` in FocusedPracticeScreen. That method automatically tries recovery on entry, reading the most recent matching lesson attempt via LessonAssessmentService.recoverLatest and invoking assess-recitation as needed. This can surface an unfinished prior recording before the learner records again.

LessonAssessmentService._assess maps FunctionException and other request/response failures to Assessment interrupted when no saved assessed result can be recovered. The server uses a generic assessment_interrupted error for provider/timeout/finalization failures and logs attemptId/unusable, without the exception detail. The banner is not an assessed pronunciation result.

The screenshot alone does not distinguish expired authentication, missing/unavailable recording, provider HTTP failure, timeout, finalization/RPC failure or network interruption. Missing Azure configuration follows a demo fallback in the checked source and cannot be asserted as the cause of this banner. Current hosted causes remain unverified: no management log connector/token was available and the local DATABASE_URL audit value is empty. No user recording was replayed and no remote records were written.

Check result retries the same saved attempt/recovery path. Existing retry/recovery tests are included in the Flutter suite. No backend fix is claimed and assessment source was not changed during this diagnostic/branding request.


## Approved diagnostic deployment, 7 October 2026

The user approved publishing the prepared logging patch. assess-recitation version 10 is ACTIVE with JWT verification retained. Downloaded live source matches the validated local source. TypeScript checking and both existing provider-response tests pass; an unauthenticated request returns HTTP 401.

Failures now log only the attempt identifier, unusable flag, bounded failure stage, extracted Azure HTTP status and validated SQLSTATE code. Audio, transcripts, raw provider payloads, credentials and unrestricted exception messages are excluded. Public responses, database writes, retry and reward logic were not changed by this patch. No existing recording was replayed. A fresh user recording and access to the runtime log view remain necessary to identify the underlying failure. Deployment evidence: assessment-diagnostic-deployment-2026-10-07.json.


## Page-entry regression correction

The user clarified that no recording was made: opening practice itself showed the error. initState automatically called recoverLatest, which could invoke assess-recitation again for an older failed/uploaded/submitted attempt. The startup catch then displayed that retry failure as a current assessment error.

Page entry now passes retryIncomplete=false. That path only reads a completed saved result and returns null for pending, uploaded, submitted and failed attempts; it does not call upload/assessment RPCs or the Edge Function. Automatic lookup failures remain silent in the page UI. Explicit recovery retains its existing retry behaviour, and completed result/reward restoration remains supported.

Validation: analyzer clean; 68 affected tests passed. New tests assert GET-only page-entry restoration for all unfinished statuses, restoration of a completed saved result without function invocation, and no stale error banner before recording. This frontend fix requires an updated app build/restart. The deployed server diagnostics remain available for an actual explicit assessment failure.

## Foreground result recovery, 19 October 2026

The user reports that every new recording shows an interrupted error, then locking and unlocking the phone reveals the result. The matching app defect is in `LessonAssessmentService._assess`: after an unavailable or incomplete function response, it read the saved result only once. If processing had not finished, it reported an error and stopped checking. Resuming the app performed another read in `FocusedPracticeScreen`, explaining how a result could subsequently appear. A local HTTP regression test reproduced all three affected paths before the fix: lost response (HTTP 504), already processing (HTTP 202), and missing result (HTTP 200).

Submission now keeps checking the same attempt every two seconds, for at most 60 checks, while the existing assessing state remains visible. Checks only read the owned attempt and its authoritative effective result; they do not upload again, invoke assessment again, count another attempt, or synthesize a score. Known failed/unusable attempts and expired processing leases stop recovery promptly. Temporary lookup failures also remain within the bounded recovery window. Page-entry history restoration and explicit retry policy are unchanged. Missing HTTP responses log only the status or exception type.

Regression coverage verifies a delayed result for each response mode, a transient lookup failure, one prepare/upload/assessment call, terminal failure handling, and the foreground result-card reveal without a lifecycle event or second submission. No USB device was available: the original phone's precise HTTP failure and physical-device behavior remain unverified. No backend deployment or replay of user recordings was performed.

Validation: 117 tests passed across reliable learning, mobile foundation, effective assessment, practice feedback card, and audio recording; Flutter analysis reported no issues. Build 10033 packages this correction with the existing card animations. APK verification is recorded beside the build in `output/apk`.

## USB trace and confirmed server correction, 19 October 2026

The connected CPH2565 was running build 10033. A fresh recording produced an HTTP 500 response while the app remained open. Read-only database inspection showed that the new attempts remained `uploaded`, without a processing lease or saved result: assessment had not started. The deployed assessment source matched the local source.

The management-console release-controls migration added an account check and a review lookup to the service-only `claim_recitation` RPC, which uses invoker permissions. The server role could execute that RPC but lacked EXECUTE on `qari_private.account_active(uuid)` and SELECT on the review attempt ID column. Running the account check under `service_role` in a read-only transaction reproduced SQLSTATE 42501, `permission denied for function account_active`. This is the confirmed cause of the traced HTTP 500; the earlier frontend recovery change handles a separate delayed-response gap.

After explicit user approval, migration `20261019155827_restore_assessment_claim_service_permissions` granted only account-check execution and SELECT on `assessment_reviews.attempt_id` to `service_role`. Review reasons remain inaccessible to that role; anonymous and parent clients still cannot call the claim RPC or read the private review table. The claim definition, review RLS, account/review guards, and all learning records were preserved. No Edge Function or model deployment was required.

The exact service-role check then succeeded. Twelve targeted management tests passed inside a transaction that rolled back all fixtures, including successful service claims, denial of private review notes, refusal to retry reviewed recordings, and existing reviewer/viewer protections. A fresh phone recording reached `assessed` with a saved result in about 27 seconds. Asked to keep the phone unlocked, the user confirmed: "yes fixed now". Existing APK 10033 is sufficient.
