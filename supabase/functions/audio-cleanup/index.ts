import { createClient } from "npm:@supabase/supabase-js@2";
import { createHandler } from "./handler.ts";
const url = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {auth:{persistSession:false,autoRefreshToken:false}});
Deno.serve(createHandler({
  claim: async (authorization, token) => {
    const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: {headers: {Authorization: authorization}}, auth: {persistSession:false,autoRefreshToken:false},
    });
    return await caller.rpc("claim_audio_cleanup", {p_token:token});
  },
  remove: async paths => await admin.storage.from("console-exports").remove(paths),
  finish: async (id, token, success) => await admin.rpc("finish_audio_cleanup", {p_job_id:id,p_token:token,p_success:success}),
}));
