import { encodeBase64 } from "../_shared/base64.ts";
import { OpenAIDecisionScorer } from "../_shared/openai_decision.ts";
import {
  type MakharijRule,
  ModelAssessmentUnavailable,
  parseModalAssessment,
  requireDownloadedRecording,
  UnusableAssessment,
} from "./assessment.ts";
import { scopedAttempt } from "../model-pronunciation/handler.ts";
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { recordingSha256 } from "../_shared/recording_integrity.ts";

export async function runAssessment(admin: SupabaseClient, parentId: string, attemptId: string, token = crypto.randomUUID()) {
  let stage = "claim";
  let claimed = false;
  try {
    const { data: claim, error } = await admin.rpc('claim_recitation', {p_attempt_id: attemptId, p_parent_id: parentId, p_token: token});
    if (error) throw error;
    if (claim.result) return {result: claim.result};
    if (claim.in_progress) return {in_progress: true};
    claimed = true;
    const attempt = claim.attempt;
    stage = "load_inputs";
    const [download, rules, catalog] = await Promise.all([
      admin.storage.from('recitation-recordings').download(attempt.storage_path),
      admin.from('makharij_rules').select('letter,makharij_category,hint').eq('is_active', true).order('sort_order'),
      attempt.catalog_release_id ? admin.rpc('service_catalog', {p_release_id: attempt.catalog_release_id}) : Promise.resolve({data: null, error: null}),
    ]);
    if (rules.error || catalog.error) throw rules.error ?? catalog.error;
    if (attempt.catalog_release_id && !catalog.data) throw new ModelAssessmentUnavailable(503);
    const audio = requireDownloadedRecording(download);
    stage = "seal_recording";
    const digest = await recordingSha256(audio);
    const sealed = await admin.rpc('seal_recitation_recording', {p_attempt_id: attempt.id, p_token: token, p_sha256: digest});
    if (sealed.error) throw sealed.error;
    stage = "assessment";
    const assessment = await assessWithModal(parentId, attempt.id, attempt.practice_item_id,
      audio, rules.data ?? [], attempt.expected_text,
      catalog.data ?? undefined, attempt.target_version, attempt.assessment_policy_id);
    assessment.raw.audio_sha256 = digest;
    stage = "save_result";
    const saved = await admin.rpc('finalize_recitation', {p_attempt_id: attempt.id, p_token: token, p_assessment: assessment, p_letters: assessment.letters});
    if (saved.error) throw saved.error;
    return {result: saved.data};
  } catch(error) {
    const code = typeof error === "object" && error !== null && "code" in error ? error.code : null;
    console.error("[assess-recitation] failed", {
      attemptId, stage,
      databaseCode: typeof code === "string" && /^[A-Z0-9]{5}$/.test(code) ? code : null,
      providerStatus: error instanceof ModelAssessmentUnavailable ? error.status : null,
    });
    if (claimed) await admin.from('recitation_attempts').update({status: 'failed', processing_token: null, processing_until: null,
      error_message: error instanceof UnusableAssessment ? 'No usable speech was assessed. Record again.' : 'Assessment interrupted. Retry this recording.'
    }).eq('id',attemptId).eq('processing_token',token).eq('status','submitted');
    throw error;
  }
}

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) {
    throw new Error(`${name} is not configured.`);
  }
  return value;
}

const decisionScorer = new OpenAIDecisionScorer(
  Deno.env.get("OPENAI_API_KEY") || "",
);

export async function assessWithModal(
  parentId: string,
  attemptId: string,
  itemId: string,
  audio: Blob,
  rules: MakharijRule[],
  expectedText: string,
  catalog?: Record<string, unknown>, targetVersion?: string, policyVersion?: string,
) {
  const endpoint = requiredEnv("MODAL_PRONUNCIATION_URL");
  const url = new URL(endpoint);
  if (url.protocol !== "https:") throw new ModelAssessmentUnavailable(503);
  const scopedId = await scopedAttempt(parentId, attemptId);
  const bytes = new Uint8Array(await audio.arrayBuffer());
  if (bytes.length > 640044) {
    throw new UnusableAssessment(
      "Recording is too long. Record no more than 20 seconds.",
    );
  }
  let response: Response;
  try {
    response = await fetch(`${endpoint.replace(/\/$/, "")}/assess`, {
      method: "POST",
      redirect: "error",
      headers: {
        "Content-Type": "application/json",
        "Modal-Key": requiredEnv("MODAL_PROXY_KEY"),
        "Modal-Secret": requiredEnv("MODAL_PROXY_SECRET"),
      },
      body: JSON.stringify({
        attempt_id: scopedId,
        item_id: itemId,
        audio_base64: encodeBase64(bytes),
        compare_zipformer: true,
        ...(catalog ? { catalog, target_version: targetVersion, policy_version: policyVersion } : {}),
      }),
      signal: AbortSignal.timeout(110000),
    });
  } catch {
    throw new ModelAssessmentUnavailable(504);
  }
  if (response.status === 422) {
    throw new UnusableAssessment(
      "The recording could not be checked. Please record again.",
    );
  }
  if (!response.ok) throw new ModelAssessmentUnavailable(response.status);
  let raw: unknown;
  try {
    raw = await response.json();
  } catch {
    throw new ModelAssessmentUnavailable(502);
  }
  if (
    !raw || typeof raw !== "object" ||
    (raw as any).item_id !== itemId || (raw as any).attempt_id !== scopedId
  ) {
    throw new ModelAssessmentUnavailable(502);
  }
  if (catalog && ((raw as any).target_version !== targetVersion || (raw as any).assessment_policy_id !== policyVersion)) {
    throw new ModelAssessmentUnavailable(502);
  }
  const scored = await decisionScorer.assess(raw, itemId);
  return parseModalAssessment(scored, itemId, scopedId, rules, expectedText);
}
