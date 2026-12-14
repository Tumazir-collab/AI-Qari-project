-- Deploy audio-cleanup before scheduling the job.
-- Store console_supabase_url and console_service_role_key in Vault.
create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;
select cron.schedule('console-audio-cleanup','* * * * *',
 'select qari_private.dispatch_audio_cleanup();');
select jobname,schedule,active from cron.job where jobname='console-audio-cleanup';
