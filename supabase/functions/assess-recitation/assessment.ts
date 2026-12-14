import {
  DECISION_POLICY,
  decisionScore,
  exactMatchingModels,
  PASSING_SCORE,
  validModel,
} from "../_shared/openai_decision.ts";

export class UnusableAssessment extends Error {}

export function requireDownloadedRecording(download: {
  data: Blob | null;
  error: unknown;
}): Blob {
  // A failed download can be retried.
  if (download.error || !download.data) {
    throw new Error("Recording download interrupted. Retry this recording.");
  }
  if (download.data.size <= 44) {
    throw new UnusableAssessment("No usable audio. Record again.");
  }
  return download.data;
}

export class ModelAssessmentUnavailable extends Error {
  constructor(public readonly status: number) {
    super(`Modal assessment unavailable (${status}).`);
  }
}
export class DecisionAssessmentUnavailable extends ModelAssessmentUnavailable {
  constructor() {
    super(503);
  }
}

type ModelVerdict = "match" | "different" | "uncertain";
export type MakharijRule = {
  letter: string;
  makharij_category: string;
  hint: string;
};
export function parseModalAssessment(
  raw: any,
  itemId: string,
  scopedId: string,
  rules: MakharijRule[] = [],
  expectedText = "",
) {
  if (!raw || raw.item_id !== itemId || raw.attempt_id !== scopedId) {
    throw new ModelAssessmentUnavailable(502);
  }
  const primary = validModel(raw, itemId);
  const secondary = validModel(raw.zipformer, itemId, true);
  if (!primary && !secondary) throw new ModelAssessmentUnavailable(503);
  const matches = exactMatchingModels(raw, itemId);
  if (!matches.length && raw.decision?.status === "unavailable") {
    throw new DecisionAssessmentUnavailable();
  }
  const score = matches.length ? null : decisionScore(raw.decision);
  const passed = matches.length > 0 ||
    (score !== null && score >= PASSING_SCORE);
  const verdict: ModelVerdict = passed
    ? "match"
    : score !== null
    ? "different"
    : (primary && raw.verdict === "different") ||
        (secondary && raw.zipformer.verdict === "different")
    ? "different"
    : "uncertain";
  const weakLetters = verdict !== "different" ? [] : Array.from(
    new Set<string>(
      [
        primary && raw.verdict === "different" ? raw : null,
        secondary && raw.zipformer.verdict === "different"
          ? raw.zipformer
          : null,
      ]
        .flatMap((model) =>
          Array.isArray(model?.differences) ? model.differences : []
        )
        .map((difference: any) => difference?.expected)
        .filter((sound: unknown): sound is string =>
          typeof sound === "string" && sound.trim().length > 0
        ),
    ),
  );
  const source = (weakLetters.length ? weakLetters.join("") : expectedText)
    .replace(/[أإؤئ]/g, "ء").replace(/ی/g, "ي").replace(/ک/g, "ك").replace(
      /ہ/g,
      "ه",
    );
  const letters = passed
    ? []
    : rules.filter((rule) => source.includes(rule.letter))
      .slice(0, 3).map((rule) => ({
        ...rule,
        detail_source: "rule_mapped",
        needs_practice: verdict === "different",
      }));
  const hints = letters.map((rule) => `${rule.letter}: ${rule.hint}`);
  return {
    accuracy: null,
    fluency: null,
    completeness: null,
    pronunciation: null,
    provider: "modal_ensemble",
    passed,
    weak_letters: weakLetters,
    makharij_hints: hints,
    letters,
    feedback: score !== null
      ? `Sound-match score: ${score}%. ${
        passed ? "You can continue." : "Listen to the example and try again."
      }`
      : passed
      ? `Sounds matched by ${
        matches.map((name) => name === "muaalem" ? "Muaalem" : "Zipformer")
          .join(" and ")
      }. You can continue.`
      : verdict === "different"
      ? "The recognized sounds differ. Read the full item slowly and try again."
      : "The models could not judge these sounds clearly. Listen to the example and record again.",
    raw: {
      ...raw,
      completion_policy: raw.decision
        ? DECISION_POLICY
        : "either-model-match-v1",
      matched_models: matches,
      combined_verdict: verdict,
      makharij_suggestions: letters,
    },
  };
}
