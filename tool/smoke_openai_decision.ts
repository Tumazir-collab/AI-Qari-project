// Sends synthetic phonetic text.
import {
  OpenAIDecisionScorer,
  SCORING_METHOD,
} from "../supabase/functions/_shared/openai_decision.ts";
let calls = 0;
const scorer = new OpenAIDecisionScorer(
  Deno.env.get("OPENAI_API_KEY") || "",
  (async (url, init) => {
    calls++;
    const response = await fetch(url, init);
    console.log(JSON.stringify({ api_status: response.status }));
    if (!response.ok) {
      const error = (await response.clone().json().catch(() => ({}))).error;
      console.log(
        JSON.stringify({
          error_code: error?.code,
          error_type: error?.type,
          message: String(error?.message || "Unknown API error").replace(
            /sk-[\w-]+/g,
            "[redacted]",
          ).slice(0, 500),
        }),
      );
    }
    return response;
  }) as typeof fetch,
);
const fixtures = [
  {
    name: "synthetic-baa-alif-boundary",
    expected: "بَااءءَلِف",
    observed: "بَااءَلِف",
    zip_observed: "تَااءءَلِف",
  },
  {
    name: "takhti-1-thaa-0",
    expected: "ثَاا",
    observed: "سَاا",
  },
];
for (const fixture of fixtures) {
  const raw = {
    item_id: fixture.name,
    label: fixture.name,
    status: "ok",
    verdict: "different",
    expected_phonemes: fixture.expected,
    observed_phonemes: fixture.observed,
    differences: [{ expected: "ء", observed: "" }],
    ...("zip_observed" in fixture
      ? {
        zipformer: {
          status: "ok",
          item_id: fixture.name,
          verdict: "different",
          expected_phonemes: fixture.expected,
          observed_phonemes: fixture.zip_observed,
          differences: [{ expected: "ب", observed: "ت" }],
        },
      }
      : {}),
  };
  const result = await scorer.assess(raw, fixture.name);
  console.log(
    JSON.stringify({ sample: fixture.name, decision: result.decision }),
  );
  if (result.decision?.status !== "ok") Deno.exit(1);
  if ("zip_observed" in fixture) {
    const decision = result.decision;
    if (
      decision.scoring_method !== SCORING_METHOD ||
      typeof decision.model_scores?.muaalem !== "number" ||
      typeof decision.model_scores?.zipformer !== "number" ||
      decision.score !==
        Math.max(decision.model_scores.muaalem, decision.model_scores.zipformer)
    ) {
      throw new Error("Per-model maximum scoring failed");
    }
  } else if (
    result.decision.provider !== "app_exception" || result.decision.score !== 70
  ) {
    throw new Error("Thaa exception bypass failed");
  }
}
const before = calls;
await scorer.assess({
  status: "ok",
  item_id: "exact",
  verdict: "match",
  expected_phonemes: "ثَاا",
  observed_phonemes: "ثَاا",
  differences: [],
}, "exact");
if (calls !== before || calls !== 1) {
  throw new Error("API call count or bypass failed");
}
console.log(
  JSON.stringify({
    api_calls: calls,
    per_model_maximum_verified: true,
    exact_match_bypassed: true,
    exception_bypassed: true,
  }),
);
