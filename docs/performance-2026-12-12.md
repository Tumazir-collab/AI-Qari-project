# AI.QARI performance and interface review · 12 December 2026

The largest time savings were in opening a revision word and searching the Quran. The standard lesson journey was essentially unchanged. These are controlled local comparisons against `f0868bb`. They do not estimate time savings across the whole app.

## Release browser results

| Journey | Samples per version | Before, median | After, median | Change in time |
|---|---:|---:|---:|---:|
| Practice tab to first word in list | 32 | 174 ms | 109 ms | −37% |
| Practice tab to focused revision screen | 32 | 475.5 ms | 314.5 ms | −34% |
| Same journey with a cold catalog | 16 | 534.5 ms | 357.5 ms | −33% |
| Same journey with a warm catalog | 16 | 402 ms | 280.5 ms | −30% |
| Signed-in home to lesson checklist | 32 | 488 ms | 483.5 ms | −1% |
| Same journey with a cold catalog | 16 | 497.5 ms | 516 ms | +4% |
| Same journey with a warm catalog | 16 | 440.5 ms | 443.5 ms | +1% |
| First search for `mercy`, 144 results | 16 | 281.5 ms | 118.5 ms | −58% |
| Next search for `الرحمن`, 48 results | 16 | 271 ms | 113 ms | −58% |
| Direct reference `2:255`, one result | 16 | 270 ms | 20 ms | −93% |

**Why Practice improved.** Populated lists skip a curriculum request previously used only by the empty state. Opening a word still checks the parent and learner's review row first. The learner, settings and verified catalog can then load together. Cold requests dropped from seven to six and warm requests from five to four. A stale revision link stops after one request. The parent checklist editor also loads the Takhti and checklist together after the learner is resolved. Its concurrency is tested separately.

**Why search improved.** The reader recognizes complete references immediately, including spaces and both Arabic-Indic digit sets. Normal multi-character searches wait 80 ms after typing, down from 250 ms. Single characters and unfinished numeric references get 220 ms. The figures include this wait and the first frame containing the expected result count. The catalog was open before testing. Each fresh screen searched all 114 surahs and 6,236 ayahs in the order shown. Only the first text query builds the index.

**Setup.** Windows, Flutter 3.44.1 in release mode, headless Chrome 158 at 390 × 844 and device pixel ratio 1. Two fresh browser runs per version ran in updated, original, original, updated order. The signed-in fixture used one learner, 16 stages, a saved checklist, a verified synthetic 1,100-item catalog and 60 ms delay per HTTP response. Cold means the catalog session cache was cleared. The mixed rows pool all samples including first visits. They are not averages of the two medians.

The harness invokes real controls via widget callbacks. Practice timing starts at tab selection on Learn and ends on the first completed frame containing the Alif revision screen. Lesson timing starts when the signed-in shell mounts and ends at “I’m ready”. Neither includes startup, login, reading time, recording or scoring. The browser blocked all external requests, including fallback font downloads on both builds. These checks validate result counts and screen state. They do not assess fallback glyph quality.

## Learn map tradeoff

The map initially mounted **6 of 16** stages on the test phone, down from all 16. Only nearby stages need their artwork and labels. The scroll view builds more as the learner moves, so the slower frames cost more.

A separate release run went down and back twice per browser, with 120 programmed scroll steps per pass. Each version had eight passes in two browsers. Both used the updated SVGs to isolate the layout change. Median time from the frame callback to frame completion went from **0.90 to 0.80 ms**. The median of pass-level p95 values rose from **1.15 to 2.50 ms**. A complete pass took **528.5 to 543 ms** at the median, about 3% longer. The headless browser has no representative mobile refresh rate. Real touch scrolling and GPU raster time remain unmeasured.

## Flutter component work

These results predate the five-level Masjid Dash update. The [Android game benchmark](masjid-dash-2026-12-12.md) compares that update with the optimized runner measured here.

Each value is the median of three runs. Within each run the benchmark measured a median and a nearest-rank p95. Times are **milliseconds** of host execution under `flutter test`, including test framework overhead. Flutter's simulated frame clock advances 16 ms per step without waiting that long. The numbers measure work done in the test process. They cannot establish phone FPS, GPU cost or an app-wide percentage.

| Component | Samples per run | Before median / p95 | After median / p95 |
|---|---:|---:|---:|
| Mount Learn at stage 1 | 20 | 46.719 / 59.099 | 31.202 / 39.636 |
| Scroll Learn to stage 16, per step | 120 | 0.837 / 1.869 | 0.880 / 3.329 |
| Mount Quran reader at Al-Baqara 2:255 | 20 | 92.476 / 144.033 | 50.634 / 64.632 |
| Shuffle one 4 × 4 puzzle | 200 | 0.140 / 0.267 | 0.011 / 0.069 |
| Puzzle slide, per frame | 200 | 4.066 / 8.550 | 1.880 / 3.702 |
| Entire puzzle move, tap through settling | 20 | 66.337 / 134.476 | 50.190 / 81.688 |
| Masjid Dash, per frame | 200 | 0.312 / 1.401 | 0.256 / 1.606 |
| Tasbih tree, per growth frame | 180 | 1.310 / 2.419 | 0.964 / 1.788 |
| Switch between retained tabs, per frame | 240 | 0.514 / 0.974 | 0.392 / 0.564 |

- The reader now builds nearby ayah choices when the picker opens and reuses its audio queues. It previously created 286 choices when opening Al-Baqara.
- Shuffling walks a single board, then freezes the result. Only the moving tile animates. Up to 15 idle tiles can be reused when the image, slot and dimensions match. Movable tiles get new directional hints. The slide duration stays at 160 ms. Adding a separate paint layer to every tile gave inconsistent results, so that experiment was removed.
- Masjid Dash records the repeating bridge once per course size and updates progress independently. The median improved, though p95 rose by about 0.2 ms. Hearts have their own screen-reader announcement.
- The tree reuses up to 1,000 leaf layouts. The count label stays outside the growth animation. Page transitions animate only the incoming and outgoing pages.

The host test alternated original, updated, updated, original, original, updated with one test running at a time and shared current assets. It discards three warm-up mounts and ten warm-up shuffles. It uses 20 seeded puzzle moves, ten successive counts starting at 1,000 and ten tab changes across eight retained pages. Small differences varied between runs. [Browser samples and host summaries](evidence/interaction-timings-2026-12-12.txt) include both improvements and regressions.

## Reproduction

Use the same [browser harness](../tool/profile_lesson_entry_web.dart), [Quran query fixture](../tool/profile_quran_search.dart) and [Flutter benchmark](../tool/profile_interactions_test.dart) with each source revision. The baseline in this comparison was an isolated copy of the original source. Run the browser benchmarks separately. Serve each output over loopback, load at 390 × 844 and read the console until `PERF DONE`. Repeat in a fresh browser process. The default lesson benchmark remains available with both flags omitted.

```powershell
flutter test --no-pub --concurrency=1 -r expanded tool/profile_interactions_test.dart
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=PROFILE_INTERACTIONS=true -t tool/profile_lesson_entry_web.dart --output tmp/bench-interactions
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=PROFILE_LEARN_SCROLL=true -t tool/profile_lesson_entry_web.dart --output tmp/bench-scroll
```

## Validation

All 1,009 Flutter tests passed. Static analysis of the app, tests and both changed benchmark tools was clean. The full app built for release web. The Flutter suite covered stale review links, parallel requests, empty Practice lists, locked and current stages, localized Quran references, audio navigation, reduced motion, puzzle input, runner controls and Tasbih rendering. The Takhti 8 screenshot test now uses the same lesson data source as the app. All three existing reference images matched without changes.

The visual review includes phone, large-text, landscape and tablet captures. The web build warned about an unavailable Cupertino icon font. No explicit `CupertinoIcons` references were found in the app source. No new production dependencies or backend changes were needed. A physical Android profile run with touch input, screen-reader output and frame timing on a lower-end handset remains the best check for rendering cost.
