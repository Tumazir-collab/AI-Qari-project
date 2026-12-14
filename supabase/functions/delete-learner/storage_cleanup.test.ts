import { test } from "node:test";
import assert from "node:assert/strict";
import { removeFolder } from "./storage_cleanup.ts";

test("nested recordings are removed across pages without touching siblings", async () => {
  const paths = new Set([
    ...Array.from({ length: 240 }, (_, i) => `parent/child/plan/item/${i}.wav`),
    "parent/child/orphan.wav",
    "parent/sibling/keep.wav",
    "other/child/keep.wav",
  ]);
  await removeFolder("parent/child", {
    list: async (prefix) => {
      const entries = new Map<string, { name: string; id: string | null }>();
      for (const path of paths) {
        if (!path.startsWith(prefix + "/")) continue;
        const parts = path.slice(prefix.length + 1).split("/");
        entries.set(parts[0], {
          name: parts[0],
          id: parts.length === 1 ? path : null,
        });
      }
      return { data: [...entries.values()].slice(0, 100), error: null };
    },
    remove: async (files) => {
      for (const path of files) paths.delete(path);
      return { error: null };
    },
  });
  assert.deepEqual([...paths], [
    "parent/sibling/keep.wav",
    "other/child/keep.wav",
  ]);
});
test("listing and removal errors propagate instead of claiming cleanup", async () => {
  const storage = {
    list: async () => ({ data: [{ name: "clip.wav", id: "id" }], error: null }),
    remove: async () => ({ error: new Error("storage down") }),
  };
  await assert.rejects(removeFolder("parent/child", storage), /storage down/);
  await assert.rejects(
    removeFolder("parent/child", {
      ...storage,
      list: async () => ({ data: null, error: new Error("list failed") }),
    }),
    /list failed/,
  );
});
