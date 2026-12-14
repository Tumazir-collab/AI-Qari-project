# First ten Takhti 1 pronunciation checks

For model feedback inside regular Takhti 1–10 lessons, see [the full development review](takhti1-10-lesson-model-review.md).

Implemented 8 September 2026 for testing in the Android emulator on this computer.

## How to try it

### Chrome or Edge

Browser support uses the browser Fetch API, with access limited to `http://127.0.0.1:8766` and `http://localhost:8766`. Start/restart the model service after updating the Python code, then run the app in a separate terminal:

```powershell
.\scripts\start_pronunciation_service.ps1
# Separate terminal:
flutter run -d edge --web-hostname=127.0.0.1 --web-port=8766 --dart-define-from-file=.env --dart-define=QAIDA_PRONUNCIATION_CHECK=true
```

Use `-d chrome` to select Chrome. A random Flutter web port is intentionally not allowed by the model service. Changing the feature flag or port requires stopping and rerunning Flutter, not hot reload. Open **Takhti 1 pronunciation check** on Login, or under Learn when signed in, and allow the browser microphone permission when recording. No emulator microphone forwarding is involved.

Browser changes passed Flutter analysis, the eight affected Flutter tests, eighteen Python checks including allowed/disallowed browser origins, and the configured web build. The running older model service still returned 403 for the browser origin during verification; automatic approval review blocked its restart. A manual service restart is required before live browser microphone testing. No actual browser microphone recording is claimed from these tests.

Follow-up connection repair: two pronunciation-service processes were found, and the endpoint still returned the obsolete “Local emulator requests only” response. The identified stale processes were stopped and the current service restarted. The server now uses an exclusive Windows socket and disallows address/port reuse; a regression test verifies a second instance cannot bind the same port. Its health response identifies `service_version: local-browser-v2`. All nineteen Python checks pass. A live Edge tab at `127.0.0.1:8766` was opened and its actual Flutter UI showed the connection error cleared and **Record letter name** enabled. This supersedes the earlier restart blocker; real microphone pronunciation still requires the user's recording.

### Android emulator

### Another Windows laptop with a USB phone

Copy this project folder, including the configured debug APK, to the laptop. From the project root, connect and authorize one physical Android phone, then run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\setup_pronunciation_phone.ps1
```

This one command reuses an existing environment/model cache when available. Otherwise it installs the isolated Python dependencies, downloads the pinned model, waits for it to load, installs the APK without clearing app data, creates `adb reverse tcp:8765 tcp:8765`, and launches AI.QARI. It requires `uv` and Android Platform Tools (`adb`) to already be installed and available in PATH. Keep the model window and USB cable connected during testing.

The configured debug APK exposes **Takhti 1 pronunciation check** on Login and Learn. No account or study routine is needed for the local check. Choose Alif, Baa, Taa, Thaa, Jeem, Haa (ح), Khaa, Daal, Dhaal, or Raa. Tap **Record letter name**, speak, then **Stop and check**. Replay the recording and mark whether your recorded pronunciation was correct, incorrect, or uncertain. Those are tester labels, not automatically treated as teacher judgments.

The installed emulator connects to a loopback-only Python service on this computer's RTX 5080 GPU. Keep the computer and service running. For subsequent sessions:

```powershell
# Terminal 1: start the model service. First installation needs -Install.
.\scripts\start_pronunciation_service.ps1

# Terminal 2: start the existing emulator if it is not running, then connect it.
flutter emulators --launch flutter_emulator
adb -s emulator-5554 reverse tcp:8765 tcp:8765
```

To rebuild this configuration:

```powershell
flutter build apk --debug --no-pub --dart-define-from-file=.env --dart-define=QAIDA_PRONUNCIATION_CHECK=true
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
adb -s emulator-5554 shell am start -n com.example.ai_qari_project/.MainActivity
```

The feature flag defaults to off. Normal builds retain the existing lesson assessment. HTTP is permitted only for localhost in the debug Android network configuration; hosted traffic remains HTTPS. No server key is included in the app. The local service rejects browser cross-origin requests and non-local Host headers. It is not exposed on Wi-Fi or the public internet.

## What is actually implemented

- Real Quran Muaalem acoustic inference, pinned to `obadx/muaalem-model-v3_2`, revision `01a1ef9fbe40d144ef845101e89ff924aed3fef5`. Downloaded weights were checked against SHA256 `6b6a2e85303d17ff0f3af5e1fc79ac83daecee409c756ddf27f0ced59393bb41`. The official Hugging Face download stalled during setup; the identical official revision was fetched directly, verified, and placed in the local cache. Future starts use the complete cache without downloading again.
- The acoustic model receives audio only. Its unconstrained CTC phoneme prediction is compared with the selected letter-name targets afterward. Expected text is never fed into acoustic decoding, and no nearest-letter classification forces an answer into the ten supported labels.
- Predictions distinguish a matching phonetic sequence, a differing sequence, and insufficient evidence. Phonetic edit operations preserve substitutions, omissions, insertions, and short/long-vowel token differences. No model posterior or string-edit percentage is presented as a learner's pronunciation accuracy score.
- Exact canonical IDs match the Dart curriculum. Ordinary letter-name references are used, including explicit terminal-hamza variants where applicable; these pronunciation-policy choices still require teacher review. Takhti 3 six-count Muqattaat rules do not apply to this Takhti 1 check.
- Recordings use mono 16-bit PCM at 16kHz. Speech enhancement is disabled for this check to preserve acoustic evidence; the existing lesson recorder retains its previous settings. Empty, quiet, truncated, excessively clipped, too short/long, and wrong-format recordings are rejected separately from pronunciation feedback.
- One recording has one UUID. Transport retries reuse it, committed results are returned again, changed audio/item combinations cannot reuse it, and concurrent processing is bounded to one model inference. A new recording starts a new check. Local SQLite connections are closed after each transaction.
- Audio, raw phoneme evidence, model/policy versions, and optional tester review are saved under `build/pronunciation-checks/`. These files are ignored by Git. No hosted database, Edge Function, lesson, mastery, or reward writes are performed by this feature.

## What has not been established

This is a real model integration available for the user's requested verification. It is **not demonstrated near-perfect grading**. The model is pretrained on Quranic speech and has not been adapted or independently validated for our children's isolated letter names. Posterior thresholds are uncertainty guards, not calibrated error probabilities.

The model's QPS representation can express short/long-vowel differences. Recorded token timestamps are **CTC emission spans**, not validated phoneme boundaries or a harakat measurement. No fixed-seconds rule, globally stretched audio comparison, or invented Madd duration grade is used. Teacher-labeled child recordings and a validated timing evaluator remain requirements for the broader near-perfect pronunciation phase.

This change does not create new Qari-approved example recordings. Existing lesson examples are unchanged; the dedicated check provides replay of the tester's recording. Teacher-approved source recordings still need to be supplied or verified before presenting them as pronunciation standards.

## Verification evidence

- Flutter analysis passed; all 301 Flutter tests passed, including seven new tests covering all ten canonical IDs, recording/review, stable retry IDs, fresh recordings, permission denial, 360/430dp widths, and enlarged text.
- All 14 Python tests passed, covering audio validation, sound edits, uncertainty, duplicate/concurrent requests, UUID collisions, scope restrictions, local-only access, and saved reviews.
- Configured Android debug APK and the normal web build succeeded. Existing Flutter Gradle/Kotlin future-compatibility warnings remain separate maintenance work.
- The configured APK was installed in `flutter_emulator` (`emulator-5554`). Native UI inspection verified the entry, first-ten selector, and enabled recording action after a successful service connection. No real microphone recitation by a child was claimed or simulated.
- Real GPU inference ran on ten small class-labeled samples from [Abjad-Kids](https://huggingface.co/datasets/Aziz-snoubra/Abjad-Kids), whose dataset card declares MIT licensing. Outputs: 3 matches, 5 differing sequences, 2 uncertain. **This is not an accuracy measurement:** class labels are not teacher correctness judgments, and the ten samples are not an independent benchmark. Several outputs indicate substantial suitability concerns. The targets and thresholds were not relaxed to force matches. Source URLs and raw outputs are in `build/pronunciation-research/`.
- A real API check submitted the same Alif sample as Alif and as Baa. It returned the same predicted phonemes, matching only Alif. Saved-response recovery and review persistence worked. Only those generated integration-check rows/audio files were removed afterward; the service remained ready for the user's own recordings.
- Warmed-up model inference took roughly 0.03–0.05 seconds per two-second sample on this GPU; this excludes recording, network, startup, and any future deployed-service overhead.

To summarize your labels later:

```powershell
build/pronunciation-venv/Scripts/python.exe services/pronunciation/review_report.py
```

The report separates incorrect matches, incorrect rejections, and uncertainty. It does not manufacture a near-perfect accuracy claim from a small or unreviewed sample.

Model sources: [implementation](https://github.com/obadx/quran-muaalem), [pinned model](https://huggingface.co/obadx/muaalem-model-v3_2/tree/01a1ef9fbe40d144ef845101e89ff924aed3fef5), [research paper](https://arxiv.org/abs/2509.00094). Installed Windows dependency versions are retained in `services/pronunciation/requirements-windows.lock.txt`.

## Upload framing correction (8 September 2026)

The first emulator build sent JSON using Dart HttpClient's default chunked transfer. The Python endpoint required Content-Length and interpreted its absence as an empty recording. This caused the misleading “Recording is too large or empty” error before inference. The original Python-client API smoke check and mocked Flutter screen tests missed this cross-language contract mismatch.

The shared Dart request method now encodes JSON to UTF-8 bytes, sets their exact byte length, and submits those bytes for both assessment and review. The server distinguishes unsupported framing (411), an empty body (400), and a genuinely oversized body (413), while preserving the 900,000-byte limit. A new regression test sends uploads, retries, and reviews from the actual Dart service to the real Python HTTP handler with a lightweight fake acoustic engine. It failed before the fix and passed afterward. A valid 64,044-byte WAV also completed real GPU inference through the Dart client after the fix.

Post-fix validation: clean Flutter analysis, 302 Flutter tests, 16 Python tests, and a successful configured APK build. The updated APK was installed in the emulator and the Python service restarted with the corrected request validation. Existing user recordings and reviews were preserved; only the generated reproduction-test recording was removed.

The published paper reports 0.21% average error across its phoneme/sifat output levels on expert recordings and 75.8% Tajweed F1 on its 159-sample learner-error benchmark. Those are research-system metrics, not an established accuracy percentage for this pinned checkpoint's isolated-letter integration. Training uses expert male reciters, and the error benchmark covers one verse with one annotator. The model card does not supply an independent child-Qaida evaluation. No near-perfect accuracy claim is justified for our app.
