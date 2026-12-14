import {
  DecisionAssessmentUnavailable,
  ModelAssessmentUnavailable,
  parseModalAssessment,
  requireDownloadedRecording,
  UnusableAssessment,
} from "./assessment.ts";
import { OpenAIDecisionScorer } from "../_shared/openai_decision.ts";
function assert(value: unknown, message = "Assertion failed"): asserts value {
  if (!value) throw new Error(message);
}

Deno.test("noise advice survives saving without changing the pronunciation verdict", () => {
  for (
    const noise of [
      { status: "ok", noise_score: 100, noise_level: "high" },
      { status: "insufficient_audio", noise_score: null },
      { status: "unavailable", noise_score: null },
    ]
  ) {
    const raw = { ...result("match", "different"), noise_analysis: noise };
    const parsed = parseModalAssessment(raw, item, attempt);
    assert(parsed.passed && parsed.raw.combined_verdict === "match");
    assert(parsed.raw.noise_analysis === noise);
  }
});

Deno.test("storage failures preserve the recording for retry", () => {
  for (
    const download of [
      { data: null, error: new Error("Storage unavailable") },
      { data: null, error: null },
      { data: new Blob([]), error: new Error("Interrupted download") },
    ]
  ) {
    let failure: unknown;
    try {
      requireDownloadedRecording(download);
    } catch (error) {
      failure = error;
    }
    assert(failure instanceof Error);
    assert(!(failure instanceof UnusableAssessment));
  }
});

Deno.test("only downloaded empty recordings are unusable", () => {
  for (const size of [0, 44]) {
    let failure: unknown;
    try {
      requireDownloadedRecording({
        data: new Blob([new Uint8Array(size)]),
        error: null,
      });
    } catch (error) {
      failure = error;
    }
    assert(failure instanceof UnusableAssessment);
  }
  const audio = new Blob([new Uint8Array(640)]);
  assert(requireDownloadedRecording({ data: audio, error: null }) === audio);
});
const item = "takhti-1-alif-0",
  attempt = "00000000-0000-5000-8000-000000000001";
const model = (verdict: string) => ({
  status: "ok",
  item_id: item,
  verdict,
  expected_phonemes: "ءَلِف",
  observed_phonemes: verdict === "match" ? "ءَلِف" : "بَا",
  differences: verdict === "match" ? [] : [{ expected: "ء", observed: "ب" }],
  model_evidence: { mean_token_posterior: .88 },
  mastery_eligible: false,
});
const result = (a: string, b: string) => ({
  ...model(a),
  attempt_id: attempt,
  zipformer: model(b),
});
const rules = [
  {
    letter: "ء",
    makharij_category: "Throat",
    hint: "Keep the sound clear from the throat.",
  },
  {
    letter: "ب",
    makharij_category: "Lips",
    hint: "Close the lips clearly, then release.",
  },
];
Deno.test("different sounds receive rule-mapped hints without numeric diagnosis", () => {
  const parsed = parseModalAssessment(
    result("different", "uncertain"),
    item,
    attempt,
    rules,
    "أَلِف",
  );
  assert(parsed.letters.length === 1 && parsed.letters[0].letter === "ء");
  assert(parsed.makharij_hints.length === 1);
  assert(parsed.letters[0].detail_source === "rule_mapped");
});
Deno.test("uncertainty suggests only canonical target sounds, not weak letters", () => {
  const data = result("uncertain", "uncertain");
  const parsed = parseModalAssessment(data, item, attempt, rules, "بَا");
  assert(parsed.weak_letters.length === 0);
  assert(parsed.letters.length === 1 && parsed.letters[0].letter === "ب");
  assert(parsed.letters[0].needs_practice === false);
});
Deno.test("a match clears correction suggestions", () => {
  const parsed = parseModalAssessment(
    result("different", "match"),
    item,
    attempt,
    rules,
    "بَا",
  );
  assert(parsed.makharij_hints.length === 0 && parsed.letters.length === 0);
});
for (
  const [a, b, passed] of [
    ["match", "different", true],
    ["different", "match", true],
    ["match", "match", true],
    ["different", "different", false],
    ["uncertain", "uncertain", false],
    ["uncertain", "match", true],
  ] as const
) {
  Deno.test(`completion OR policy: ${a}/${b}`, () => {
    const parsed = parseModalAssessment(result(a, b), item, attempt);
    assert(parsed.passed === passed);
    assert(
      parsed.pronunciation === null && parsed.accuracy === null &&
        parsed.fluency === null && parsed.completeness === null,
    );
    assert(parsed.raw.completion_policy === "either-model-match-v1");
  });
}
Deno.test("an available match is usable when the other model fails", () => {
  const data = result("different", "match");
  data.status = "unavailable";
  assert(parseModalAssessment(data, item, attempt).passed);
  const primary = result("match", "different");
  primary.zipformer.status = "unavailable";
  assert(parseModalAssessment(primary, item, attempt).passed);
});
Deno.test("malformed matches cannot grant completion", () => {
  const data = result("match", "different");
  data.observed_phonemes = "";
  assert(!parseModalAssessment(data, item, attempt).passed);
  data.observed_phonemes = data.expected_phonemes;
  data.differences = [{ expected: "ء", observed: "ب" }];
  assert(!parseModalAssessment(data, item, attempt).passed);
});
Deno.test("foreign item and recording IDs are rejected", () => {
  for (
    const data of [{ ...result("match", "match"), item_id: "foreign" }, {
      ...result("match", "match"),
      attempt_id: "foreign",
    }]
  ) {
    let rejected = false;
    try {
      parseModalAssessment(data, item, attempt);
    } catch (e) {
      rejected = e instanceof ModelAssessmentUnavailable;
    }
    assert(rejected);
  }
});
Deno.test("service outages do not become learner failures", () => {
  const data = result("uncertain", "uncertain");
  data.status = "unavailable";
  data.zipformer.status = "unavailable";
  let rejected = false;
  try {
    parseModalAssessment(data, item, attempt);
  } catch (e) {
    rejected = e instanceof ModelAssessmentUnavailable;
  }
  assert(rejected);
});

for (
  const [score, passed] of [
    [0, false],
    [49.99, false],
    [50, false],
    [69.99, false],
    [70, true],
    [100, true],
  ] as const
) {
  Deno.test(`OpenAI decision ${score}% uses the fixed 70% pass threshold`, () => {
    const data = {
      ...result("different", "different"),
      decision: {
        status: "ok",
        provider: "openai_decisions",
        model: "gpt-6-luna",
        rubric: "qaida-phonetic-match-v1",
        score,
      },
    };
    const parsed = parseModalAssessment(data, item, attempt, rules, "أَلِف");
    assert(parsed.passed === passed);
    assert(parsed.raw.completion_policy === "either-model-or-scored-match-v2");
    assert(parsed.raw.combined_verdict === (passed ? "match" : "different"));
    assert(parsed.pronunciation === null && parsed.accuracy === null);
    if (passed) {
      assert(parsed.letters.length === 0 && parsed.weak_letters.length === 0);
    }
  });
}
Deno.test("unavailable decisions remain retryable without finalizing a learner grade", () => {
  const data = {
    ...result("different", "different"),
    decision: { status: "unavailable" },
  };
  let unavailable = false;
  try {
    parseModalAssessment(data, item, attempt);
  } catch (error) {
    unavailable = error instanceof DecisionAssessmentUnavailable;
  }
  assert(unavailable);
});
Deno.test("a decision never overrides an exact match or accepts malformed scores", () => {
  const decision = {
    status: "ok",
    provider: "openai_decisions",
    model: "gpt-6-luna",
    rubric: "qaida-phonetic-match-v1",
    score: 0,
  };
  assert(
    parseModalAssessment(
      { ...result("match", "different"), decision },
      item,
      attempt,
    ).passed,
  );
  for (const score of ["100", -1, 101, NaN, Infinity]) {
    assert(
      !parseModalAssessment(
        {
          ...result("different", "different"),
          decision: { ...decision, score },
        },
        item,
        attempt,
      ).passed,
    );
  }
});

Deno.test("retired exception scores cannot pass assessment", () => {
  const checked = parseModalAssessment({
    ...result("different", "different"),
    decision: {
      status: "ok",
      provider: "app_exception",
      rubric: "qaida-pronunciation-exceptions-v1",
      rule: "thaa-seen",
      score: 70,
    },
  }, item, attempt);
  assert(!checked.passed);
});

Deno.test("the backend maximum from two model scores controls completion", async () => {
  for (
    const [muaalem, zipformer, passed] of [[6.2991, 7.2, true], [
      6.2991,
      3,
      false,
    ]] as const
  ) {
    const scorer = new OpenAIDecisionScorer(
      "key",
      (async () =>
        Response.json({
          answers: [
            { name: "sound_match_muaalem", type: "score", score: muaalem },
            { name: "sound_match_zipformer", type: "score", score: zipformer },
          ],
        })) as typeof fetch,
    );
    const raw = await scorer.assess(result("different", "different"), item);
    const parsed = parseModalAssessment(raw, item, attempt, rules, "أَلِف");
    assert(
      parsed.passed === passed &&
        parsed.raw.decision.score === (passed ? 80 : 69.99),
    );
    assert(parsed.raw.decision.model_scores.muaalem === 69.99);
    assert(
      parsed.raw.decision.selected_model === (passed ? "zipformer" : "muaalem"),
    );
    assert(parsed.raw.combined_verdict === (passed ? "match" : "different"));
    if (passed) assert(parsed.makharij_hints.length === 0);
  }
});
