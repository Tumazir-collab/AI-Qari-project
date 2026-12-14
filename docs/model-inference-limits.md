# Diagnostic pronunciation limits

The `model-pronunciation` Edge Function uses shared PostgreSQL admission rather
than per-process counters. Each active parent has these limits:

| Limit | Default |
| --- | ---: |
| Gateway requests per one-minute window | 20 |
| Gateway requests per UTC day | 600 |
| Diagnostic assessment starts per UTC day | 200 |
| Concurrent upstream calls | 2 |
| Abandoned-call lease | 3 minutes |
| Successful identical-request cache | 10 minutes |

These conservative diagnostic limits preserve ordinary parent health/warm-up
calls. Normal saved lesson assessments use `assess-recitation`, its existing
attempt leases and completion rules; they do not consume this diagnostic budget.
The minute window begins with the parent's first admitted request. UTC day
boundaries are explicit and independent of device/server local time.

Admission runs after request validation, scopes all state to verified `auth.uid()`,
and checks the existing active-session guard. Counters and leases are serialized
per parent across Edge workers. A repeated in-flight request returns `429` before
upstream work. Successful identical requests reuse the saved result without GPU
or Decisions calls; changing the recording/item/comparison payload for the same
ID returns `409` during the cache window. Cache keys are parent-specific.

Only the Edge Function's service-role completion call can save trusted responses
or release an issued lease. Parents cannot forge cached assessment responses.
Completion runs on success and failure; if persistence fails, the lease expires
after three minutes, longer than the 110-second upstream timeout. Failures do not
cache a grade, and subsequent attempts still consume their inference budget.

No audio or request body is stored in either budget table. Successful response
JSON and a SHA-256 request fingerprint provide bounded retry recovery. Expired
records are pruned when that parent next calls the gateway and by the existing
periodic audio-cleanup worker, including for dormant parents. The expiry index
keeps that cleanup bounded to expired records. A cold worker or another Edge
instance shares the same database limits and cache.

## Local validation and rollout

Run `node tool/test_model_inference_limits.mjs` for isolated PostgreSQL tests and
the existing Deno tests in `supabase/functions/model-pronunciation` for handler
validation, limit denial, caching, payload changes and failure completion.

Apply the additive `model_inference_limits` migration before deploying the Edge
Function. The function requires its standard server-only
`SUPABASE_SERVICE_ROLE_KEY` for trusted completion. A missing guard, migration,
or server key fails closed with `503`; it never silently disables limits.

Deployed to the existing project on 29 October 2026 as `model-pronunciation` v9,
after applying `20261029120440_model_inference_limits`. Hosted source matches the
local dependency files; JWT verification, database permissions, table RLS and
the existing periodic cleanup hook were verified. Anonymous invocation returns
401. Live authenticated quota exhaustion and provider/audio trials were not run.

The defaults are operational safeguards, not measured capacity guarantees.
Review actual family counts and provider usage before changing them. Existing
provider, worker-admission and per-attempt learning limits remain authoritative.
