import { runAssessment } from "../assess-recitation/runner.ts";
import { archive, csv, encodeBase64 } from "./exports.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { createHandler } from "./handler.ts";
import { removeFolder } from "../delete-learner/storage_cleanup.ts";
import { requireRecordingIntegrity } from "../_shared/recording_integrity.ts";

const url = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false, autoRefreshToken: false } });
const recordings = admin.storage.from("recitation-recordings");
function check(error: unknown) { if (error) throw new Error("External operation failed."); }

Deno.serve((request) => {
 let teacherAudio: Uint8Array<ArrayBuffer> | null = null;
 return createHandler({
  prepare: async (authorization, input) => {
    const user = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, { global: { headers: { Authorization: authorization } } });
    const { data: identity, error: authError } = await user.auth.getUser();
    if (authError || !identity.user) throw new Error("Unauthorized");
    let values = (input.values ?? {}) as Record<string, unknown>;
    if (input.action === 'upload_teacher') {
      const encoded = values.audio_base64;
      if (typeof encoded !== 'string' || encoded.length > 2700000) throw new Error('Invalid audio upload.');
      teacherAudio = Uint8Array.from(atob(encoded), c => c.charCodeAt(0));
      if (teacherAudio.length < 45 || teacherAudio.length > 2000000 || new TextDecoder().decode(teacherAudio.slice(0,4)) !== 'RIFF' || new TextDecoder().decode(teacherAudio.slice(8,12)) !== 'WAVE') throw new Error('Upload a WAV recording.');
      const hash = Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', teacherAudio))).map(x => x.toString(16).padStart(2,'0')).join('');
      values = {sha256: hash, size_bytes: teacherAudio.length};
    }
    const { data, error } = await user.rpc("admin_prepare_operation", {
      p_request_id: input.request_id, p_action: input.action, p_subject_id: input.subject_id,
      p_values: values, p_reason: input.reason,
    });
    check(error); return data.operation_id;
  },
  claim: async (id, token) => {
    const { data, error } = await admin.rpc("admin_claim_operation", { p_operation_id: id, p_token: token });
    check(error); return data;
  },
  execute: async (operation) => {
    const p = operation.parameters;
    switch (operation.action) {
      case "retry_assessment": {
        const result = await runAssessment(admin, String(p.parent_id), String(p.attempt_id));
        if (result.in_progress) throw new Error('Assessment is still running.');
        return {response: {completed: true}, auditResult: {completed: true}};
      }
      case "service_health": {
        const endpoint = Deno.env.get('MODAL_PRONUNCIATION_URL')!;
        if (new URL(endpoint).protocol !== 'https:') throw new Error('Service unavailable.');
        const response = await fetch(endpoint.replace(/\/$/,'')+'/health', {redirect:'error',headers:{'Modal-Key':Deno.env.get('MODAL_PROXY_KEY')!,'Modal-Secret':Deno.env.get('MODAL_PROXY_SECRET')!},signal:AbortSignal.timeout(15000)});
        if (!response.ok) throw new Error('Service unavailable.');
        const health = await response.json();
        const safe = {ready:health.ready===true,zipformer_ready:health.zipformer?.ready===true,service_version:String(health.service_version??''),retains_recordings:health.retains_recordings!==false};
        return {response:safe,auditResult:safe};
      }
      case "verify_catalog": {
        const catalog = await admin.rpc('service_catalog', {p_release_id: p.release_id}); check(catalog.error);
        const endpoint = Deno.env.get('MODAL_PRONUNCIATION_URL')!;
        if (new URL(endpoint).protocol !== 'https:') throw new Error('Service unavailable.');
        const response = await fetch(endpoint.replace(/\/$/,'')+'/catalog/verify', {method:'POST',redirect:'error',
          headers:{'Content-Type':'application/json','Modal-Key':Deno.env.get('MODAL_PROXY_KEY')!,'Modal-Secret':Deno.env.get('MODAL_PROXY_SECRET')!},
          body:JSON.stringify({catalog:catalog.data}),signal:AbortSignal.timeout(60000)});
        if (!response.ok) throw new Error('Catalog verification failed.');
        const result = await response.json();
        if (result.sha256 !== catalog.data.sha256 || result.catalog_id !== p.release_id) throw new Error('Version mismatch.');
        const saved = await admin.rpc('service_ack_catalog',{p_release_id:p.release_id,p_sha256:result.sha256,p_service_revision:result.service_version});check(saved.error);
        return {response:{verified:true,service_revision:result.service_version},auditResult:{verified:true,sha256:result.sha256}};
      }
      case "upload_teacher": {
        if (!teacherAudio) throw new Error('Recording is required.');
        const path = operation.id + '/teacher.wav';
        const uploaded = await admin.storage.from('teacher-recordings').upload(path,teacherAudio,{contentType:'audio/wav',upsert:true});check(uploaded.error);
        const saved = await admin.rpc('admin_register_teacher',{p_operation_id:operation.id});check(saved.error);
        return {response:{teacher_audio_path:saved.data},auditResult:{teacher_audio_path:saved.data}};
      }
      case "export_report": {
        const report = await admin.rpc('admin_export_report',{p_operation_id:operation.id});check(report.error);
        return {response:{download_base64:encodeBase64(new TextEncoder().encode(csv(report.data.rows))),filename:'learning-report.csv',content_type:'text/csv'},auditResult:{rows:report.data.rows.length}};
      }
      case "export_dataset": {
        const dataset = await admin.rpc('admin_prepare_dataset',{p_operation_id:operation.id});check(dataset.error);
        const files = []; const records = [];
        for (const record of dataset.data.records) {
          const audio = await recordings.download(record.storage_path); check(audio.error);
          await requireRecordingIntegrity(audio.data!, record.audio_sha256);
          const bytes = new Uint8Array(await audio.data!.arrayBuffer());
          const {child_id: _child, storage_path: _path, consent_revision: _consent, audio_sha256: sha256, ...safe} = record;
          const name = 'audio/' + record.entry_id + '.wav';
          records.push({...safe,audio_file:name,sha256}); files.push({name,bytes});
        }
        const manifest = {schema_version:1,export_id:operation.id,created_at:new Date().toISOString(),records};
        files.unshift({name:'manifest.json',bytes:new TextEncoder().encode(JSON.stringify(manifest,null,2))});
        const bytes = await archive(files); const path = operation.id+'/dataset.tar.gz';
        const uploaded = await admin.storage.from('console-exports').upload(path,bytes,{contentType:'application/gzip',upsert:true});check(uploaded.error);
        const finalized = await admin.rpc('admin_finalize_dataset',{p_operation_id:operation.id,p_manifest:manifest,p_object_path:path});
        if (finalized.error) { await admin.storage.from('console-exports').remove([path]); throw new Error('Export permission changed.'); }
        return {response:{export_id:operation.id,recordings:records.length,expires_in_hours:24},auditResult:{export_id:operation.id,recordings:records.length}};
      }
      case "download_export": {
        const path = await admin.rpc('admin_download_export',{p_operation_id:operation.id});check(path.error);
        const file = await admin.storage.from('console-exports').download(path.data);check(file.error);
        // Consent can change during the download.
        const recheck = await admin.rpc('admin_download_export',{p_operation_id:operation.id});check(recheck.error);
        return {response:{download_base64:encodeBase64(new Uint8Array(await file.data!.arrayBuffer())),filename:'dataset.tar.gz',content_type:'application/gzip'},auditResult:{downloaded:true}};
      }
      case "playback":
      case "teacher_playback": {
        const bucket = operation.action === "teacher_playback" ? admin.storage.from("teacher-recordings") : recordings;
        if (operation.action === "playback") {
          const evidence = await admin.from('recitation_attempts').select('audio_sha256').eq('id', p.attempt_id).single();
          check(evidence.error);
          const audio = await recordings.download(String(p.storage_path)); check(audio.error);
          await requireRecordingIntegrity(audio.data!, evidence.data?.audio_sha256);
        }
        const { data, error } = await bucket.createSignedUrl(String(p.storage_path), 300);
        check(error);
        return { response: { url: data!.signedUrl, expires_in: 300 }, auditResult: { expires_in: 300 } };
      }
      case "password_recovery": {
        const redirectTo = Deno.env.get("APP_AUTH_REDIRECT_URL");
        if (!redirectTo) throw new Error("Auth redirect is not configured.");
        const { error } = await admin.auth.resetPasswordForEmail(String(p.email), { redirectTo });
        check(error); break;
      }
      case "parent_name": {
        const { error } = await admin.auth.admin.updateUserById(String(p.user_id), { user_metadata: { full_name: p.full_name } });
        check(error); break;
      }
      case "suspend_account":
      case "reactivate_account": {
        const { error } = await admin.auth.admin.updateUserById(String(p.user_id), { ban_duration: operation.action === "suspend_account" ? "876000h" : "none" });
        check(error); break;
      }
      case "delete_learner": {
        const { data: cleanup, error: cleanupError } = await admin.rpc("admin_cleanup_learner_artifacts", { p_operation_id: operation.id });
        check(cleanupError);
        if (cleanup.export_paths.length) check((await admin.storage.from('console-exports').remove(cleanup.export_paths)).error);
        await removeFolder(`${p.parent_id}/${p.child_id}`, {
          list: (prefix) => recordings.list(prefix, { limit: 100, offset: 0, sortBy: { column: "name", order: "asc" } }),
          remove: (paths) => recordings.remove(paths),
        });
        const { error } = await admin.from("children").delete().eq("id", p.child_id).eq("parent_id", p.parent_id);
        check(error); break;
      }
      default: throw new Error("Operation handler is not available.");
    }
    return { response: { completed: true }, auditResult: { completed: true } };
  },
  finish: async (id, token, success, result) => {
    const { error } = await admin.rpc("admin_finish_operation", { p_operation_id: id, p_token: token, p_success: success, p_result: result });
    check(error);
  },
})(request);
});
