import { createHandler } from "./handler.ts";

function assert(value: unknown, message = "Assertion failed"): asserts value {
  if (!value) throw new Error(message);
}
const id = "46e3b58e-cf0d-463a-90c8-11b42d44e249";
const recording = {
  action: "assess",
  attempt_id: id,
  item_id: "takhti-1-alif-0",
  audio_base64: "YXVkaW8=",
};
const request = (body: unknown, auth = true) =>
  new Request("https://gateway.test", {
    method: "POST",
    headers: auth ? { Authorization: "Bearer session" } : {},
    body: JSON.stringify(body),
  });

Deno.test("review scoring uses verified model evidence, never client scores or foreign recording IDs", async () => {
  let scored = 0;
  let foreign = false;
  const handler = createHandler({
    authenticate: () => Promise.resolve("parent-a"),
    reserve: async () => ({
      status: "admitted",
      lease_token: crypto.randomUUID(),
    }),
    finish: async () => {},
    upstreamUrl: "https://models.modal.run",
    proxyKey: "private-key",
    proxySecret: "private-secret",
    fetcher: (async (_url, init) => {
      const body = JSON.parse(String(init?.body));
      return Response.json({
        ...body,
        attempt_id: foreign ? "foreign" : body.attempt_id,
        status: "ok",
        verdict: "different",
        expected_phonemes: "ثَاا",
        observed_phonemes: "سَاا",
      });
    }) as typeof fetch,
    scoreAssessment: async (raw, itemId) => {
      scored++;
      assert(raw.item_id === itemId && raw.decision === undefined);
      return { ...raw, decision: { status: "ok", score: 70 } };
    },
  });
  const response = await handler(
    request({ ...recording, decision: { score: 100 } }),
  );
  const result = await response.json();
  assert(
    response.status === 200 && result.decision.score === 70 &&
      result.attempt_id === id,
  );
  assert(scored === 1);
  foreign = true;
  assert((await handler(request(recording))).status === 502);
  assert(scored === 1, "Mismatched evidence must not be sent for scoring");
  assert((await handler(request(recording, false))).status === 401);
  assert(scored === 1, "Unauthenticated requests must not be scored");
});

Deno.test("authenticated gateway scopes attempts, bounds uploads, and keeps credentials private", async () => {
  let parent: string | null = "parent-a";
  const calls: {
    url: string;
    init: RequestInit;
    body: Record<string, unknown>;
  }[] = [];
  const handler = createHandler({
    authenticate: () => Promise.resolve(parent),
    reserve: async () => ({
      status: "admitted",
      lease_token: crypto.randomUUID(),
    }),
    finish: async () => {},
    upstreamUrl: "https://models.modal.run",
    proxyKey: "private-key",
    proxySecret: "private-secret",
    fetcher: ((url: string | URL | Request, init: RequestInit) => {
      const body = init.body ? JSON.parse(String(init.body)) : {};
      calls.push({ url: String(url), init, body });
      return Promise.resolve(
        Response.json({
          ready: true,
          attempt_id: body.attempt_id,
          item_id: body.item_id,
          mastery_eligible: false,
        }),
      );
    }) as typeof fetch,
  });
  assert((await handler(request(recording, false))).status === 401);
  parent = null;
  assert((await handler(request(recording))).status === 401);
  assert(calls.length === 0);
  parent = "parent-a";
  const response = await handler(
    request({
      ...recording,
      upstreamUrl: "https://attacker.test",
      parent_id: "other",
    }),
  );
  const data = await response.json();
  assert(response.status === 200 && data.attempt_id === id);
  assert(calls[0].url === "https://models.modal.run/assess");
  assert(calls[0].body.attempt_id !== id && !calls[0].body.parent_id);
  const first = calls[0].body.attempt_id;
  await handler(request(recording));
  assert(
    calls[1].body.attempt_id === first,
    "Retries must retain the scoped ID",
  );
  await handler(
    request({ action: "review", attempt_id: id, tester_verdict: "correct" }),
  );
  assert(
    calls[2].body.attempt_id === first,
    "Review must use the same scoped ID",
  );
  parent = "parent-b";
  await handler(request(recording));
  assert(
    calls[3].body.attempt_id !== first,
    "Another parent must get a different ID",
  );
  assert(
    (calls[0].init.headers as Record<string, string>)["Modal-Secret"] ===
      "private-secret",
  );
  assert(!JSON.stringify(data).includes("private-secret"));
  const count = calls.length;
  assert((await handler(request({ action: "../../anything" }))).status === 400);
  assert(
    (await handler(request({ ...recording, attempt_id: "not-a-uuid" })))
      .status === 422,
  );
  assert(
    (await handler(request({ ...recording, compare_zipformer: "true" })))
      .status === 422,
  );
  assert(
    (await handler(request({ ...recording, audio_base64: "x".repeat(900001) })))
      .status === 413,
  );
  assert(calls.length === count);
  const health = await handler(request({ action: "health" }));
  assert(health.status === 200 && calls.at(-1)!.init.method === "GET");
  assert(!calls.at(-1)!.init.body);
});

Deno.test("proxy errors do not leak credentials and unauthenticated preflight costs no model call", async () => {
  let authenticated = false;
  const handler = createHandler({
    authenticate: () => {
      authenticated = true;
      return Promise.resolve("parent");
    },
    reserve: async () => ({
      status: "admitted",
      lease_token: crypto.randomUUID(),
    }),
    finish: async () => {},
    upstreamUrl: "https://models.modal.run",
    proxyKey: "key",
    proxySecret: "secret",
    fetcher: (() =>
      Promise.resolve(
        new Response("sensitive provider error", { status: 401 }),
      )) as typeof fetch,
  });
  assert(
    (await handler(new Request("https://gateway.test", { method: "OPTIONS" })))
      .status === 200,
  );
  assert(!authenticated);
  const response = await handler(request({ action: "health" }));
  assert(
    response.status === 503 && !(await response.text()).includes("sensitive"),
  );
});

Deno.test("durable admission denies excess calls and fails closed before any upstream call", async () => {
  let status = "limited", calls = 0, unavailable = false;
  const handler = createHandler({
    authenticate: async () => "parent",
    reserve: async () => {
      if (unavailable) throw new Error("database unavailable");
      return { status };
    },
    finish: async () => {
      throw new Error("No lease was issued");
    },
    upstreamUrl: "https://models.modal.run",
    proxyKey: "key",
    proxySecret: "secret",
    fetcher: (async () => {
      calls++;
      return Response.json({});
    }) as typeof fetch,
  });
  const limited = await handler(request(recording));
  assert(limited.status === 429 && limited.headers.get("Retry-After") === "60");
  status = "conflict";
  assert((await handler(request(recording))).status === 409);
  status = "unexpected";
  assert((await handler(request(recording))).status === 503);
  unavailable = true;
  assert((await handler(request(recording))).status === 503);
  assert(calls === 0);
});

Deno.test("successful retry cache bypasses inference and scoring and detects changed audio", async () => {
  let cached: { status: number; body: any } | null = null;
  let fingerprint: string | undefined;
  let providerCalls = 0, scoringCalls = 0;
  const handler = createHandler({
    authenticate: async () => "parent-a",
    reserve: async (_req, action, requestId, digest) => {
      assert(
        action === "assess" && requestId === id &&
          /^[0-9a-f]{64}$/.test(digest),
      );
      if (fingerprint && fingerprint !== digest) return { status: "conflict" };
      fingerprint = digest;
      return cached
        ? { status: "cached", response: cached }
        : { status: "admitted", lease_token: id };
    },
    finish: async (parent, lease, response) => {
      assert(parent === "parent-a" && lease === id);
      cached = response;
    },
    upstreamUrl: "https://models.modal.run",
    proxyKey: "key",
    proxySecret: "secret",
    fetcher: (async (_url, init) => {
      providerCalls++;
      const payload = JSON.parse(String(init?.body));
      return Response.json({
        attempt_id: payload.attempt_id,
        item_id: payload.item_id,
        verdict: "match",
      });
    }) as typeof fetch,
    scoreAssessment: async (raw) => {
      scoringCalls++;
      return raw;
    },
  });
  assert((await handler(request(recording))).status === 200);
  const retry = await handler(request(recording));
  assert(retry.status === 200 && (await retry.json()).attempt_id === id);
  assert(
    (await handler(request({ ...recording, audio_base64: "ZGlmZmVyZW50" })))
      .status === 409,
  );
  assert(providerCalls === 1 && scoringCalls === 1);
  assert(!JSON.stringify(cached).includes("audio_base64"));
});

Deno.test("all paid-call failures complete the lease without caching a fabricated result", async () => {
  let mode = "network";
  const finished: unknown[] = [];
  const handler = createHandler({
    authenticate: async () => "parent-a",
    reserve: async () => ({ status: "admitted", lease_token: id }),
    finish: async (_parent, _lease, response) => {
      finished.push(response);
    },
    upstreamUrl: "https://models.modal.run",
    proxyKey: "key",
    proxySecret: "secret",
    fetcher: (async (_url, init) => {
      if (mode === "network") throw new Error("private provider failure");
      if (mode === "http") {
        return new Response("private provider failure", { status: 503 });
      }
      const payload = JSON.parse(String(init?.body));
      return Response.json({
        item_id: payload.item_id,
        attempt_id: mode === "identity" ? "foreign" : payload.attempt_id,
      });
    }) as typeof fetch,
    scoreAssessment: async () => {
      throw new Error("scoring unavailable");
    },
  });
  for (const failure of ["network", "http", "identity", "scoring"]) {
    mode = failure;
    const response = await handler(request(recording));
    assert(
      response.status >= 500 && !(await response.text()).includes("private"),
    );
  }
  assert(finished.length === 4 && finished.every((value) => value === null));
});

Deno.test("invalid payloads cannot consume an admission or invoke a provider", async () => {
  let reserved = 0;
  const handler = createHandler({
    authenticate: async () => "parent-a",
    reserve: async () => {
      reserved++;
      return { status: "limited" };
    },
    finish: async () => {},
    upstreamUrl: "https://models.modal.run",
    proxyKey: "key",
    proxySecret: "secret",
    fetcher: (async () => {
      throw new Error("Must not call upstream");
    }) as typeof fetch,
  });
  for (
    const body of [
      null,
      [],
      { action: "unknown" },
      { ...recording, attempt_id: "invalid" },
      { ...recording, audio_base64: "!" },
      { ...recording, compare_zipformer: "true" },
    ]
  ) {
    assert((await handler(request(body))).status >= 400);
  }
  assert(reserved === 0);
});
