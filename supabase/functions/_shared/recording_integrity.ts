export async function recordingSha256(audio: Blob): Promise<string> {
  return Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", await audio.arrayBuffer())))
    .map((value) => value.toString(16).padStart(2, "0")).join("");
}

export async function requireRecordingIntegrity(audio: Blob, expected: unknown): Promise<void> {
  if (typeof expected !== "string" || !/^[0-9a-f]{64}$/.test(expected) ||
    await recordingSha256(audio) !== expected) {
    throw new Error("The recording does not match its assessment evidence. Record again.");
  }
}
