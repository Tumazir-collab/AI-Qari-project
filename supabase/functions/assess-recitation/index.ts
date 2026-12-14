import { runAssessment } from "./runner.ts";
import {
  DecisionAssessmentUnavailable,
  ModelAssessmentUnavailable,
  UnusableAssessment,
} from "./assessment.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);
  let attemptId: string | null = null;
  let failureStage = "authenticate";
  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return json({ error: "Authorization is required." }, 401);
    const userClient = createClient(
      requiredEnv("SUPABASE_URL"),
      requiredPublicKey(),
      {
        global: { headers: { Authorization: authHeader } },
      },
    );
    const { data: user, error: authError } = await userClient.auth.getUser();
    if (authError || !user.user) {
      return json({ error: "Valid parent session is required." }, 401);
    }
    let id: unknown;
    try {
      id = (await req.json())?.attempt_id;
    } catch {
      return json({ error: "Invalid JSON." }, 400);
    }
    if (
      typeof id !== "string" ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)
    ) {
      return json({ error: "A valid attempt ID is required." }, 400);
    }
    attemptId = id;
    failureStage = "authorize";
    const admin = createClient(requiredEnv("SUPABASE_URL"), requiredAdminKey(), {
      auth: {
        autoRefreshToken: false,
        detectSessionInUrl: false,
        persistSession: false,
      },
    });
    const authorized = await userClient.rpc('assessment_effective_result', {p_attempt_id: id});
    if (authorized.error) return json({error: 'Recording is unavailable.'}, 403);
    failureStage = 'assessment_pipeline';
    const outcome = await runAssessment(admin, user.user.id, id);
    return json(outcome, outcome.in_progress ? 202 : 200);
  } catch (error) {
    const unusable = error instanceof UnusableAssessment;
    if (failureStage !== "assessment_pipeline") {
      console.error("[assess-recitation] failed", { attemptId, stage: failureStage });
    }
    return json(
      {
        error: unusable
          ? "No usable speech was assessed. Record again."
          : error instanceof DecisionAssessmentUnavailable
          ? "Sound-match scoring could not finish. Retry this recording."
          : error instanceof ModelAssessmentUnavailable
          ? "The pronunciation models are unavailable or starting. Retry this recording shortly."
          : "Assessment could not be saved. Retry this recording.",
        code: unusable
          ? "unusable_speech"
          : error instanceof DecisionAssessmentUnavailable
          ? "decision_unavailable"
          : error instanceof ModelAssessmentUnavailable
          ? "model_unavailable"
          : "assessment_interrupted",
      },
      unusable ? 422 : error instanceof ModelAssessmentUnavailable ? 503 : 500,
    );
  }
});

function requiredEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) {
    throw new Error(`${name} is not configured.`);
  }
  return value;
}

function requiredAdminKey(): string {
  return defaultNamedKey("SUPABASE_SECRET_KEYS") ??
    optionalEnv("SUPABASE_SECRET_KEY") ??
    requiredEnv("SUPABASE_SERVICE_ROLE_KEY");
}

function requiredPublicKey(): string {
  return defaultNamedKey("SUPABASE_PUBLISHABLE_KEYS") ??
    optionalEnv("SUPABASE_PUBLISHABLE_KEY") ??
    requiredEnv("SUPABASE_ANON_KEY");
}

function defaultNamedKey(name: string): string | null {
  const raw = optionalEnv(name);
  if (!raw) {
    return null;
  }

  let keys: Record<string, unknown>;
  try {
    keys = JSON.parse(raw);
  } catch {
    throw new Error(`${name} is not valid JSON.`);
  }
  return isNonEmptyString(keys.default) ? keys.default : null;
}

function optionalEnv(name: string): string | null {
  const value = Deno.env.get(name);
  return isNonEmptyString(value) ? value : null;
}

function isNonEmptyString(value: unknown): value is string {
  return typeof value === "string" && value.trim().length > 0;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
