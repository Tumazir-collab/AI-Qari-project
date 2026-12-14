# Recording noise advice

The result card shows sound match inside its bar, saved attempts to pass, and a
separate background-noise percentage with a short description of audible sounds.
Noise advice never changes pronunciation passing, attempt counts, rewards or
completion. Reopening uses the saved result. Historical results are not backfilled.

## Gemini replacement, 15 October 2026

The first WebRTC VAD + DSP implementation required 0.3 seconds of background
outside detected speech and its transition guard. All four reported phone clips
had only 0–0.08 seconds available, so they correctly showed no measurement. A
synthetic test also showed stronger noise could make VAD classify every frame as
speech. This approach was a poor fit for short push-to-talk readings.

The user authorized testing the four stored recordings with Gemini, supplying a
key for server use. The blind prompt did not include the user's quiet/noisy
labels. Gemini 3.5 Flash-Lite twice called the 28.11% and 55.89% recordings quiet;
it detected faint hiss on the 41.56% recording. Low thinking did not resolve the
55.89% miss. Gemini 3.8 Flash detected more but returned six 503 errors across
twelve comparison calls. Gemini 3.6 Flash was selected:

| Sound match in screenshot | Gemini 3.6 noise score in successful calls | Description |
| --- | --- | --- |
| 100% | 0, 0 | No noticeable background noise |
| 28.11% | 25 | Faint background voices |
| 41.56% | 25, 22 | Faint background voices |
| 55.89% | 25, 25 | Faint handling noise / hiss |

Successful phone calls took approximately 2.6–3.6 seconds. One first-pass phone
call and one synthetic control returned 503. These observations support a small
presence-detection trial, not a general accuracy claim. The user's 28.11% label
was tentative, and specific noise sources have not had independent listening
verification. See [comparison evidence](evidence/gemini-noise-evaluation-2026-10-15.json).

## Service and UI contract

The private Modal worker is configured to send the validated WAV through
OpenRouter's `/api/v1/chat/completions`, retaining Gemini 3.6 Flash as
`google/gemini-3.6-flash`. The standard-library HTTPS client sends `input_audio`,
low reasoning effort and a strict JSON schema. Routing requires parameter support
and denies providers that collect request data. No new production package is needed.
The named Modal secret `ai-qari-openrouter-noise` supplies `OPENROUTER_API_KEY`; the previous Gemini
secret is retained for rollback.
The key must never enter Flutter configuration, assets, source, evidence or logs.
For local use, copy `services/pronunciation/.env.example` to its ignored `.env`
and set the server key there. `scripts/start_pronunciation_service.ps1` loads it
when the environment does not already contain the key.

The approved rollout completed on 16 October 2026. A direct paid request using
the supplied Baa clip returned HTTP 200 from `google/gemini-3.6-flash` through
Google AI Studio in 4.297 seconds, with a reported cost of $0.00073875 and valid
quiet-audio advice. The deployed private worker then checked the separate Bii
item through Muaalem, Zipformer and OpenRouter in 3.765 seconds, and cached retry
recovered the same advice. CUDA health confirmed all 782 references. These tests
verify transport and response handling, not calibrated pronunciation/noise accuracy.
See [the direct call](evidence/openrouter-audio-live-2026-10-16.json) and
[the hosted call](evidence/takhti7-openrouter-modal-live-2026-10-16.json).

Audio is validated before the request. Noise runs alongside pronunciation in a
worker thread. Requests use a ten-second timeout budget, bounded response size,
and at most one retry for 502/503/504 within the remaining budget. Quota, auth and
timeout failures do not loop. Noise failure preserves the pronunciation result.
The local review cache saves the result and noise response once when recording
persistence is enabled. Hosted workers keep recording persistence disabled;
saved lessons use Supabase claim/finalization idempotency, and the diagnostic
gateway now has a shared ten-minute successful-response cache. Neither hosted
worker recordings nor request audio in the gateway cache are retained.
The existing authenticated gateway and Supabase raw
payload save it without schema or Edge Function changes. Existing microphone
enhancement settings are preserved.

The local 29 October concurrency refinement releases the model lock after
Muaalem/Zipformer finish, before waiting for optional noise advice or its worker
shutdown. Each recording keeps a separate lock through lookup and save, so
local duplicate retries and comparison upgrades remain atomic. In-flight lock
entries are removed after their last waiter; admission and queue timeouts stay
bounded. Tests block a fake noise provider and verify another learner can begin
recognition, models never overlap, duplicate local inference runs once, and model
failures release the lock. The Python service was deployed to Modal on 29 October
2026 as app version 9, tag `p2-reliability-v11`, with service revision
`catalog-model-comparison-v11`. Proxy authentication and the existing L4 GPU
configuration remain enabled. Authenticated runtime health could not be verified:
Modal reported L4 scheduling capacity unavailable and zero runners after more
than ten minutes. The health probe was stopped; the deployed app remains version
9. No live audio/provider or physical-device performance trial was performed.
Deployment evidence is in `build/p2-release-20261029/worker-deployment.json`.

```json
{
  "status": "ok",
  "method": "gemini-audio-v1",
  "model": "google/gemini-3.6-flash",
  "noise_score": 25,
  "noise_level": "low",
  "has_background_noise": true,
  "noise_types": ["other_voices"],
  "description": "Possible background voices."
}
```

The model returns an integer 0–100, up to three sound categories, and at most
100 characters of description. Invalid, incomplete or oversized responses are
unavailable, never a fabricated zero. `uncertain` carries a null score. The UI
shows the requested percentage and description without an AI/estimate footer;
missing advice shows Not available. Existing WebRTC measurements remain readable.

## Limits

The percentage is a subjective severity index, not measured SNR, the proportion
of noisy time, or a probability. Bands remain low below 30, moderate 30–64 and
high 65–100 in saved metadata. Any positive score indicates detected noise.
The prompt excludes the foreground reader's Arabic sounds, breaths and
pronunciation mistakes, and asks for cautious descriptions of ambiguous sources.

Severity is not calibrated: an added-hiss control at 10 dB SNR scored 75 while
the stronger 0 dB control scored 55. The percentage therefore must not be used
as an objective measurement or a learning gate. A larger independently labelled
phone set is required for calibrated severity and reliable source accuracy.
Microphone suppression can also remove sounds before either detector sees them.
The generic Modal synthetic smoke verifies transport, JSON and recovery, not
perceptual calibration. Physical-device interaction remains a separate check.

Sources: [Gemini 3.6 Flash on OpenRouter](https://openrouter.ai/google/gemini-3.6-flash),
[audio inputs](https://openrouter.ai/docs/guides/overview/multimodal/audio),
[structured outputs](https://openrouter.ai/docs/guides/features/structured-outputs).
