import { recordingSha256, requireRecordingIntegrity } from "./recording_integrity.ts";

Deno.test("recording evidence verifies exact bytes and rejects replacement or missing legacy digests", async () => {
  const original = new Blob(["abc"]);
  const digest = await recordingSha256(original);
  if (digest !== "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad") throw new Error("Invalid digest");
  await requireRecordingIntegrity(original, digest);
  for (const [audio, expected] of [[new Blob(["replacement"]), digest], [original, null], [original, "invalid"]] as const) {
    let rejected = false;
    try { await requireRecordingIntegrity(audio, expected); } catch { rejected = true; }
    if (!rejected) throw new Error("Unverified evidence was accepted");
  }
});
