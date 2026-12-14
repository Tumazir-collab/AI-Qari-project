# Modal model hosting

## Current configuration, 29 October 2026

The worker prefers L4 with an A10 fallback, approved by the user after live L4 scheduling delays caused the assessment gateway's 110-second request to time out. Minimum and buffer remain zero, maximum four, with a 300-second idle window. Both GPU types use the same pinned models and CUDA/bfloat16 inference; there is no automatic CPU fallback. A10 has a higher per-second GPU rate. The next assessment after scale-down still needs a cold start. Earlier one-warm-worker and 60-second idle settings below are historical.

Use the exact URL printed by the current Modal deployment when configuring the Supabase gateway. A recreated app can receive a regional URL; the configuration script now requires this URL instead of silently reusing a hardcoded endpoint. On 29 October the new endpoint is `https://tumazir--ai-qari-pronunciation-review-web.us-east.modal.run`. Both Edge Functions read the shared `MODAL_PRONUNCIATION_URL` secret; their source does not need redeployment for an endpoint-only change.

A deployment completing is not a successful runtime check. Before describing pronunciation as verified for a release, require authenticated `/health` to report CUDA and both models ready, then run a supplied reference recording through `/assess` and require a valid Muaalem result and Zipformer `status: ok`. Preserve existing learning records and report any capacity timeout explicitly.


This first deployment is a private model-review endpoint. It reuses the existing
Muaalem and Zipformer evaluators and their pinned model revisions. Results remain
experimental and do not grant mastery or rewards.

## Local setup

The Modal SDK is isolated in `build/modal-venv`; the model environment is unchanged.
Credentials are stored in the user's Modal configuration, outside the repository.
The active profile is `tumazir`. Rotate any API token shared in chat.

The deployment uploads only five service source/reference files and the three
already acquired Zipformer files from
`build/pronunciation-model-cache/zipformer-v3-3da514fc`. It never uploads `.env`,
local recordings, SQLite data, or the entire repository. Missing Zipformer files
must be acquired with approved Hugging Face access before deployment; this script
does not accept model access conditions.

The 15 October result-card extension includes CPU-only WebRTC VAD + DSP noise
advice in the existing assessment response. It adds no separate endpoint or GPU
model. See [noise estimation](background-noise.md) for the provisional severity
scale, insufficient-audio behavior and required device calibration.

## Deploy or update

The current deployment prefers L4 with an A10 fallback; payment setup is complete. For an explicit CPU
deployment, set `$env:QAIDA_MODAL_GPU = 'cpu'` before the command below and pass
`--expected-device cpu` to the smoke test. Use `L4,A10` for the approved fallback order, or `L4` to explicitly restrict the worker to L4.
The service checks its configured device and never silently falls back.

From the repository root:

```powershell
$env:PYTHONUTF8 = '1'
$env:QAIDA_MODAL_GPU = 'L4,A10'
& .\build\modal-venv\Scripts\python.exe -m modal deploy services/pronunciation/modal_app.py --profile tumazir
```

This creates the `ai-qari-pronunciation-review` app and `ai-qari-model-cache`
volume, builds the Linux runtime, uploads approximately 263 MB of Zipformer
weights, and returns an HTTPS URL. The first authenticated request downloads
Muaalem's pinned weights and loads both models. Muaalem uses CUDA; Zipformer
uses CPU. Maximum containers is four, with zero minimum/buffer containers and a 300-second
idle scale-down window. GPU time, builds, and storage may incur Modal charges.
Cold starts may exceed the assessment gateway's 110-second timeout under different
download/network conditions; warm-up should happen through the trusted gateway.

## Verify privately

The setup created a proxy token named `ai-qari-model-review`; its credentials are
stored in `~/.config/ai-qari/modal-proxy.json`, outside the repository.
Run the synthetic-audio smoke test after deployment:

```powershell
& .\build\modal-venv\Scripts\python.exe services/pronunciation/smoke_modal.py https://YOUR-ENDPOINT.modal.run
```

It verifies authentication, both models, cached retry, changed-audio rejection,
review saving, and browser-origin rejection. The non-secret report is saved in
`build/modal-smoke-result.json`. Synthetic audio tests infrastructure, not accuracy.

Create a Modal **Proxy Token** in the dashboard (separate from the account API
token). Keep it on the trusted test client or backend. Authenticate HTTP requests
with `Modal-Key` and `Modal-Secret` headers. The endpoint has
`requires_proxy_auth=True`; an unauthenticated `/health` request must return 401.

Authenticated `/health` must report `device: cuda` and `zipformer.ready: true`.
Send a mono 16 kHz, 16-bit PCM WAV to `/assess` using the existing JSON shape:
`attempt_id`, `item_id`, `audio_base64`, and `compare_zipformer: true`.
Verify both models return results, retry the same UUID/audio within the same
container, and verify changed audio under that UUID is rejected.

Recordings, retry records, and `/review` labels are **ephemeral** in this hosted
review deployment and disappear when its container restarts or scales to zero.
The persistent volume contains model weights only. Use the local service for
durable teacher-review collection until hosted result storage is implemented.

## Authenticated Flutter integration

Flutter uses the deployed Supabase `model-pronunciation` gateway by default.
It verifies the parent's session with Supabase Auth, accepts only bounded
`health`, `assess`, and `review` requests, and keeps Modal proxy credentials in
server secrets. Recording UUIDs are scoped to the verified parent before reaching
Modal. The gateway never writes mastery or rewards and never accepts a client
supplied upstream URL. Browser requests use the gateway's CORS handling; the
private Modal endpoint continues to reject browser origins.

Configure the three gateway secrets with `scripts/configure_modal_gateway.ps1 -Endpoint <URL printed by Modal>`,
then deploy only this function:

```powershell
npx --yes supabase functions deploy model-pronunciation --project-ref gfqzpfcxjkvfubaauzvx --use-api
```

`verify_jwt=true` remains enabled, with an additional `auth.getUser` check in the
handler. Modal fetches time out after 110 seconds; the app allows 125 seconds.
The gateway preserves client attempt UUIDs in responses and forwards model
errors without exposing private proxy credentials.

Build the hosted review APK with public client configuration only:

```powershell
flutter build apk --release --no-pub --target-platform android-arm64 --build-number=2002 --dart-define-from-file=.env --dart-define=QAIDA_PRONUNCIATION_CHECK=true --dart-define=QAIDA_MODEL_HOSTED=true --dart-define=QAIDA_REVIEW_MODE=true --dart-define=QAIDA_MODEL_COMPARISON=true
```

For the existing local/USB workflow, explicitly set `QAIDA_MODEL_HOSTED=false`.
Model hosting and authentication do not establish pronunciation accuracy.

## Stop and resume model compute

To stop the deployed app and terminate its model containers:

```powershell
$env:PYTHONUTF8 = '1'
& .\build\modal-venv\Scripts\python.exe -m modal app stop ai-qari-pronunciation-review --yes --profile tumazir
```

Resume by running the L4 deploy command above. Deployment itself does not invoke
the model. Zero minimum/buffer containers avoids warm standby; at most one
container handles inference and scales down after 30 idle seconds. The model
cache is retained across stops. Stored weights/build images may still incur
storage charges. Health calls and smoke tests wake the model container, so avoid
scheduled polling while it is idle.

## Verified deployment, 4 October 2026

Endpoint: `https://tumazir--ai-qari-pronunciation-review-web.modal.run`

[Modal deployment dashboard](https://modal.com/apps/tumazir/main/deployed/ai-qari-pronunciation-review)

The live synthetic-audio smoke test passed: unauthenticated access returned 401;
Muaalem reported CUDA; Zipformer was ready on CPU; paired inference, same-recording
cached retry, changed-audio UUID rejection, review saving, and browser-origin
rejection all passed. The initial authenticated health request took 53.454 seconds
including first model download/startup. First synthetic inference took 3.935
seconds for Muaalem and 0.177 seconds for Zipformer. These measurements establish
transport and runtime behavior, not pronunciation accuracy or sustained latency.
All 74 local Python checks also passed after the hosted path fixes.

The authenticated Supabase gateway also passed a live test: sign-in, CUDA health,
both models, cached retry, changed-audio rejection, and review saving. Its temporary
test login was removed. `services/pronunciation/smoke_gateway.py` can repeat this
check; it creates and removes a temporary login using server credentials held
only in memory. The report is `build/modal-gateway-smoke-result.json`.

All 45 focused Flutter checks passed with hosted/review/comparison flags enabled
and disabled; Flutter analysis, Deno type checking, lint, and both gateway tests
passed. The APK at `output/apk/AI-QARI-hosted-model-review-arm64-2026-10-04.apk`
has version code 2002, above the previous maximum 2001, and uses the same existing
debug signing certificate. APK signature and 16 KiB alignment checks passed;
the ARM64 Flutter runtime is present and no private Modal credentials were found
in its native libraries or Flutter assets. This is an internal review build.
No Android device was connected for microphone validation or installation.

Modal imports the deployment module from `/root`, not the local repository tree.
Local uploads are guarded with `modal.is_local()`, and cache-root traversal uses
parent chaining so imports work at both locations.

References: [Modal web servers](https://modal.com/docs/sdk/py/latest/web_server),
[proxy authentication](https://modal.com/docs/guide/webhook-proxy-auth), and
[model volumes](https://modal.com/docs/guide/volumes).

## Gemini recording noise advice through OpenRouter, 16 October 2026

The worker source now requires `OPENROUTER_API_KEY` in the named secret
`ai-qari-openrouter-noise`, available only to the Modal worker. The deployed worker's
health response reports `noise_method=gemini-audio-v1` and
`noise_model=google/gemini-3.6-flash`. Noise advice runs
alongside the two recognizers and is cached with the recording. Model/source
validation failures preserve pronunciation and show no noise percentage. GPU,
container limits, authenticated gateway, storage and learning rules are unchanged.
See [comparison, configuration and calibration limits](background-noise.md).
The worker and its 782-item model-reference file were deployed on 16 October
2026, together with the OpenRouter secret. The Takhti 7 catalog migration is
applied and verified. CUDA health, a real Bii recording through both recognizers
and OpenRouter, missing-auth rejection and cached retry passed. The previous
Gemini secret remains available for rollback. Use the updated client build with
the separate vowel items. See [live evidence](evidence/takhti7-openrouter-modal-live-2026-10-16.json).
