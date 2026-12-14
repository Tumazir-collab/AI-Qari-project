# Lesson entry performance · 10 December 2026

Opening the signed-in learner home, selecting **Start learning**, opening the current Takhti and reaching the rendered preparation checklist took **574.5 → 444.5 ms median** in a controlled release-browser run, a **22.6% reduction**. The baseline includes the earlier [performance improvements](performance-2026-12-10.md). Production journey timing and the actual cold/warm traffic mix are unknown.

## Controlled browser journey

Windows, Core Ultra 9 275HX, Flutter 3.44.1 release web, headless Chrome at 390 × 844, one authenticated learner, one saved checklist and a verified 1,100-item catalog. Real screens, navigation, providers and services ran against an in-process HTTP fixture with 60 ms per response. Timing begins at the signed-in shell mount and ends on the first completed frame containing “I’m ready”. The harness invokes the controls directly. Login, bundle download, OS startup, human reaction and pronunciation scoring fall outside this interval.

| Catalog state | Median before → after | Reduction | HTTP requests before → after |
|---|---:|---:|---:|
| First access in the app session | 611.5 → 482 ms | 21.2% | 16 → 10 |
| Repeat access | 542.5 → 399.5 ms | 26.4% | 15 → 9 |
| Equal mix | 574.5 → 444.5 ms | 22.6% | Six fewer per entry |

Two fresh browser processes each ran 24 entries. The first eight in each warmed the renderer and exercised all conditions. The remaining 32 supplied eight samples per cell, alternating old/new/new/old responses. The old response exercises the client's compatibility path. The mixed median uses all 16 observations per variant. The samples support a median comparison, with too few observations for a stable browser tail estimate.

## Cause and implementation

After the session started and the app verified its pinned catalog, preparation fetched the resolved plan, then fetched its child, Takhti, checklist, saved checklist progress and family settings. The second group ran concurrently, but the two network waits still lay on the critical path.

The [database migration](../supabase/migrations/20261210070815_include_lesson_preparation_in_session.sql) adds those rows to the existing authenticated session-start response. It reads the plan actually selected by the session starter, including resumed sessions. The [session service](../lib/features/lessons/services/lesson_session_service.dart) verifies the pinned catalog before returning preparation data. The [lesson service](../lib/features/lessons/services/lesson_service.dart) uses the original read path for older servers and the original atomic seed operation for a learner with no saved checklist. A deliberately empty checklist stays empty.

## Component benchmarks and validation

| Measurement | Before median / p95 | After median / p95 |
|---|---:|---:|
| Home and lesson data services, cold catalog | 460 / 466 ms | 330 / 336 ms |
| Same services, warm catalog | 385.5 / 396 ms | 257 / 260 ms |
| Session-start SQL alone | 0.192 / 0.354 ms | 0.696 / 1.165 ms |

The Flutter service benchmark used authenticated loopback HTTP, 60 ms per response, the same catalog size, and 20 timed entries after one initial run per condition. It checked the resumed plan ID, session length, repetition setting, checklist and verified catalog. With an uninitialized checklist, the new path needed one extra request and took **392 / 416 ms cold** and **320 / 322 ms warm**. Compared with the original path, these medians save about 15% and 17%.

PostgreSQL 17.11 ran 50 timed calls after one warm-up on an authenticated local resume fixture with five checklist items. The session-start JSON grew from 713 to 3,568 bytes. This measures the extra work on the combined call. Aggregate production database CPU and egress savings are unknown.

All 93 focused Flutter tests passed across session caching, checklist behavior, reliable learning, catalog integrity and navigation. All 84 database checks passed in a rolled-back local transaction, including [tests for the resolved plan, a missing checklist and ownership](../supabase/tests/management_console.sql). Focused Dart analysis passed.

**Reproduce.** Run `flutter test tool/profile_lesson_entry_test.dart`, adding `--dart-define=SNAPSHOT=false` for the legacy response or `--dart-define=UNSEEDED=true` for the seed path. For the UI run, build `flutter build web --release --no-web-resources-cdn --target tool/profile_lesson_entry_web.dart`, serve the output locally, and read the `PERF_ENTRY` rows in the Chrome console (index, cold catalog, combined response, elapsed milliseconds, requests). Run `python -X utf8 tool/validate_management_console.py` against the local validation database for the SQL checks.

## Remaining opportunities

- **Mobile and product analytics.** Release Android/iOS timing on representative handsets and a real distribution of RTTs, catalog hits and new learners would establish the production impact. The controlled journey cleared the target in both catalog states with a saved checklist. An app-wide percentage requires measured journey frequencies and durations.
- **Database and backend operations.** A staged rollout with authorization and before/after session-start latency, query CPU, payload sizes and error rates would establish the operating-cost trade-off. The changes are local.
- **Pronunciation service.** The prior production sample measured 3.75 s median and 27.34 s p95 from submission to assessment. Queue, model startup and inference spans for the same attempts are needed to identify which change would shorten the larger wait. This lesson-entry change ends before recording begins.
