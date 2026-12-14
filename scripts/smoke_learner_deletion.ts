// Creates and deletes marked test accounts and learners.
import { createClient } from "npm:@supabase/supabase-js@2";
import { removeFolder } from "../supabase/functions/delete-learner/storage_cleanup.ts";

const url = "https://gfqzpfcxjkvfubaauzvx.supabase.co";
const serviceKey = Deno.env.get("QARI_QA_SERVICE_KEY");
const anonKey = Deno.env.get("QARI_QA_ANON_KEY");
if (!serviceKey || !anonKey) {
  throw new Error("Temporary QA credentials are required.");
}
const options = { auth: { persistSession: false, autoRefreshToken: false } };
const admin = createClient(url, serviceKey, options);
const owner = createClient(url, anonKey, options);
const foreign = createClient(url, anonKey, options);
const guest = createClient(url, anonKey, options);
const runId = crypto.randomUUID();
const users: string[] = [];
const children: string[] = [];
const checks: string[] = [];
const bucket = admin.storage.from("recitation-recordings");
const tables = [
  "child_checklist_items",
  "child_study_routines",
  "learner_reward_events",
  "learner_reward_routines",
  "learning_sessions",
  "lesson_sessions",
  "pronunciation_letter_results",
  "pronunciation_results",
  "qaida_item_progress",
  "recitation_attempts",
  "study_plan_items",
  "study_session_checklists",
  "takhti_completions",
];
function assert(value: unknown, message: string): asserts value {
  if (!value) throw new Error(message);
}
function must<T extends { data: unknown; error: unknown }>(
  response: T,
  operation: string,
): T["data"] {
  if (response.error) {
    const error = response.error as { message?: string };
    throw new Error(`${operation}: ${error.message ?? "request failed"}`);
  }
  return response.data;
}
async function row(table: string, values: Record<string, unknown>) {
  const value = must(
    await admin.from(table).insert(values).select("id").single(),
    `seed ${table}`,
  );
  assert(value, `seed ${table} returned no row`);
  return value;
}
async function counts(childId: string) {
  const entries = await Promise.all(tables.map(async (table) => {
    const response = await admin.from(table).select("*", {
      count: "exact",
      head: true,
    }).eq("child_id", childId);
    if (response.error) {
      throw new Error(`count ${table}: ${response.error.message}`);
    }
    return [table, response.count ?? 0] as const;
  }));
  return Object.fromEntries(entries);
}
async function account(client: typeof owner, suffix: string) {
  const email = `qari-delete-qa-${runId}-${suffix}@example.com`;
  const password = crypto.randomUUID() + "aA1!";
  const created = must(
    await admin.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: {
        full_name: "AI.QARI temporary deletion QA",
        terms_accepted: true,
        deletion_qa_run: runId,
      },
    }),
    "create QA account",
  );
  assert(created.user, "QA account was not created");
  users.push(created.user.id);
  must(
    await client.auth.signInWithPassword({ email, password }),
    "sign in QA account",
  );
  return created.user.id;
}
const now = new Date().toISOString();
const date = now.split("T")[0];
let before: Record<string, number> = {};
let after: Record<string, number> = {};
const storageVerification: Record<string, unknown> = {};
async function verifyOriginMissing(path: string, label: string) {
  const endpoint =
    `${url}/storage/v1/object/authenticated/recitation-recordings/${path}`;
  const headers = {
    Authorization: `Bearer ${serviceKey}`,
    apikey: serviceKey!,
  };
  const cached = await fetch(endpoint, { headers });
  const fresh = await fetch(`${endpoint}?cacheNonce=${crypto.randomUUID()}`, {
    headers,
    cache: "no-store",
  });
  storageVerification[label] = {
    cached_status: cached.status,
    cached_cdn: cached.headers.get("cf-cache-status"),
    fresh_status: fresh.status,
    fresh_cdn: fresh.headers.get("cf-cache-status"),
  };
  assert(
    !fresh.ok && [400, 404].includes(fresh.status),
    `${label} recording still exists at the origin`,
  );
  const detail = await fresh.json();
  assert(
    /not found/i.test(detail.message ?? ""),
    `${label} origin check did not prove object absence`,
  );
  console.log(
    `${label} storage check: cached=${cached.status}, origin=${fresh.status}`,
  );
  await cached.body?.cancel();
}
let completed = false;
try {
  const parentId = await account(owner, "owner");
  await account(foreign, "foreign");
  const target = await row("children", {
    parent_id: parentId,
    display_name: "Deletion QA learner",
    learning_started: true,
  });
  children.push(target.id);
  const sibling = await row("children", {
    parent_id: parentId,
    display_name: "Deletion QA protected sibling",
  });
  children.push(sibling.id);
  const base = { parent_id: parentId, child_id: target.id };
  const practice = must(
    await admin.from("qaida_practice_items").select(
      "id,lesson_item_id,reference_text",
    )
      .eq("takhti_number", 1).order("item_order").limit(1).single(),
    "read catalog reference",
  );
  assert(practice, "Catalog reference is missing");
  const routine = await row("child_study_routines", {
    ...base,
    study_days: [1, 3, 5],
  });
  const plan = await row("study_plan_items", {
    ...base,
    routine_id: routine.id,
    takhti_number: 1,
    lesson_date: date,
    session_time: "17:00",
    session_minutes: 30,
  });
  const checklist = await row("child_checklist_items", {
    ...base,
    label: "QA parent nearby",
  });
  await row("study_session_checklists", {
    ...base,
    study_plan_item_id: plan.id,
    checked_item_ids: [checklist.id],
  });
  await row("learning_sessions", {
    ...base,
    takhti_number: 1,
    status: "completed",
    accuracy_score: 95,
  });
  await row("lesson_sessions", {
    ...base,
    study_plan_item_id: plan.id,
    takhti_number: 1,
    scheduled_date: date,
    scheduled_item_ids: [practice.id],
    completed_item_ids: [practice.id],
    status: "completed",
  });
  const path = `${parentId}/${target.id}/${plan.id}/${practice.id}/qa.wav`;
  const attempt = await row("recitation_attempts", {
    ...base,
    study_plan_item_id: plan.id,
    lesson_item_id: practice.lesson_item_id,
    practice_item_id: practice.id,
    expected_text: practice.reference_text,
    storage_path: path,
    status: "assessed",
    mastery_threshold: 80,
  });
  const result = await row("pronunciation_results", {
    ...base,
    attempt_id: attempt.id,
    pronunciation_score: 95,
    passed: true,
    provider: "test_fixture",
    feedback: "Synthetic deletion QA fixture",
  });
  await row("pronunciation_letter_results", {
    ...base,
    result_id: result.id,
    letter: "ا",
    letter_score: 95,
  });
  await row("qaida_item_progress", {
    ...base,
    study_plan_item_id: plan.id,
    takhti_number: 1,
    item_id: practice.id,
    result_id: result.id,
    status: "completed",
    completed_at: now,
  });
  await row("takhti_completions", {
    ...base,
    study_plan_item_id: plan.id,
    takhti_number: 1,
    completed_items: 1,
    total_items: 1,
    evidence_source: "legacy",
  });
  await row("learner_reward_events", {
    ...base,
    kind: "daily_effort",
    stars: 1,
    reward_date: date,
    result_id: result.id,
  });

  const audio = new Uint8Array(364); // Silent PCM WAV.
  const view = new DataView(audio.buffer);
  for (
    const [offset, text] of [[0, "RIFF"], [8, "WAVE"], [12, "fmt "], [
      36,
      "data",
    ]] as const
  ) {
    audio.set(new TextEncoder().encode(text), offset);
  }
  view.setUint32(4, 356, true);
  view.setUint32(16, 16, true);
  view.setUint16(20, 1, true);
  view.setUint16(22, 1, true);
  view.setUint32(24, 16000, true);
  view.setUint32(28, 32000, true);
  view.setUint16(32, 2, true);
  view.setUint16(34, 16, true);
  view.setUint32(40, 320, true);
  const orphanPath = `${parentId}/${target.id}/qa-orphan.wav`;
  const siblingPath = `${parentId}/${sibling.id}/qa/keep.wav`;
  for (const upload of [path, orphanPath, siblingPath]) {
    must(
      await bucket.upload(upload, audio, { contentType: "audio/wav" }),
      "upload QA recording",
    );
  }
  before = await counts(target.id);
  assert(
    Object.values(before).every((count) => count > 0),
    "Not all 13 cascade tables were seeded",
  );
  checks.push("All 13 learner-related tables populated before deletion");
  console.log("QA fixtures ready in an isolated temporary family.");

  const unauthenticated = await guest.functions.invoke("delete-learner", {
    body: { child_id: target.id },
  });
  assert(
    unauthenticated.error?.context?.status === 401,
    "Guest deletion was not rejected with 401",
  );
  const forbidden = await foreign.functions.invoke("delete-learner", {
    body: { child_id: target.id },
  });
  assert(
    forbidden.error?.context?.status === 404,
    "Another parent's deletion was not rejected with 404",
  );
  assert(
    must(
      await admin.from("children").select("id").eq("id", target.id).single(),
      "check protected target",
    ),
    "Unauthorized request removed target",
  );
  must(await bucket.download(path), "check protected recording");
  checks.push(
    "Unauthenticated and foreign-parent deletion rejected; target and recording preserved",
  );

  const deletion = await owner.functions.invoke("delete-learner", {
    body: { child_id: target.id },
  });
  const response = must(deletion, "delete owned QA learner");
  assert(
    response?.deleted_child_id === target.id,
    "Deletion response did not confirm the child ID",
  );
  const deleted = must(
    await admin.from("children").select("id").eq("id", target.id).maybeSingle(),
    "check child deletion",
  );
  assert(deleted === null, "Deleted child remains in the database");
  after = await counts(target.id);
  assert(
    Object.values(after).every((count) => count === 0),
    "Learner-related records remain after deletion",
  );
  const remaining = must(
    await bucket.list(`${parentId}/${target.id}`),
    "check recording prefix",
  );
  assert(remaining?.length === 0, "Target recording prefix is not empty");
  // Bypass the CDN cache when checking deletion at the origin.
  await verifyOriginMissing(path, "nested");
  await verifyOriginMissing(orphanPath, "orphan");
  must(
    await admin.from("children").select("id").eq("id", sibling.id).single(),
    "check protected sibling",
  );
  const kept = must(
    await bucket.download(siblingPath),
    "check sibling recording",
  );
  assert(kept?.size === audio.length, "Sibling recording changed");
  must(
    await admin.from("profiles").select("id").eq("id", parentId).single(),
    "check parent preservation",
  );
  checks.push(
    "Child and all 13 related tables deleted, nested and orphan recordings removed",
  );
  checks.push("Sibling, sibling recording, and parent account preserved");
  completed = true;
} finally {
  await owner.auth.signOut({ scope: "global" });
  await foreign.auth.signOut({ scope: "global" });
  for (const userId of users) {
    const user = must(
      await admin.auth.admin.getUserById(userId),
      "verify QA cleanup ownership",
    ).user;
    assert(
      user?.user_metadata.deletion_qa_run === runId,
      "Refusing cleanup of an unmarked account",
    );
    await removeFolder(userId, {
      list: (prefix) => bucket.list(prefix, { limit: 100 }),
      remove: (paths) => bucket.remove(paths),
    });
    must(
      await admin.auth.admin.deleteUser(userId),
      "remove temporary QA account",
    );
    const remnants = await admin.from("children").select("id").eq(
      "parent_id",
      userId,
    );
    assert(
      !remnants.error && remnants.data.length === 0,
      "QA children remain after cleanup",
    );
  }
}
assert(completed, "Hosted deletion verification did not complete");
const evidence = {
  date: new Date().toISOString(),
  project_ref: "gfqzpfcxjkvfubaauzvx",
  checks,
  before,
  after,
  storage_verification: storageVerification,
  temporary_users_removed: users.length,
  synthetic_data_only: true,
};
await Deno.writeTextFile(
  "docs/evidence/learner-deletion-hosted-smoke.json",
  JSON.stringify(evidence, null, 2) + "\n",
);
console.log(
  JSON.stringify({
    status: "passed",
    checks,
    temporary_users_removed: users.length,
  }),
);
