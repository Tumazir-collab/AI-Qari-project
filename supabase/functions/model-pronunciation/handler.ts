const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const limit = 900000;
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const json = (
  body: unknown,
  status = 200,
  headers: Record<string, string> = {},
) =>
  new Response(JSON.stringify(body), {
    status,
    headers: {
      ...cors,
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
      ...headers,
    },
  });

async function readBody(req: Request): Promise<Record<string, unknown>> {
  const reader = req.body?.getReader();
  if (!reader) throw new Error("empty");
  const chunks: Uint8Array[] = [];
  let size = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.length;
    if (size > limit) {
      await reader.cancel();
      throw new RangeError("size");
    }
    chunks.push(value);
  }
  const bytes = new Uint8Array(size);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.length;
  }
  const body = JSON.parse(new TextDecoder().decode(bytes));
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    throw new Error("object");
  }
  return body;
}

// Clients choose attempt IDs independently for each parent.
export async function scopedAttempt(
  parent: string,
  attempt: string,
): Promise<string> {
  const hash = new Uint8Array(
    await crypto.subtle.digest(
      "SHA-256",
      new TextEncoder().encode(
        `ai-qari-review:${parent}:${attempt.toLowerCase()}`,
      ),
    ),
  );
  hash[6] = (hash[6] & 0x0f) | 0x50;
  hash[8] = (hash[8] & 0x3f) | 0x80;
  const hex = Array.from(
    hash.slice(0, 16),
    (b) => b.toString(16).padStart(2, "0"),
  ).join("");
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${
    hex.slice(16, 20)
  }-${hex.slice(20)}`;
}

export function createHandler(input: {
  authenticate: (req: Request) => Promise<string | null>;
  reserve: (
    req: Request,
    action: string,
    requestId: string,
    fingerprint: string,
  ) => Promise<{
    status: string;
    lease_token?: string;
    response?: { status: number; body: any };
  }>;
  finish: (
    parent: string,
    lease: string,
    response: { status: number; body: any } | null,
  ) => Promise<void>;
  upstreamUrl: string;
  proxyKey: string;
  proxySecret: string;
  fetcher?: typeof fetch;
  scoreAssessment?: (raw: any, itemId: string) => Promise<any>;
}) {
  return async (req: Request): Promise<Response> => {
    if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
    if (req.method !== "POST") {
      return json({ error: "Method not allowed." }, 405);
    }
    if (!req.headers.get("Authorization")?.startsWith("Bearer ")) {
      return json({ error: "Sign in to check your pronunciation." }, 401);
    }
    let parent: string | null = null;
    let lease: string | undefined;
    let cachedResponse: { status: number; body: any } | null = null;
    try {
      parent = await input.authenticate(req);
      if (!parent) {
        return json(
          { error: "Sign in again to check your pronunciation." },
          401,
        );
      }
      if (!input.upstreamUrl || !input.proxyKey || !input.proxySecret) {
        return json({
          error: "The hosted pronunciation service is not configured.",
        }, 503);
      }
      let body: Record<string, unknown>;
      try {
        body = await readBody(req);
      } catch (error) {
        return json({
          error: error instanceof RangeError
            ? "Recording is too large."
            : "Invalid recording request.",
        }, error instanceof RangeError ? 413 : 400);
      }
      const action = body.action;
      if (action !== "health" && action !== "assess" && action !== "review") {
        return json({ error: "Unsupported pronunciation action." }, 400);
      }
      const payload: Record<string, unknown> = {};
      if (action !== "health") {
        if (
          typeof body.attempt_id !== "string" || !uuid.test(body.attempt_id)
        ) {
          return json({ error: "A valid recording ID is required." }, 422);
        }
        payload.attempt_id = await scopedAttempt(parent, body.attempt_id);
        if (action === "assess") {
          if (
            typeof body.item_id !== "string" || body.item_id.length > 160 ||
            !body.item_id ||
            typeof body.audio_base64 !== "string" || !body.audio_base64 ||
            (body.compare_zipformer !== undefined &&
              typeof body.compare_zipformer !== "boolean")
          ) {
            return json({ error: "Invalid recording request." }, 422);
          }
          payload.item_id = body.item_id;
          try {
            const audio = atob(body.audio_base64);
            if (!audio.length) throw new Error("empty");
            payload.audio_base64 = btoa(audio);
          } catch {
            return json({ error: "Invalid recording request." }, 422);
          }
          payload.compare_zipformer = body.compare_zipformer ?? false;
        } else {
          if (
            !["correct", "incorrect", "unsure"].includes(
              String(body.tester_verdict),
            )
          ) {
            return json({ error: "Invalid review." }, 422);
          }
          payload.tester_verdict = body.tester_verdict;
        }
      }
      const fingerprint = Array.from(
        new Uint8Array(
          await crypto.subtle.digest(
            "SHA-256",
            new TextEncoder().encode(JSON.stringify(payload)),
          ),
        ),
        (byte) => byte.toString(16).padStart(2, "0"),
      ).join("");
      const requestId = action === "health"
        ? crypto.randomUUID()
        : action === "review"
        ? await scopedAttempt(
          parent,
          `${body.attempt_id}:${body.tester_verdict}`,
        )
        : String(body.attempt_id);
      let admission;
      try {
        admission = await input.reserve(req, action, requestId, fingerprint);
      } catch {
        return json({
          error:
            "Pronunciation limits could not be checked. Please retry shortly.",
        }, 503);
      }
      if (admission.status === "limited") {
        return json(
          {
            error:
              "Too many pronunciation requests. Please wait before retrying.",
          },
          429,
          { "Retry-After": "60" },
        );
      }
      if (admission.status === "conflict") {
        return json({
          error:
            "This recording ID belongs to another recording. Make a new recording.",
        }, 409);
      }
      if (admission.status === "cached" && admission.response?.status === 200) {
        return json(admission.response.body, admission.response.status);
      }
      if (admission.status !== "admitted" || !admission.lease_token) {
        return json({
          error:
            "Pronunciation limits could not be checked. Please retry shortly.",
        }, 503);
      }
      lease = admission.lease_token;
      const upstream = await (input.fetcher ?? fetch)(
        `${input.upstreamUrl.replace(/\/$/, "")}/${action}`,
        {
          method: action === "health" ? "GET" : "POST",
          headers: {
            "Content-Type": "application/json",
            "Modal-Key": input.proxyKey,
            "Modal-Secret": input.proxySecret,
          },
          body: action === "health" ? undefined : JSON.stringify(payload),
          redirect: "error",
          signal: AbortSignal.timeout(110000),
        },
      );
      if (
        upstream.status >= 500 || upstream.status === 401 ||
        upstream.status === 403
      ) {
        return json({
          error: "The model service is unavailable. Retry this recording.",
        }, 503);
      }
      let result = await upstream.json();
      if (action === "assess" && upstream.ok) {
        if (
          result.item_id !== body.item_id ||
          result.attempt_id !== payload.attempt_id
        ) {
          return json({
            error:
              "The model returned a mismatched recording. Retry the check.",
          }, 502);
        }
        if (input.scoreAssessment) {
          result = await input.scoreAssessment(result, String(body.item_id));
        }
        result.attempt_id = body.attempt_id;
      }
      if (upstream.status === 200) {
        cachedResponse = { status: 200, body: result };
      }
      return json(result, upstream.status);
    } catch (error) {
      const timeout = error instanceof DOMException &&
        (error.name === "TimeoutError" || error.name === "AbortError");
      return json({
        error: timeout
          ? "The model is taking longer to start. Retry this recording."
          : "The pronunciation check could not finish. Retry this recording.",
      }, timeout ? 504 : 502);
    } finally {
      if (parent && lease) {
        try {
          await input.finish(parent, lease, cachedResponse);
        } catch {
          // The lease expires if persistence fails.
          console.error("Pronunciation request completion could not be saved.");
        }
      }
    }
  };
}
