# AI.QARI

Flutter app for Noorani Qaida lessons. Sign-in and saved progress use Supabase. Saved pronunciation assessments use Muaalem and Zipformer hosted on Modal through authenticated Supabase functions. A sound match from either model allows completion; neither model returns a percentage accuracy score.

The deployed OpenAI Decisions trial scores each usable recognizer output separately in one request and displays the higher sound-match score, with a 70% pass threshold and green/yellow/red feedback. Exact matches and the temporary Thaa/Seen and Yeh-form exceptions bypass OpenAI. Android app version 8024 supports this backend update; see [configuration and validation](docs/modal-assessment-migration.md#separate-model-scores-14-october-2026).

## What you need

- [Flutter](https://docs.flutter.dev/install) with Dart 3.9 or newer
- Android Studio, or at least Android Platform Tools so `adb` works
- A phone with USB debugging turned on
- For pronunciation checks: [uv](https://docs.astral.sh/uv/getting-started/installation/) and an internet connection for the first model download

An NVIDIA GPU is optional. Without one, the model runs on the CPU and is slower.

Check the tools:

```powershell
flutter doctor
adb version
uv --version
```

## 1. Project setup

Open PowerShell in this folder.

```powershell
copy .env.example .env
flutter pub get
```

Edit `.env` and set:

- `SUPABASE_URL`
- `SUPABASE_PUBLISHABLE_KEY`

Use the project’s publishable key only. Do not put a service-role key, database password, or Modal proxy credential in `.env`. The app reads this file through `--dart-define-from-file=.env`.

## 2. Connect the phone

On the phone: **Settings → Developer options → USB debugging**. Plug it in with a data cable and accept the “Allow USB debugging” prompt.

```powershell
adb devices
flutter devices
```

The phone should appear as `device`, not `unauthorized`. If several phones are plugged in, use the id from `flutter devices` in the commands below (`-d PHONE_ID`).

## 3. Start the app (USB debugging)

This is the normal lesson app. It does not download or run the pronunciation model.

```powershell
flutter run --dart-define-from-file=.env
```

Flutter installs the debug build, opens AI.QARI, and keeps the debugger attached. Leave this window open. Press `r` to hot reload and `R` to hot restart. Press `q` to quit.

AI.QARI plays its full animations by default, including when Android animations are turned off. For still character poses and shorter transitions, open the parent **Settings → On this device → Reduce motion**. The choice applies immediately and is saved on that device.

Changing a `--dart-define` value needs a full stop and `flutter run` again. Hot reload does not pick up those flags.

## 4. Hosted pronunciation checks

Supplied reference recordings for every item in Takhtis 1–7, 9 and 10 are bundled for
offline preview and Hear playback: 642 clips total. See [recording coverage and
source mapping](docs/recorded-reference-audio.md). Model assessment still needs
an internet connection when using the hosted service.

Muaalem and Zipformer are hosted on Modal. Sign in with your existing parent
account and use an internet connection; no computer model process or USB port
forwarding is needed. Modal credentials stay in Supabase Edge Function secrets, outside the app. Normal lessons need no review flags; the following command enables the optional development review UI.

```powershell
flutter run --dart-define-from-file=.env --dart-define=QAIDA_PRONUNCIATION_CHECK=true --dart-define=QAIDA_MODEL_HOSTED=true --dart-define=QAIDA_MODEL_COMPARISON=true
```

Normal lessons save paired model feedback and award progress when either model matches. Development review remains separate from saved lesson progression. Hosted review recordings
and labels are temporary. See [hosting setup](docs/modal-model-hosting.md).

## Optional local pronunciation service

Use `QAIDA_MODEL_HOSTED=false` for the local/USB workflow below.

The model is [obadx/muaalem-model-v3_2](https://huggingface.co/obadx/muaalem-model-v3_2), pinned revision `01a1ef9fbe40d144ef845101e89ff924aed3fef5`. The first run downloads several gigabytes into `build/pronunciation-model-cache`. Later starts reuse that cache.

**Terminal 1.** Keep this window open for the whole test.

```powershell
.\scripts\start_pronunciation_service.ps1 -Install
```

`-Install` is required the first time, and again after the Python packages change. It creates `build/pronunciation-venv`, installs PyTorch and the locked requirements, then starts the service. The service prints `Loading pinned Quran Muaalem model...` and downloads the weights if `model.safetensors` is not already in the cache. Wait until that window prints `Ready on http://127.0.0.1:8765`. A ready service answers `/health` with `service_version` `local-model-comparison-v6`.

Next time, start it without installing again:

```powershell
.\scripts\start_pronunciation_service.ps1
```

**Terminal 2.** Forward the phone to the model, then run the app with the check turned on.

```powershell
adb reverse tcp:8765 tcp:8765
flutter run --dart-define-from-file=.env --dart-define=QAIDA_PRONUNCIATION_CHECK=true --dart-define=QAIDA_MODEL_HOSTED=false
```

`adb reverse` must be run again after every unplug. Keep the USB cable connected and keep Terminal 1 open. The phone has no copy of the model.

`QAIDA_PRONUNCIATION_CHECK` shows the optional Takhti 1 pronunciation check. Saved normal lessons always use the hosted paired assessment backend. Developer access is account-specific: `tzay9002@gmail.com` has all Takhtis unlocked and can inspect both model outputs. Other accounts keep normal progression and see the word and sound-match percentage. The former `QAIDA_REVIEW_MODE` flag no longer grants access. Developer preview checks do not save mastery or rewards.

For optional side-by-side Muaalem / Zipformer results, start the service with `-CompareZipformer` and add `--dart-define=QAIDA_MODEL_COMPARISON=true` to the review build. Zipformer requires approved Hugging Face access and remains a local experimental comparison. See [comparison setup and limitations](docs/takhti1-10-lesson-model-review.md#optional-muaalem--zipformer-comparison).

On Login or Learn, open **Takhti 1 pronunciation check** when the check flag is on. Record, then stop. The result is **match**, **different**, or **uncertain**. It is not a score.

## One-command phone install

If a configured debug APK is already at `build/app/outputs/flutter-apk/app-debug.apk`, this starts the model, installs the APK, forwards the USB port, and launches the app:

```powershell
.\RUN-PRONUNCIATION-PHONE.cmd
```

Build that APK first when it is missing:

```powershell
flutter build apk --debug --dart-define-from-file=.env --dart-define=QAIDA_PRONUNCIATION_CHECK=true --dart-define=QAIDA_MODEL_HOSTED=false
```

The APK path is `build/app/outputs/flutter-apk/app-debug.apk`.

## If something fails

| What you see | What to do |
|---|---|
| `unauthorized` in `adb devices` | Unlock the phone and accept the USB debugging prompt. |
| No phone listed | Use a data cable, enable USB debugging, then run `adb devices` again. |
| App opens with a missing-config message | Fill `.env`, then run `flutter run` again with `--dart-define-from-file=.env`. |
| Pronunciation check cannot connect | Model window must still be running. Run `adb reverse tcp:8765 tcp:8765` again. |
| Port 8765 is owned by an older service | Close that PowerShell window, then start `.\scripts\start_pronunciation_service.ps1` again. |
| First model start stops or stalls | Check the model window and your connection, then run the start script again. A finished cache is reused. |

For the Modal-only database change and development reset, see [migration and rollout](docs/modal-assessment-migration.md).
