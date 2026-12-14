"""Prepare the incremental Module 8 SQL Editor script, without earlier migrations."""
from pathlib import Path

root = Path(__file__).resolve().parents[1]
source = root / 'supabase/migrations/20260905090341_module8_rewards.sql'
output = root / 'docs/APPLY_MODULE8_REWARDS.sql'
sql = source.read_text(encoding='utf-8')
output.write_text('''-- AI.QARI Module 8: NEW incremental rewards/streaks migration.
-- Run ONCE in the existing AI.QARI Supabase project's SQL Editor as postgres.
-- Requires the previously applied reliable-learning SQL. Do NOT rerun that bundle.
-- Existing activity receives no backfilled rewards. No account/history reset is performed.
-- Existing assess-recitation code already forwards the extended finalization response:
-- if the prior version (index.ts + assessment.ts) is deployed, no new Edge deploy is needed.
-- Then install the matching Flutter build. SQL Editor does not record CLI migration history;
-- reconcile version 20260905090341 as applied before a later CLI db push.

begin;

''' + sql.rstrip() + '\n\ncommit;\n', encoding='utf-8')
assert sql.rstrip() in output.read_text(encoding='utf-8')
print(f'Created {output}; verified exact migration content.')
