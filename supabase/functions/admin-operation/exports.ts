export { encodeBase64 } from "../_shared/base64.ts";
const encoder = new TextEncoder();
export function csv(rows: Record<string, unknown>[]): string {
  const columns = Object.keys(rows[0] ?? {});
  const cell = (value: unknown) => {
    let text = value == null ? "" : typeof value === "object" ? JSON.stringify(value) : String(value);
    if (/^[\s]*[=+\-@\t\r]/.test(text)) text = "'" + text;
    return '"' + text.replaceAll('"', '""') + '"';
  };
  return [columns.map(cell).join(","), ...rows.map(row => columns.map(key => cell(row[key])).join(","))].join("\r\n");
}
export async function archive(files: { name: string; bytes: Uint8Array }[]): Promise<Uint8Array<ArrayBuffer>> {
  let size = 1024;
  for (const f of files) {
    if (!/^(manifest\.json|audio\/[0-9a-f-]{36}\.wav)$/.test(f.name)) throw new Error("Unsafe archive name.");
    size += 512 + Math.ceil(f.bytes.length / 512) * 512;
  }
  if (size > 19000000) throw new Error("Export exceeds the package limit.");
  const tar = new Uint8Array(size); let offset = 0;
  for (const f of files) {
    const header = tar.subarray(offset, offset + 512);
    const put = (at: number, value: string) => header.set(encoder.encode(value), at);
    put(0, f.name); put(100, "0000600\0"); put(108, "0000000\0"); put(116, "0000000\0");
    put(124, f.bytes.length.toString(8).padStart(11, "0") + "\0"); put(136, "00000000000\0");
    put(148, "        "); put(156, "0"); put(257, "ustar\0"); put(263, "00");
    put(148, header.reduce((a,b) => a+b, 0).toString(8).padStart(6, "0") + "\0 ");
    offset += 512; tar.set(f.bytes, offset); offset += Math.ceil(f.bytes.length / 512) * 512;
  }
  return new Uint8Array(await new Response(new Blob([tar]).stream().pipeThrough(new CompressionStream("gzip"))).arrayBuffer());
}
