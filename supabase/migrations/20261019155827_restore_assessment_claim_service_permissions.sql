begin;

-- The service-only claim RPC now checks account state and existing reviews.
grant execute on function qari_private.account_active(uuid) to service_role;
grant select (attempt_id) on qari_private.assessment_reviews to service_role;

commit;
