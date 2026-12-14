import { createClient } from "npm:@supabase/supabase-js@2";
import { createHandler } from "./handler.ts";
import { removeFolder } from "./storage_cleanup.ts";

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  {
    auth: { persistSession: false, autoRefreshToken: false },
  },
);
const recordings = admin.storage.from("recitation-recordings");

Deno.serve((request) => {
 const user = createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_ANON_KEY')!,{global:{headers:{Authorization:request.headers.get('Authorization')??''}}});
 return createHandler({
  authenticate: async (request) => {
    const header = request.headers.get("Authorization") ?? "";
    if (!header.startsWith("Bearer ")) return null;
    const { data, error } = await admin.auth.getUser(header.slice(7));
    return error ? null : data.user?.id ?? null;
  },
  ownsLearner: async (parentId, childId) => {
    const { data, error } = await user.rpc("learner_audio_consent", {p_child_id:childId});
    if (error) throw error;
    return data != null;
  },
  removeRecordings: async (parentId, childId) => {
    const cleanup = await admin.rpc('parent_cleanup_manifest',{p_parent_id:parentId,p_child_id:childId});
    if (cleanup.error) throw cleanup.error;
    if (cleanup.data.export_paths.length) {
      const removed = await admin.storage.from('console-exports').remove(cleanup.data.export_paths);
      if (removed.error) throw removed.error;
    }
    await removeFolder(`${parentId}/${childId}`, {
      list: (prefix) =>
        recordings.list(prefix, {
          limit: 100,
          offset: 0,
          sortBy: { column: "name", order: "asc" },
        }),
      remove: (paths) => recordings.remove(paths),
    });
  },
  deleteLearner: async (parentId, childId) => {
    const { data, error } = await admin.from("children").delete()
      .eq("id", childId).eq("parent_id", parentId).select("id").single();
    if (error || data?.id !== childId) {
      throw error ?? new Error("Deletion was not confirmed.");
    }
  },
})(request);
});
