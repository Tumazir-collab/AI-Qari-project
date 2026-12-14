-- Trusted operator only. psql -v owner_email='designated-account@example.com' -f this-file.sql
-- Run in staging first.
select set_config('console.bootstrap_owner_email', :'owner_email', false);
begin;
do $$ declare person public.profiles%rowtype;
begin
 select * into strict person from public.profiles where lower(email)=lower(current_setting('console.bootstrap_owner_email'));
 if not exists(select 1 from auth.users where id=person.id and email_confirmed_at is not null) then raise exception 'Owner must have a confirmed existing sign-in.'; end if;
 perform pg_advisory_xact_lock(hashtextextended('console_owner_membership',0));
 insert into public.admin_users(user_id,display_name,role,is_active) values(person.id,person.full_name,'owner',true)
 on conflict(user_id) do update set role='owner',is_active=true,revision=public.admin_users.revision+1;
 insert into qari_private.admin_audit(actor_id,action,subject_id,request_id,reason,changes)
 values(person.id,'bootstrap_owner',person.id::text,gen_random_uuid(),'Trusted operator bootstrapped the designated owner','{"role":"owner"}');
end $$;
commit;
