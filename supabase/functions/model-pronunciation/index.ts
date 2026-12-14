import { createClient } from "npm:@supabase/supabase-js@2";
import { createHandler } from "./handler.ts";
import { OpenAIDecisionScorer } from "../_shared/openai_decision.ts";

const scorer = new OpenAIDecisionScorer(Deno.env.get("OPENAI_API_KEY") || "");

const namedKeys = JSON.parse(Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") || "{}");
const key = namedKeys.default || Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ||
  Deno.env.get("SUPABASE_ANON_KEY") || "";
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
const admin = serviceKey
  ? createClient(Deno.env.get("SUPABASE_URL")!, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
  : null;
const clientFor = (req: Request) =>
  createClient(Deno.env.get("SUPABASE_URL")!, key, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: req.headers.get("Authorization")! } },
  });

Deno.serve(createHandler({
  authenticate: async (req) => {
    const client = clientFor(req);
    const { data, error } = await client.auth.getUser(
      req.headers.get("Authorization")!.slice(7),
    );
    if (error || !data.user) return null;
    const access = await client.rpc("account_capabilities");
    return access.error ? null : data.user.id;
  },
  reserve: async (req, action, requestId, fingerprint) => {
    if (!admin) throw new Error("Server configuration unavailable.");
    const { data, error } = await clientFor(req).rpc(
      "reserve_model_inference",
      {
        p_action: action,
        p_request_id: requestId,
        p_fingerprint: fingerprint,
      },
    );
    if (error) throw error;
    return data;
  },
  finish: async (parent, lease, response) => {
    const { error } = await admin!.rpc("finish_model_inference", {
      p_parent_id: parent,
      p_lease_token: lease,
      p_response: response,
    });
    if (error) throw error;
  },
  upstreamUrl: Deno.env.get("MODAL_PRONUNCIATION_URL") || "",
  proxyKey: Deno.env.get("MODAL_PROXY_KEY") || "",
  proxySecret: Deno.env.get("MODAL_PROXY_SECRET") || "",
  scoreAssessment: (raw, itemId) => scorer.assess(raw, itemId),
}));
