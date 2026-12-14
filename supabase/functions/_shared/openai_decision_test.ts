import {
  DECISION_MODEL,
  DECISION_RUBRIC,
  OpenAIDecisionScorer,
  SCORING_METHOD,
} from "./openai_decision.ts";

function assert(value: unknown, message = "Assertion failed"): asserts value {
  if (!value) throw new Error(message);
}
const item = "takhti-1-thaa-0";
const model = (verdict = "different") => ({
  status: "ok",
  item_id: item,
  verdict,
  expected_phonemes: "ثَاا",
  observed_phonemes: verdict === "match" ? "ثَاا" : "صَاا",
  differences: verdict === "match"
    ? []
    : [{ kind: "substitution", expected: "ث", observed: "ص" }],
});
const answer = (score: unknown = 6.3, name = "sound_match_muaalem") => ({
  answers: [{ type: "score", name, score }],
});

Deno.test("nonmatching consonants and glyphs use the scorer only with usable model evidence", async () => {
  let calls = 0;
  const scorer = new OpenAIDecisionScorer(
    "key",
    (async () => {
      calls++;
      return Response.json(answer(3));
    }) as typeof fetch,
  );
  for (
    const [expected, observed] of [
      ["ثَاا", "سَاا"],
      ["یَاا", "ےَاا"],
      ["ثَاا", "صَاا"],
      ["ثَاا", "سَا"],
      ["ثَاا", "سُاا"],
      ["بِی", "بَے"],
      ["یَاا", "ےَا"],
      ["ي", "ى"],
    ]
  ) {
    const result = await scorer.assess({
      ...model(),
      expected_phonemes: expected,
      observed_phonemes: observed,
    }, item);
    assert(
      result.decision.provider === "openai_decisions" &&
        result.decision.score < 70,
    );
  }
  const foreign = await scorer.assess({
    ...model(),
    item_id: "other",
    observed_phonemes: "سَاا",
  }, "other");
  assert(
    foreign.decision.provider === "openai_decisions",
    "The same comparison rules apply across item IDs",
  );
  const callsBeforeUnavailable = calls;
  for (
    const raw of [
      { ...model(), observed_phonemes: "سَاا", status: "unavailable" },
      {
        ...model(),
        status: "unavailable",
        zipformer: { ...model(), observed_phonemes: "سَاا", item_id: "foreign" },
      },
    ]
  ) assert(!(await scorer.assess(raw, item)).decision);
  assert(calls === callsBeforeUnavailable);
});

Deno.test("either valid exact match bypasses OpenAI, including a failed other model", async () => {
  const scorer = new OpenAIDecisionScorer(
    "unused",
    (() => {
      throw new Error("Exact matches must not call the API");
    }) as typeof fetch,
  );
  for (
    const raw of [model("match"), { ...model(), zipformer: model("match") }, {
      ...model("match"),
      zipformer: { status: "unavailable" },
    }]
  ) {
    assert(await scorer.assess(raw, item) === raw);
  }
});

Deno.test("one request scores both phonetic candidates and normalizes level indices", async () => {
  let calls = 0;
  const scorer = new OpenAIDecisionScorer(
    "private-test-key",
    (async (url, init) => {
      calls++;
      assert(String(url) === "https://api.openai.com/v1/decisions");
      const body = JSON.parse(String(init?.body));
      assert(body.model === DECISION_MODEL && body.questions.length === 2);
      assert(
        body.questions.every((q: any) =>
          q.type === "score" && q.levels.length === 10
        ),
      );
      assert(
        body.questions[0].name === "sound_match_muaalem" &&
          body.questions[1].name === "sound_match_zipformer",
      );
      assert(
        body.questions[0].instructions.includes(
          'only the "muaalem" candidate',
        ) &&
          body.questions[1].instructions.includes(
            'only the "zipformer" candidate',
          ),
      );
      const candidates = JSON.parse(body.input).candidates;
      assert(
        candidates.length === 2 && candidates[0].model === "muaalem" &&
          candidates[1].model === "zipformer",
      );
      assert(
        candidates[0].expected_sounds === "ثَاا" &&
          candidates[0].recognized_sounds === "صَاا",
      );
      assert(
        candidates[1].expected_sounds === "ثَااء" &&
          candidates[1].recognized_sounds === "ثَاا",
      );
      assert(
        !body.input.includes("private-test-key") &&
          !body.input.includes("parent-secret") &&
          !body.input.includes("audio-secret"),
      );
      assert(init?.redirect === "error" && init.signal instanceof AbortSignal);
      return Response.json({
        answers: [
          ...answer(6.2991, "sound_match_zipformer").answers,
          ...answer(2.25).answers,
        ],
      });
    }) as typeof fetch,
  );
  const raw = {
    ...model(),
    label: "Thaa",
    parent_id: "parent-secret",
    audio_base64: "audio-secret",
    zipformer: {
      ...model(),
      expected_phonemes: "ثَااء",
      observed_phonemes: "ثَاا",
    },
  };
  const results = await Promise.all([
    scorer.assess(raw, item),
    scorer.assess(raw, item),
  ]);
  assert(calls === 1, "Concurrent identical retries must share one request");
  assert(results.every((r) => r.decision.score === 69.99));
  assert(results[0].decision.rubric === DECISION_RUBRIC);
  assert(results[0].decision.scoring_method === SCORING_METHOD);
  assert(
    results[0].decision.model_scores.muaalem === 25 &&
      results[0].decision.model_scores.zipformer === 69.99,
  );
  assert(results[0].decision.selected_model === "zipformer");
  assert(results[0].observed_phonemes === raw.observed_phonemes);
  await scorer.assess(raw, item);
  assert(calls === 1, "Successful identical evidence should be cached briefly");
  results[0].decision.model_scores.zipformer = 0;
  assert(
    (await scorer.assess(raw, item)).decision.model_scores.zipformer === 69.99,
    "Returned metadata must not mutate the worker cache",
  );
});

Deno.test("maximum score wins for either model, including thresholds and ties", async () => {
  for (
    const [muaalem, zipformer, expected, selected] of [
      [6.3, 2, 70, "muaalem"],
      [2, 7.2, 80, "zipformer"],
      [0, 0, 0, "muaalem"],
      [9, 9, 100, "muaalem"],
      [6.2991, 6.2991, 69.99, "muaalem"],
    ] as const
  ) {
    let calls = 0;
    const scorer = new OpenAIDecisionScorer(
      "key",
      (async () => {
        calls++;
        return Response.json({
          answers: [
            ...answer(muaalem).answers,
            ...answer(zipformer, "sound_match_zipformer").answers,
          ],
        });
      }) as typeof fetch,
    );
    const result = await scorer.assess(
      { ...model(), zipformer: model() },
      item,
    );
    assert(
      calls === 1 && result.decision.score === expected &&
        result.decision.selected_model === selected,
    );
  }
});

Deno.test("one available recognizer requests and records only its own score", async () => {
  for (
    const [raw, recognizer] of [
      [model(), "muaalem"],
      [{ ...model(), status: "unavailable", zipformer: model() }, "zipformer"],
    ] as const
  ) {
    const scorer = new OpenAIDecisionScorer(
      "key",
      (async (_url, init) => {
        const body = JSON.parse(String(init?.body));
        assert(
          body.questions.length === 1 &&
            body.questions[0].name === `sound_match_${recognizer}`,
        );
        assert(JSON.parse(body.input).candidates.length === 1);
        return Response.json(answer(6.3, body.questions[0].name));
      }) as typeof fetch,
    );
    const result = await scorer.assess(raw, item);
    assert(
      result.decision.score === 70 &&
        result.decision.selected_model === recognizer,
    );
    assert(
      Object.keys(result.decision.model_scores).length === 1 &&
        result.decision.model_scores[recognizer] === 70,
    );
  }
});

Deno.test("missing, duplicate, foreign, refused or malformed model answers keep the entire request retryable", async () => {
  for (
    const answers of [
      answer(9).answers,
      [...answer(9).answers, ...answer(9).answers],
      [...answer(9).answers, ...answer(9, "foreign").answers],
      [...answer(9).answers, {
        type: "refusal",
        name: "sound_match_zipformer",
      }],
      [...answer(9).answers, ...answer("9", "sound_match_zipformer").answers],
      [...answer(9).answers, ...answer(10, "sound_match_zipformer").answers],
      [
        ...answer(9).answers,
        ...answer(8, "sound_match_zipformer").answers,
        ...answer(9, "foreign").answers,
      ],
    ]
  ) {
    const scorer = new OpenAIDecisionScorer(
      "key",
      (async () => Response.json({ answers })) as typeof fetch,
    );
    const result = await scorer.assess(
      { ...model(), zipformer: model() },
      item,
    );
    assert(
      result.decision.status === "unavailable" &&
        result.decision.score === undefined &&
        result.decision.model_scores === undefined,
    );
  }
});

Deno.test("silence, unsupported targets and uncertain exact text are not graded", async () => {
  let calls = 0;
  const scorer = new OpenAIDecisionScorer(
    "key",
    (async () => {
      calls++;
      return Response.json(answer());
    }) as typeof fetch,
  );
  for (
    const raw of [
      { ...model(), observed_phonemes: "" },
      { ...model(), expected_phonemes: "" },
      { ...model("match"), verdict: "uncertain" },
      { ...model(), status: "unavailable" },
      { ...model(), item_id: "foreign" },
    ]
  ) {
    assert(!(await scorer.assess(raw, item)).decision);
  }
  assert(calls === 0);
});

Deno.test("invalid scores, refusals, HTTP failures and timeouts do not fabricate passes", async () => {
  for (
    const response of [
      answer(-1),
      answer(10),
      answer("7"),
      { answers: [{ type: "refusal", name: "sound_match_muaalem" }] },
      { answers: [{ type: "score", name: "foreign", score: 10 }] },
      { answers: [] },
      { answers: [...answer().answers, ...answer().answers] },
    ]
  ) {
    const scorer = new OpenAIDecisionScorer(
      "key",
      (async () => Response.json(response)) as typeof fetch,
    );
    const result = await scorer.assess(model(), item);
    assert(
      result.decision.status === "unavailable" &&
        result.decision.score === undefined,
    );
  }
  for (
    const fetcher of [
      async () => new Response("provider-private-message", { status: 429 }),
      async () => {
        throw new DOMException("provider-private-message", "TimeoutError");
      },
    ]
  ) {
    const scorer = new OpenAIDecisionScorer("key", fetcher as typeof fetch);
    const result = await scorer.assess(model(), item);
    assert(result.decision.status === "unavailable");
    assert(!JSON.stringify(result).includes("provider-private-message"));
  }
});

Deno.test("failed scoring can retry the same evidence; missing key never calls OpenAI", async () => {
  let calls = 0;
  const scorer = new OpenAIDecisionScorer(
    "key",
    (async () => {
      calls++;
      return calls === 1
        ? new Response("failure", { status: 503 })
        : Response.json(answer(6.3));
    }) as typeof fetch,
  );
  assert(
    (await scorer.assess(model(), item)).decision.status === "unavailable",
  );
  assert((await scorer.assess(model(), item)).decision.score === 70);
  assert(calls === 2);
  const missing = new OpenAIDecisionScorer(
    "",
    (() => {
      throw new Error("must not call");
    }) as typeof fetch,
  );
  assert(
    (await missing.assess(model(), item)).decision.status === "unavailable",
  );
});
