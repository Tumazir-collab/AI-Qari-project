export type Operation = { id: string; action: string; subject_id: string; parameters: Record<string, unknown>; already_completed?: boolean; result?: unknown };
type Dependencies = {
  prepare: (authorization: string, input: Record<string, unknown>) => Promise<string>;
  claim: (id: string, token: string) => Promise<Operation>;
  execute: (operation: Operation) => Promise<{ response: unknown; auditResult: Record<string, unknown> }>;
  finish: (id: string, token: string, success: boolean, result: Record<string, unknown>) => Promise<void>;
};
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info" };
export function createHandler(deps: Dependencies) {
  return async (request: Request): Promise<Response> => {
    const respond = (data: unknown, status = 200) => Response.json(data, { status, headers: cors });
    if (request.method === "OPTIONS") return new Response(null, { headers: cors });
    if (request.method !== "POST") return respond({ error: "Use POST." }, 405);
    const authorization = request.headers.get("Authorization");
    if (!authorization?.startsWith("Bearer ")) return respond({ error: "Sign in again." }, 401);
    let input: Record<string, unknown>;
    try { input = await request.json(); } catch { return respond({ error: "Invalid request." }, 400); }
    if (!input || typeof input !== "object" || !uuid.test(String(input.request_id)) || !uuid.test(String(input.subject_id)) ||
      typeof input.action !== "string" || typeof input.reason !== "string" || input.reason.trim().length < 3 || input.reason.length > 1000) {
      return respond({ error: "Check the operation details." }, 400);
    }
    let id: string;
    try { id = await deps.prepare(authorization, input); } catch { return respond({ error: "Operation unavailable. Reload and check your access." }, 403); }
    const token = crypto.randomUUID();
    let operation: Operation;
    try { operation = await deps.claim(id, token); } catch { return respond({ error: "Operation is running or authorization expired.", operation_id: id }, 409); }
    if (operation.already_completed) return respond({ operation_id: id, result: operation.result });
    try {
      const result = await deps.execute(operation);
      await deps.finish(id, token, true, result.auditResult);
      return respond({ operation_id: id, result: result.response });
    } catch {
      try { await deps.finish(id, token, false, {}); } catch { /* Reconcile the outstanding lease later. */ }
      return respond({ error: "The operation did not finish. Check its status before retrying.", operation_id: id }, 502);
    }
  };
}
