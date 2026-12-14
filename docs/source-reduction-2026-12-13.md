# AI.QARI source reduction, 13 December 2026

**The Flutter app has 4,895 fewer lines (11.00%). The 20% target remains 4,004 lines away.** The largest gain came from the lesson feature, which shrank 23.98%. Navigation through all 41 pages took 12.5% less time in a local widget test.

## Scope and baseline

I counted every physical line in `lib/**/*.dart`, including comments, blanks, new files and bundled lesson data. Success required at most 35,595 lines, preserved content and behavior, green checks and comparable timings. The baseline was the actual working tree, including local edits and untracked source, before the refactor. Git HEAD `f0868bb4` alone cannot reconstruct that state. The local baseline is in `tmp/reduction_1213/original/lib`.

| Measure | Baseline | Final | Reduction |
|---|---:|---:|---:|
| App Dart files | 189 | 194 | 5 added |
| Physical lines | 44,494 | 39,599 | 11.00% |
| Nonblank lines excluding whole-line `//` comments | 42,241 | 37,425 | 11.40% |
| Lines after the same Dart formatter on scratch copies | 44,680 | 39,788 | 10.95% |
| Dart parser tokens | 227,679 | 213,195 | 6.36% |
| UTF-8 bytes with LF endings | 1,435,084 | 1,315,671 | 8.32% |
| Lessons, including data | 19,082 | 14,507 | 23.98% |
| Lesson data alone | 5,580 | 2,292 | 58.92% |
| Everything else in the Flutter app | 25,412 | 25,092 | 1.26% |
| Wider repository source sample | 101,517 | 97,153 | 4.30% |
| Release web `main.dart.js` bytes | 6,819,552 | 6,798,833 | 0.30% |
| Same file compressed with gzip level 9 | 1,947,507 | 1,946,369 | 0.06% |

The ratio of original to final app lines is 1.124×. The wider sample counts existing tracked and non-ignored untracked files returned by `git ls-files --cached --others --exclude-standard` with extensions `.dart .ts .js .py .sql .kt .swift .cpp .mjs .java .kts .ps1`. It includes migrations, services, 418 new regression-test lines and 113 new measurement lines. The separate admin checkout and binary assets are outside these counts. No new dependency or generated production source was introduced.

## Changes and costs

- Shared builders now derive the regular lesson grids, marked forms and printed locations. Exceptions retain their IDs, text, reference positions and audio mappings. Adding future exercises requires checking irregular printed forms and updating the corresponding reviewed catalog fingerprint.
- The overview owns one practice queue per lesson/session build. Changing pages rebuilds the page through a scoped Riverpod listener. The two practice continuation paths retain their different precedence rules for completed, current and skipped words. Membership lookups use maps and sets instead of repeated scans.
- A lazy index covers up to 1,069 later-lesson cells and 30 initial letters. Repeated catalog calls share up to 1,099 immutable practice objects and copy the returned list. These objects can stay in memory for the life of the isolate. Learner-specific progress and permissions remain outside the cache. The memory cost was bounded by item count, with no heap measurement.
- One renderer handles letter clusters and individual marks while preserving the Amiri hamza exception. Shared controls cover hold gestures, accessible confirmation, app messages, planner actions and parent session checks. The controls retain their individual enabled states, labels and callbacks.

## Timing results

These are medians across six fresh Flutter test processes for each version, in the order `F B B F F B B F F B B F`. Each invocation runs three test files serially. The catalog timing covers 1,099 items and 1,097 available reference paths, excluding playback. Each process measures first use, warms up five times, then times 51 sweeps. The overview test opens all 16 lessons, verifies page order and controls and follows Next and Previous where available. Its stopwatch includes assertions. The comparison uses the same preview service and viewport.

| Host measurement | Original | Final | Original / final |
|---|---:|---:|---:|
| Catalog first sweep | 54.881 ms | 33.441 ms | 1.64× |
| Catalog warm median | 3.542 ms | 0.1775 ms | 19.95× |
| Catalog warm p95 | 4.864 ms | 0.4265 ms | 11.40× |
| Full overview navigation | 4,677 ms | 4,094.5 ms | 1.14× |

| Existing fixture | First content, ms | Median pump, µs | p95 pump, µs |
|---|---:|---:|---:|
| Explore | 601.4 → 543.3 | 32.5 → 32.5 | 85 → 69.5 |
| Lesson scroll | 805.0 → 833.1 | 1,635 → 1,458.5 | 4,540.5 → 4,463 |
| Mascot | 33.67 → 34.47 | 486.5 → 537.5 | 1,734 → 1,745.5 |

The first three pairs put Explore first content 25% slower. Reversing the starting order for another three pairs changed the combined estimate to 9.7% faster. The first lesson frame took 3.5% longer and mascot median pumps took 10.5% longer in the combined sample. Navigation improved in five pairs, with overlapping ranges of 3.46–6.70 s and 3.71–4.96 s. These host timings vary substantially. The strongest evidence is for the repeated catalog work. Frame counts, image cache bytes and scroll offsets matched throughout. The fixture uses mocked audio and 120 pumps per scenario. Device startup, GPU performance, live Supabase, microphone and native audio paths remain unverified.

The first implementation removed 4,803 lines but its initial navigation median rose from 6,276 to 6,908 ms. Regression tests also exposed shared mutable letter colors and changed handling of mixed whitespace. The final implementation restores both behaviors, avoids rebuilding the queue on a page change and reuses immutable practice entries. A separate experiment sending raw Explore JSON assets to a worker failed with an empty input list in the test host. The shipped loader is unchanged. [Raw timing series, source hashes and build measurements](evidence/source-reduction-2026-12-13.json) include the earlier runs separately because the test processes were grouped differently.

## Remaining gap and practical limits

The minimum reduction is 8,899 lines. Another 4,004 lines would have to disappear, or 10.11% of the remaining app. The following estimates test specific approaches. They do not establish a theoretical limit on a redesign.

1. Counting repeated four-line windows covers 1,608 lines, or 2,594 if quoted literals and numbers are treated as interchangeable. Even removing all 2,594 for free would leave 37,005 lines, 1,410 above the target. The scan trims each line, ignores blanks and `//` lines, rejects windows shorter than 50 characters and counts the union of later occurrences. It includes repeated imports and structurally similar data that must still be represented.
2. A Dart syntax-tree experiment counted calls of up to 12 lines to `Text`, `Icon`, `TextStyle`, `SizedBox` and five common button types. Assuming every such call could be represented in three lines or fewer saves up to 1,553 lines. Combining those locations with the masked duplicates covers 3,901 distinct lines, still 103 short before adding a single helper or supplying unique values. Assuming one line per call yields 4,816 combined candidates. Realizing 83% of that optimistic pool would require collapsing varied text, semantics, callbacks and responsive behavior into near-costless calls. A generic wrapper for every short widget would obscure those contracts.
3. The remaining lesson data is 2,292 lines. Even eliminating the whole dataset would be insufficient on its own. Moving it to generated files or assets would hide the same maintenance burden. Removing controls, lesson-specific rules, migrations or tests would violate the preservation requirements.

The realistic next area is the 18,280 lines of Explore and family features. Closing the full gap there alone would require a further 21.9% net reduction. That needs a broader redesign of distinct screen and state flows, with view-by-view equivalence checks for text scaling, semantics, audio, retries and lifecycle transitions. The current evidence supports the shared code already extracted. It does not establish that the remaining unique flows can be combined safely at that scale.

## Verification and reproduction

Flutter 3.44.1 and Dart 3.12.1 used the existing dependencies. The baseline had 1,021 passing tests. The final run had 1,045, including all 24 additions. These cover the 16 catalog fingerprints, three queue and lookup cases, three isolation and whitespace cases, all overview pages, and Arabic color runs. The 283 original files under `test`, `tool` and `scripts` retained their SHA-256 hashes. Full Flutter analysis and `git diff --check -- lib` passed. Both release builds produced the same CupertinoIcons font warning.

Run from the project root in PowerShell. The baseline paths refer to the local ignored snapshot. Its test harnesses import the original source and preview implementation. The existing runtime fixture and the profile checks in the current tree remain unchanged between measurements.

```powershell
$flutter = 'C:\Users\shzal\flutter\bin\flutter.bat'
$work = 'tmp\reduction_1213'
python tool/measure_source_reduction.py "$work\original\lib" lib
& $flutter analyze --no-pub
& $flutter test --no-pub -r expanded
& $flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run --output "$work\verify-web"
$baseline = @("$work\before_bench_test.dart", "$work\before_journey_test.dart", "$work\before_navigation_test.dart")
$current = @('tool/profile_practice_catalog_test.dart', 'test/runtime_fixture_profile_test.dart', 'test/lesson_overview_navigation_test.dart')
$env:QARI_PROFILE_RUNTIME = '1'
foreach ($tag in 'FBBFFBBFFBBF'.ToCharArray()) {
  $targets = if ($tag -eq 'B') { $baseline } else { $current }
  Write-Output "Version $tag"
  & $flutter test --no-pub --concurrency=1 -r expanded @targets
  if ($LASTEXITCODE) { throw 'Profile run failed' }
}
Remove-Item Env:QARI_PROFILE_RUNTIME
```

For each metric take the median of the six per-process values, including the median of the reported p95 values. The benchmark logs print each runtime JSON result. The comparison uses the same assets, fixture settings and toolchain on both sides. A device profile with real audio and an instrumented heap would be the best next check for latency and cache cost.
