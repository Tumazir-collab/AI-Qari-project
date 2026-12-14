// Run locally with: node --test supabase/functions/delete-learner/handler.test.ts
import { test } from "node:test";
import assert from "node:assert/strict";
import { createHandler } from "./handler.ts";

const childId = "11111111-1111-4111-8111-111111111111";
const request = (body: unknown = { child_id: childId }) =>
  new Request("http://localhost/delete-learner", {
    method: "POST",
    body: JSON.stringify(body),
  });
function fixture(
  options: {
    user?: string | null;
    owns?: boolean;
    cleanupFails?: boolean;
    deleteFails?: boolean;
  } = {},
) {
  const calls: string[] = [];
  const handler = createHandler({
    authenticate: async () =>
      options.user === undefined ? "parent" : options.user,
    ownsLearner: async (parent, child) => {
      calls.push(`owns:${parent}:${child}`);
      return options.owns ?? true;
    },
    removeRecordings: async (parent, child) => {
      calls.push(`audio:${parent}:${child}`);
      if (options.cleanupFails) throw new Error("storage unavailable");
    },
    deleteLearner: async (parent, child) => {
      calls.push(`delete:${parent}:${child}`);
      if (options.deleteFails) throw new Error("database unavailable");
    },
  });
  return { calls, handler };
}
test("unauthenticated and foreign learners never reach cleanup or deletion", async () => {
  const unauth = fixture({ user: null });
  assert.equal((await unauth.handler(request())).status, 401);
  assert.deepEqual(unauth.calls, []);
  const foreign = fixture({ owns: false });
  assert.equal((await foreign.handler(request())).status, 404);
  assert.equal(foreign.calls.length, 1);
});
test("invalid IDs and malformed JSON are rejected", async () => {
  const f = fixture();
  assert.equal(
    (await f.handler(request({ child_id: "../other" }))).status,
    400,
  );
  assert.equal((await f.handler(request(null))).status, 400);
  assert.equal(
    (await f.handler(
      new Request("http://localhost", { method: "POST", body: "{" }),
    )).status,
    400,
  );
  assert.deepEqual(f.calls, []);
});
test("cleanup failure preserves records; retry completes in the correct order", async () => {
  const failed = fixture({ cleanupFails: true });
  assert.equal((await failed.handler(request())).status, 500);
  assert.equal(failed.calls.some((c) => c.startsWith("delete:")), false);
  const retry = fixture();
  const response = await retry.handler(request());
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { deleted_child_id: childId });
  assert.deepEqual(retry.calls, [
    `owns:parent:${childId}`,
    `audio:parent:${childId}`,
    `delete:parent:${childId}`,
  ]);
});
test("database failure cannot report a deleted learner", async () => {
  const f = fixture({ deleteFails: true });
  assert.equal((await f.handler(request())).status, 500);
});
test("CORS preflight and wrong methods do not mutate data", async () => {
  const f = fixture();
  assert.equal(
    (await f.handler(new Request("http://localhost", { method: "OPTIONS" })))
      .status,
    200,
  );
  assert.equal((await f.handler(new Request("http://localhost"))).status, 405);
  assert.deepEqual(f.calls, []);
});
