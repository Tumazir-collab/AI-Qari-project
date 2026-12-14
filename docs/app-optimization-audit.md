# Local app optimization audit, 7 October 2026

## Changes and causes

- Parent access used Flutter's default long-press Tooltip alongside its two-second
  hold timer. Cached child destinations remain mounted when Home opens, allowing
  the tooltip overlay to follow the user. Touch no longer triggers that tooltip;
  mouse hover remains available, screen-reader instructions remain, and successful
  parent authorization dismisses visible tooltips before navigation.
- Home's scene no longer duplicates the selected learner's Start learning action.
  First-family setup remains available when no learner is selected.
- Learn's pinned Continue action is removed. Mastered/current circles retain their
  existing preview/lesson handlers, duplicate-open guard and retry feedback. Locked
  circles remain non-interactive, and current-stage positioning still works.
- Eleven active PNG illustrations have lossless WebP runtime exports. Dimensions,
  alpha and all decoded RGBA bytes match their originals. Explicit bundle entries
  exclude unused artwork and source masters. Original files and embedded provenance
  remain in the repository. Re-export with `python tool/optimize_image_assets.py`;
  validate with `python tool/optimize_image_assets.py --check`.
- Recording uses `BytesBuilder(copy: false)` instead of expanding every PCM byte
  into a Dart integer. Stop takes/releases the chunks; disposal clears them.
- Replay subscribes to completion before starting playback, preventing a missed
  completion event for short clips. Stop/dispose also release waiting replay calls.
- Reference byte views now respect the asset's offset and length.

## Measurements

| Item | Before | After |
| --- | ---: | ---: |
| Bundled image files | 22 | 12 |
| Bundled images, bytes | 21,419,338 | 9,503,364 |
| Active converted artwork, bytes | 13,647,788 | 9,488,528 |
| Bundled WAV count/bytes | 421 / 65,910,666 | Unchanged |

The image bundle reduction is approximately 56%. WebP encoding is lossless; it
reduces storage/transfer size, not the decoded texture footprint. Existing image
decode limits remain in place. Unused sources are excluded from shipping rather
than deleted. No new application dependencies were added.

All 421 clips are mono 24 kHz PCM16, 0.642–13.803 seconds long. No empty/silent
clips, clipped samples, duplicate PCM or RMS levels below -40 dBFS were found.
RMS spans -31.68 to -18.32 dBFS. All 391 imported clip hashes in the two current
mapping manifests match. The catalog/asset-manifest test also covers the existing
30 Takhti One clips and checks for missing/orphan WAVs. The signal audit is
reproducible with `python tool/audit_reference_audio.py`; `--report` refreshes the
JSON evidence. Natural pauses, vowel groups and original recording quality are
preserved. Lossy transcoding or normalization is not needed by these checks.

The existing startup initializes once and has no artificial splash delay. Shell
destinations are created on demand, retained for form/scroll state, and inactive
tickers are disabled. Weekly streak activity remains demand-loaded. These paths
were inspected; no speculative architectural or dependency changes were made.

The verified ARM64 release APK shrank from 109,645,226 to 97,753,793 bytes
(about 11.3 MiB saved). `output/apk/AI-QARI-optimized-arm64-v6009-2026-10-07.apk`
is version 6009, above the previous 6008, with the same signing certificate.
Signature and 16 KiB zip alignment passed; all 421 packaged WAVs match the
workspace byte-for-byte. The build uses the configured hosted pronunciation
mode. No device installation was performed.

## Validation and limits

The complete default-mode Flutter suite passed 471 tests with three existing
feature-mode skips, including opt-in phone/tablet scene captures. Analysis passed.
Regression tests cover parent hold/overlay dismissal, learner selection, circle
navigation, locked stages, landscape, enlarged text, chunked recording and early
completion/stop/dispose playback. Screenshots under `build/optimization-qa` use
labelled fictional data; parent and journey captures were visually inspected at
390 and 1000 dp. Image and audio audit evidence is under `docs/evidence`.

This audit does not certify every recording's pronunciation or measure frame
timing, microphone capture, battery use or model accuracy on a physical phone.
Takhtis 6, 8 and 9 still have no supplied reference recordings. Original audio
quality and available lesson coverage remain unchanged. Device performance and
listening checks remain the release follow-up.

The build also emitted a Flutter advisory about future built-in Kotlin plugin
compatibility. The current build succeeds; plugin/toolchain migration is a
separate maintenance task and no production dependencies changed here.
