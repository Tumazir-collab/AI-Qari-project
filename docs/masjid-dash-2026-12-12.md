# Masjid Dash · 12 December 2026

The five levels run from Sunrise Village through Spice Bazaar, Jasmine Gardens and Moonlit Courtyard to The Golden Gate. Finish a level to open the next one. Choose a level for a new layout or retry the current seed. The daily challenge uses the device’s local calendar date. It requires 32 stars and a finish, tracks a separate best and leaves campaign unlocks alone. Progress, sound settings and vibration preferences stay on the device under the current parent or guest.

Tap the scene, swipe up or use Space to jump. Swipe down or hold ↓ to duck. P pauses and resumes. Jump for a shield above the first crate. At either fork, stay low for a five-second magnet or land on the roof for double points and a four-second boost. A streak increases the multiplier up to ×4. Three hearts remain the limit. Reduced motion suppresses scrolling scenery, particles, pose changes and decorative effects while preserving collision timing.

## Android measurements

The baseline includes the earlier [interaction optimizations](performance-2026-12-12.md). Both full builds use the same Flutter 3.44.1 SDK, profile mode, x86-64, build number 14055 and app configuration. The Android packager can leave large gaps in incremental APKs when it moves a native library. These figures use fresh packaging and verify ZIP entry sizes separately.

| Full app | Before | After | Change |
|---|---:|---:|---:|
| APK bytes | 92,825,209 | 92,967,642 | +142,433 (+0.15%) |
| Compressed ZIP entry bytes | 92,332,535 | 92,474,379 | +141,844 |
| Masjid Dash asset bytes, including the menu preview | 400,948 | 410,406 | +9,458 |
| Gameplay images at four bytes per pixel | 4,598,272 B | ≤5,949,696 B | ≤1,351,424 B |

Only the three MP3 cues, asset manifest, icon font and compiled Dart library changed inside the APK. There are no new production packages. The image estimate covers five existing WebPs, one scenery strip of up to 920 × 296 and up to four 128 × 128 pickup images. It excludes driver allocations, intermediate surfaces and audio buffers.

The [profile harness](../tool/profile_masjid_dash.dart) runs the same game screen in an isolated offline preview. Each process starts cold on the same 1080 × 1920 Android emulator. The harness starts a 19-second run after three seconds, uses seed 17 and acts 29 world units ahead of each obstacle. It discards 60 warm-up frames. These two trials per version include process CPU samples and use identical sampling intervals. Results cover the opening stretch of level one and the lower route at the first fork.

| Trial | Frames | FPS | UI median / p95 µs | Raster median / p95 µs | PSS mean / max MiB | CPU | Hearts / distance |
|---|---:|---:|---:|---:|---:|---:|---:|
| Before 1 | 1074 | 60.0 | 404 / 887 | 2016 / 4123 | 132.94 / 135.07 | 21.0% | 3 / 1171 |
| Before 2 | 1080 | 60.0 | 401 / 840 | 2469 / 5214 | 134.73 / 136.89 | 23.8% | 3 / 1170 |
| After 1 | 1077 | 60.0 | 483 / 1182 | 16068 / 17498 | 142.35 / 145.02 | 18.5% | 3 / 1170 |
| After 2 | 1074 | 60.0 | 524 / 1134 | 2952 / 5510 | 140.67 / 143.69 | 27.4% | 3 / 1170 |

Mean frame rate was 60.0 fps for both builds. Mean total process PSS was 133.84 → 141.51 MiB. CPU averaged 22.4% → 23.0% of one emulated core. Android dumpsys meminfo provided total PSS at approximately 6, 12 and 18 seconds from launch. CPU uses the change in process user and system ticks at 100 Hz between the first and last samples. Frame timing includes emulator scheduling and rendering waits. Raster p95 reached 17.5 ms on one final run, slightly above the 16.7 ms frame budget. The small sample and uneven raster times limit conclusions about performance on phones. This is a comparison of the playable scene. It excludes login and the rest of the app.

## Reproduction and checks

The local preview used a separate Android application ID to preserve the installed account. The commands below build from the regular project and use its normal application ID. Run the harness on a dedicated test installation. Omit the define to play manually. The automated control loop runs only in the harness. The full application opens the game from Explore → Games.

```powershell
flutter test --no-pub test/masjid_runner_test.dart test/games_hub_test.dart
flutter build apk --profile --no-pub --target-platform android-x64 --dart-define=DASH_BENCH=true -t tool/profile_masjid_dash.dart
flutter build apk --profile --no-pub --target-platform android-x64 --build-number=14055 --dart-define-from-file=.env
```

All 1,021 Flutter tests passed, including 32 runner tests. These exercise both routes across five stages and twelve seeds, saved unlocks, daily isolation, damage, pause, retry, swipes, keyboard input, text scaling and reduced motion. Analysis of the app, tests and both interaction tools was clean. On the emulator, a native swipe cleared the first crate, pause showed the current score, and reopening the preview restored the start screen. Android logged one game sound pool and decoded both pickup clips during profiling. Physical-device frame pacing, perceived audio and vibration, and a live signed-in session remain unverified.
