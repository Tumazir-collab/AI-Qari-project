# Lossless asset and runtime optimization

Completed 1 November 2026 for the Android release. Size and decoded-image memory improvements are verified; end-to-end speed or smoothness improvement is not established.

## Baseline

- ARM64 v10052 release APK: 122,508,316 bytes.
- APK compressed entries: audio approximately 66.77 MB, images 24.17 MB, native libraries 25.74 MB, other files 5.56 MB.
- Android emulator baseline: existing `qari_explore_review10037`, x86-64 release v10052, five process-cold activity launches after initial install. Median 918 ms (846–969 ms). This measures Android activity display, not authenticated content readiness. Raw evidence: `output/lossless-optimization/baseline-startup.json`.
- No physical Android phone was connected during the initial investigation.

## Preservation requirements

- Preserve all 642 reference recordings. Every FLAC must decode to the exact original PCM with equal rate, channels and frame count. Keep original WAVs available to source-side tools.
- Preserve guide MP3s and all Quran/lesson data.
- Convert illustrations only when decoded RGBA values match exactly, including transparent pixels, and packaged size improves.
- Keep processor-specific release packaging and existing signing compatibility. Increment installed version codes; never uninstall to bypass downgrade errors.
- Runtime changes require measured image-memory or frame-cost evidence; do not promise faster startup from asset size alone.

## Release gates

- [x] All recording conversions verified and every runtime catalog path bundled.
- [x] Image conversions pixel-verified and original copies excluded from release assets.
- [x] Reference playback, replay and interruption pass through the real Android audio plugin offline; learner WAV playback remains supported.
- [x] Full Flutter tests and analysis pass.
- [x] Relevant phone/tablet/large-text visual fixtures reviewed.
- [x] Comparable startup, Explore/lesson/mascot and image-memory observations recorded with their limitations.
- [x] Final APKs inspected for size, architecture, version, signatures and complete asset coverage.

Hardware sensor accuracy, real microphone quality and production provider latency are not inferred from emulator or widget measurements.

## Delivered result

| Variant | Bytes | Decimal MB | Installed code |
|---|---:|---:|---:|
| ARM64 | 83,808,777 | 83.81 | 12054 |
| ARMv7 | 82,286,443 | 82.29 | 11054 |
| x86-64 | 85,413,368 | 85.41 | 14054 |

ARM64 is 38,699,539 bytes (31.6%) smaller than v10052. APKs are under `output/apk/2026-11-01__AI-QARI__v10054__*__lossless-release.apk`. All signatures verify and match the previous certificate. x86-64 installed successfully as an update on the same emulator.

- Audio: 642 original WAVs total66,333,596B; losslessFLAC total28,198,983B. Reproducible converter `tool/prepare_lossless_reference_audio.py` verifies everydecodedPCM sample and streamformat; evidence `docs/evidence/reference-audio-lossless.json`. Original WAVs remain available to the console export/import workflow, which also passed offline dryrun.
- Images: only opaque Salahpostures conversion accepted. Exact decodedRGBA verified in Pillow and Flutter. Six transparentPNG candidates were rejected because Flutter decoder outputs differed; originals remain bundled unchanged. Evidence `docs/evidence/lossless-image-conversion.json`.
- Every final APK was checked against baseline content: all642 FLAC hashes match manifest, all137 other unchanged contentassets matchbaseline, acceptedWebP matchesverifiedsource, and replacedWAV/PNG originals are absent from bundle. Verification `output/apk/2026-11-01__AI-QARI__v10054__verification.json`.
- Native AndroidAPI36 releaseprobe passed18 FLACsamples across everyrecordedTakhti, both service and preview paths, native duration agreementwithin1ms, interruption/replay, learnerWAV and guideMP3. Playback was muted and required noaccount/network. Evidence `output/lossless-optimization/reference-audio-native-playback.json`.
- Final fullFlutter suite:935passed, zero failed; analysis clean. Visualcapture suite14passed; parent inspected phone/tablet/enlargedtext fixtures and finalQuranhero/Salahpostures. Capturehelper now awaits mounted resizedimage providers, avoiding false missingart.

## Performance evidence and limits

`output/explore-image-decode-profile.json` compares identical retainedPNG sources decoded full-size versus display/DPR-sized: phoneQuranhero6,291,456B→240,000B (96.2%less); beads/mosque6,292,352B→328,800B (94.8%less). DecodeCPU samples do not establish improvement. Only this measured image-memory change was adopted; existing catalogcaching/backgroundparse and mascotvisibility handling remain.

`output/runtime-fixture-profile.json` records firstExplore content, lesson scrolling and120 mascot frames on the sameFlutter testhost at390×844/DPR3. It measures frameworkpump cost with mocked audio, not nativeGPUframe time. No nativejank/smoothness claim follows from these values.

Five emulator process-cold activity launches measured baseline918ms median (846–969) and final1209ms median (1130–1563); the finalrun includes firstlaunchafterupdate, while baselineinitialinstall launch1899ms was recorded separately. These nonisolated samples do not demonstrate a startupgain and are not a controlled causal regression benchmark. Rawbefore/after evidence is in `output/lossless-optimization/*startup.json`. Physical-device profiling remains necessary for reliable overallspeed conclusions.

AndroidFLAC is the verified shippingtarget. Otherplatform nativeplayback and physical-device listening/microphone quality remain unverified; no unsupportedpath is claimed validated. LearnerWAV MIME handling remains intact, and the originalsourceWAV archive is retained for anyfuture platform fallback packaging.
