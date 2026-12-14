# Android APK distribution

Use release builds for distribution. Debug APKs include development runtime/code and are substantially larger.

Build processor-specific, independently installable APKs with the existing public app configuration:

```powershell
flutter build apk --release --no-pub --split-per-abi --build-number=10052 --dart-define-from-file=.env
```

Increment the base build number on subsequent builds. Most modern Android phones use arm64-v8a; older 32-bit phones use armeabi-v7a; x86_64 is for compatible Intel devices/emulators. Each APK contains the complete content bundle and its own native libraries; install only the matching APK.

## Verified 29 October 2026 build

| ABI | APK bytes | Installed version code |
|---|---:|---:|
| arm64-v8a | 122,508,316 | 12052 |
| armeabi-v7a | 120,985,982 | 11052 |
| x86_64 | 124,112,907 | 14052 |

Flutter applies ABI-specific offsets to the base version code for split-per-ABI builds. Continue this packaging scheme with increasing base numbers. If switching back to a universal APK, choose a version code higher than the previously distributed installed codes to prevent a downgrade rejection; never uninstall to bypass it.

The previous universal debug APK was 263,170,017 bytes. The ARM64 release is 53.4% smaller. All 780 content assets, including 649 audio files, were hash-compared and identical across these builds. Debug kernel/snapshot artifacts are absent. APK signatures verify and match the preceding build's certificate. The current project still uses its existing debug signing key for release builds; store publication requires a separately managed production signing configuration.

Verification data and hashes: `output/apk/2026-10-29__AI-QARI__v10052__size-verification.json`.

No content was removed, audio recompressed, or native package changed. This build did not include a physical-device installation test. Further reduction below 100 MB would require additional asset/packaging investigation; this build makes no such size claim.

## Latest lossless build — 1 November 2026

v10054 uses the same release/split-per-ABI workflow. ARM64 is83,808,777bytes (83.81MB), ARMv7 82,286,443bytes, x86-64 85,413,368bytes. Installedversion codes12054/11054/14054; signingcertificate unchanged. See docs/lossless-optimization.md for assetpreservation and nativeplayback evidence. Subsequent builds must use an increasingbase number (10055orhigher for thisscheme).
