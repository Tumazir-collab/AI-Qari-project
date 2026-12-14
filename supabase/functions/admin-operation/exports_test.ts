import { archive, csv, encodeBase64 } from "./exports.ts";
Deno.test("CSV quotes values and neutralizes spreadsheet formula prefixes", () => {
  const value = csv([{name: '=HYPERLINK("evil")', note: 'one,two\nthree', empty: null}]);
  if (!value.includes("\"'=HYPERLINK(\"\"evil\"\")\"") || !value.includes('"one,two\nthree"')) throw new Error(value);
});
Deno.test("Dataset archive uses bounded relative filenames and valid gzip", async () => {
  const bytes = await archive([{name: "manifest.json", bytes: new TextEncoder().encode('{"version":1}')}]);
  const tar = new Uint8Array(await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream("gzip"))).arrayBuffer());
  if (new TextDecoder().decode(tar.subarray(0,13)) !== 'manifest.json' || tar.length !== 2048) throw new Error('Invalid archive');
  let rejected = false;
  try { await archive([{name: '../secret', bytes: new Uint8Array()}]); } catch { rejected = true; }
  if (!rejected) throw new Error('Traversal was accepted');
});

Deno.test("Base64 encodes only the requested view, including trailing bytes", () => {
  const bytes = new Uint8Array([255, 0, 1, 2, 3, 255]);
  if (encodeBase64(bytes.subarray(1, 5)) !== "AAECAw==") throw new Error("Wrong view");
  if (encodeBase64(bytes.subarray(2, 2)) !== "") throw new Error("Wrong empty encoding");
});
