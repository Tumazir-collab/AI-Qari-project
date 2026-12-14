import { runAssessment } from "./runner.ts";
import { recordingSha256 } from "../_shared/recording_integrity.ts";
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";

for (const failure of [null, "claim", "seal_recording", "save_result"]) {
  Deno.test(`assessment seals evidence and respects its lease (${failure ?? "success"})`, async () => {
    const audio = new Blob([new Uint8Array(100)]);
    const digest = await recordingSha256(audio);
    const lease = "00000000-0000-4000-8000-000000000001";
    const calls: string[] = [];
    const failureFilters: unknown[][] = [];
    let raw: Record<string, unknown> | undefined;
    const admin = {
      rpc: (name: string, values: any) => {
        calls.push(name);
        if (name === "claim_recitation" && failure === "claim") return Promise.resolve({ error: { code: "42501" } });
        if (name === "claim_recitation") return Promise.resolve({ data: { attempt: { id: "recording", practice_item_id: "word", storage_path: "private/path.wav", expected_text: "word" } }, error: null });
        if (name === "seal_recitation_recording") {
          if (values.p_sha256 !== digest || values.p_token !== lease) throw new Error("Wrong sealed evidence");
          return Promise.resolve({ error: failure === "seal_recording" ? new Error("Recording evidence mismatch") : null });
        }
        if (failure === "save_result") return Promise.resolve({ error: { code: "40001", message: "private database details" } });
        raw = values.p_assessment.raw;
        return Promise.resolve({ data: values.p_assessment, error: null });
      },
      storage: { from: () => ({ download: () => Promise.resolve({ data: audio, error: null }) }) },
      from: (table: string) => {
        const chain = { select: () => chain, update: () => chain, eq: (column: string, value: unknown) => {
          if (table === "recitation_attempts") failureFilters.push([column, value]);
          return chain;
        }, order: () => Promise.resolve({ data: [], error: null }) };
        return chain;
      },
    } as unknown as SupabaseClient;
    const originalFetch = globalThis.fetch;
    const originalError = console.error;
    const errors: unknown[][] = [];
    console.error = (...args) => { errors.push(args); };
    const env = ["MODAL_PRONUNCIATION_URL", "MODAL_PROXY_KEY", "MODAL_PROXY_SECRET"];
    const old = env.map((name) => Deno.env.get(name));
    env.forEach((name) => Deno.env.set(name, name === "MODAL_PRONUNCIATION_URL" ? "https://models.test" : "test"));
    globalThis.fetch = (async (_url: unknown, init: RequestInit) => {
      calls.push("inference");
      const request = JSON.parse(String(init.body));
      return Response.json({ item_id: "word", attempt_id: request.attempt_id, status: "ok", verdict: "match", expected_phonemes: "word", observed_phonemes: "word", differences: [], audio_sha256: "untrusted provider value" });
    }) as typeof fetch;
    try {
      let rejected = false;
      try { await runAssessment(admin, "parent", "recording", lease); } catch { rejected = true; }
      if (rejected !== !!failure) throw new Error("Unexpected assessment outcome");
      const expectedFilters = failure && failure !== "claim" ? [["id", "recording"], ["processing_token", lease], ["status", "submitted"]] : [];
      if (JSON.stringify(failureFilters) !== JSON.stringify(expectedFilters)) throw new Error("Wrong failure update scope");
      if (failure) {
        const databaseCode = failure === "claim" ? "42501" : failure === "save_result" ? "40001" : null;
        const expected = [["[assess-recitation] failed", { attemptId: "recording", stage: failure, databaseCode, providerStatus: null }]];
        if (JSON.stringify(errors) !== JSON.stringify(expected)) throw new Error("Wrong failure context");
        if (failure !== "save_result" && (calls.includes("inference") || calls.includes("finalize_recitation"))) {
          throw new Error("Unverified recording reached inference/finalization");
        }
      } else if (calls.join(",") !== "claim_recitation,seal_recitation_recording,inference,finalize_recitation" || raw?.audio_sha256 !== digest) {
        throw new Error("Downloaded evidence was not bound to the saved result");
      }
    } finally {
      console.error = originalError;
      globalThis.fetch = originalFetch;
      env.forEach((name, i) => old[i] === undefined ? Deno.env.delete(name) : Deno.env.set(name, old[i]!));
    }
  });
}
