import { createHandler } from "./handler.ts";
function assert(value: unknown) { if (!value) throw new Error("Assertion failed"); }
const body = { request_id: "10000000-0000-0000-0000-000000000001", subject_id: "20000000-0000-0000-0000-000000000001", action: "playback", reason: "Review this recording" };
Deno.test("unauthorized requests cannot execute privileged operations", async () => {
  let executed = false;
  const handler = createHandler({ prepare: () => { throw new Error("inactive"); }, claim: () => { throw new Error("must not claim"); }, execute: async () => { executed = true; return { response: {}, auditResult: {} }; }, finish: async () => {} });
  const response = await handler(new Request("https://example.test", { method: "POST", headers: { Authorization: "Bearer test" }, body: JSON.stringify(body) }));
  assert(response.status === 403 && !executed);
});
Deno.test("playback URLs are returned but not included in the stored operation result", async () => {
  let audit: unknown;
  const handler = createHandler({ prepare: async () => "operation", claim: async () => ({ id: "operation", action: "playback", subject_id: body.subject_id, parameters: {} }), execute: async () => ({ response: { url: "private-signed-url" }, auditResult: { expires_in: 300 } }), finish: async (_id, _token, _success, result) => { audit = result; } });
  const response = await handler(new Request("https://example.test", { method: "POST", headers: { Authorization: "Bearer test" }, body: JSON.stringify(body) }));
  assert(response.status === 200 && !JSON.stringify(audit).includes("private-signed-url"));
});
