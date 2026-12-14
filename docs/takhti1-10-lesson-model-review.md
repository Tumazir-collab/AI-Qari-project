# Takhti 1–10 model checks in development review

Hosted checks now use the authenticated Supabase `model-pronunciation` gateway
by default. See [Modal hosting](modal-model-hosting.md). The local/USB instructions
below require `QAIDA_MODEL_HOSTED=false`. Hosted review requires a parent login;
recordings and labels are temporary and results never grant mastery or rewards.

The regular hold-to-speak action sends recordings from all ten Takhtis to the loopback Quran Muaalem service when `QAIDA_PRONUNCIATION_CHECK=true`. The service decodes the learner recording without conditioning it on the selected item, then compares its phonemes with a provisional target derived from the canonical spoken reference. All 782 active items have a reference in `services/pronunciation/takhti_1_10_references.json`; a Flutter test checks that file against the lesson catalog. The model check does not require the Azure spoken-example endpoint.

With `QAIDA_REVIEW_MODE=true`, all 782 words are selectable from the lesson page or any Learn preview, even before mastery. The review build pauses Azure example playback and online assessment for these visits. **Done** closes a word after its model result. It never saves mastery, rewards, or a lesson completion. Standard builds retain the existing Azure lesson flow and locked progression.

The local model result is **match**, **different**, or **uncertain**, with no pronunciation percentage. The lesson card shows **Model heard** and **Target sounds** in Arabic phonetic notation, as in the original first-ten check. This is the model's sound estimate, not a word-for-word transcript. The model has not been calibrated on these Qaida exercises, and generated text targets still need teacher review. Takhti 7 checks only the selected standing vowel for each individual item. Takhti 9 word 8 retains its exact marks but has no defensible automated phonetic target yet, so its model result is always **uncertain** rather than a fabricated match. All 782 words still receive real acoustic inference.

For a USB-connected Android phone, start `scripts/start_pronunciation_service.ps1`, run `adb reverse tcp:8765 tcp:8765`, and build/install a configured debug APK:

```powershell
flutter build apk --debug --no-pub --dart-define-from-file=.env --dart-define=QAIDA_PRONUNCIATION_CHECK=true --dart-define=QAIDA_REVIEW_MODE=true --dart-define=QAIDA_MODEL_HOSTED=false
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

Keep the computer, service, and USB connection running during review. The `/health` response should report `service_version: local-model-comparison-v6`, `lesson_item_count: 782`, and `lesson_takhtis: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]`; restart an older service before testing. The mobile app still has no standalone model. No database migration or Edge Function deployment is needed for this review path.

Before model verdicts can control progress, the system needs teacher-labeled child recordings for validation, trusted reference audio for each exercise, calibrated pass criteria, and a server-side route that verifies and stores model results without trusting a value sent by the phone.

On 26 September, the phone reached the CUDA model service through `adb reverse`, but Supabase `synthesize-reference` returned HTTP 500 and a new Azure assessment ended as interrupted. The development review build pauses both Azure paths while the model is checked. The hosted assessment still needs its Edge Function log to distinguish a key, region, quota, or provider error. The local model result remains review-only.

## Optional Muaalem / Zipformer comparison

Run the same recording through both models in explicit review visits only:

```powershell
.\scripts\start_pronunciation_service.ps1 -CompareZipformer
flutter build apk --debug --no-pub --dart-define-from-file=.env --dart-define=QAIDA_PRONUNCIATION_CHECK=true --dart-define=QAIDA_REVIEW_MODE=true --dart-define=QAIDA_MODEL_COMPARISON=true --dart-define=QAIDA_MODEL_HOSTED=false
.\scripts\setup_pronunciation_phone.ps1 -CompareZipformer
```

The extra Flutter flag defaults to false. Even when true, ordinary assessed practice requests remain Muaalem-only. The first-ten pronunciation-check screen is also an explicit local review visit. Both cards show heard/target sounds and processing time; they never merge verdicts or save mastery/rewards. A failed comparison can retry the same recording without rerunning Muaalem. Starting the service without `-CompareZipformer` keeps the original single-model path.

Zipformer uses the publisher's v3 FP32 ONNX checkpoint (CPU), `tokens.txt`, and LICENSE at pinned revision `3da514fc833b22c902ee466a7710cf399896f2f0` of [Quran-Lab/zipformer_p-arabic-v3](https://huggingface.co/Quran-Lab/zipformer_p-arabic-v3). It requires approved Hugging Face access; accept conditions yourself and authenticate locally or supply `HF_TOKEN` securely through your environment. No token belongs in source or commands committed to the repository. Files are cached under ignored `build/pronunciation-model-cache`; the optional runtime is pinned in `requirements-zipformer.txt` and installed by the startup switch. Muaalem stays on CUDA when available. Both models load once and infer sequentially.

The adapter uses 16 kHz mono audio, 80-bin Kaldi fbank with a Povey window, and the ONNX cache/chunk metadata. CTC blank is token 250; collapse runs across chunk boundaries. Target conversion is lossless: harakat, doubled consonants and repeated madd symbols are retained. At the original 716-item revision, 700 items had at least one representable target; the other 16 still receive inference but return `uncertain`. Exact sound comparisons are experimental, and Zipformer posterior/margin evidence is not a learner-accuracy percentage or a calibrated pass criterion. Automatic pronunciation feedback can be wrong and does not replace a qualified teacher. The NPL-1.2 model license prohibits charging for the model or features it powers.

`/assess` accepts optional boolean `compare_zipformer` and adds `zipformer` alongside the existing Muaalem result. `/health` exposes comparison readiness/model/revision/device and safe startup errors. A stored Muaalem-only UUID can be upgraded using its verified saved WAV; tester labels and the baseline result remain intact. Non-comparison responses keep the original shape. Successful paired retries are cached; failed Zipformer runs can retry independently.

```powershell
build\pronunciation-venv\Scripts\python.exe services/pronunciation/review_report.py
```

The local report counts each model's outcomes, false matches/rejections relative to tester labels, and paired disagreements. Model agreement is not correctness. Teacher-labeled recordings are still required before claiming one model grades children more accurately.

### Verification on 3 October 2026

73 Python checks passed, including ordinary requests, startup/inference failures, UUID upgrades, changed-audio rejection, missing saved audio, target compatibility, CTC blank handling, and reports. All 48 focused Flutter checks passed with comparison both disabled and enabled; Flutter analysis found no issues. The debug comparison APK was built, installed on the connected Android phone, and tested with two new microphone recordings. Both results were saved against the same recording and both cards were visually checked on the phone. Muaalem returned `different` and then `match`; Zipformer returned `different` on both. This demonstrates the comparison flow, not either model's accuracy.

On this RTX 5080 laptop, three fresh dual-model checks of saved audio took 0.187–0.265 seconds end-to-end; Muaalem inference took 0.063–0.094 seconds and Zipformer CPU inference 0.063–0.140 seconds. The first new phone recording after startup took 0.797 seconds for Muaalem and 0.172 seconds for Zipformer; the next took 0.109 seconds each. The loaded service used approximately 1.65 GiB resident RAM and the GPU reported approximately 1.41 GiB used after inference. These are local observations, not hosted/mobile-runtime benchmarks. The existing 90-second response timeout was sufficient and remains unchanged.
