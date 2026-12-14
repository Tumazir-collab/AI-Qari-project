"""Bundle the learning migrations for the SQL Editor."""
from pathlib import Path

root = Path(__file__).resolve().parents[1]
names = [
    "20260905074831_reliable_learning_foundation.sql",
    "20260905075154_seed_practice_catalog.sql",
    "20260905075244_learning_forecast_and_history.sql",
]
sources = [(root / "supabase" / "migrations" / name).read_text(encoding="utf-8") for name in names]
header = """-- AI.QARI: reliable learning and parent history
-- Run ONCE in the existing AI.QARI project's Supabase SQL Editor as postgres.
-- Requires the existing schema/migrations through 20260828063432.
-- This file contains all three new migrations. Do not also run them separately.
-- BEGIN/COMMIT makes the update atomic: an error rolls back this execution.
-- After success, deploy the updated assess-recitation Edge Function together
-- with assessment.ts, then use the matching app version. Old app versions
-- cannot use the revoked client-score completion RPC.
-- Manual SQL Editor execution does not update Supabase CLI migration history.
-- Before a future CLI db push, reconcile these three versions as applied.

begin;

"""
parts = [f"-- SOURCE: {name}\n{source.rstrip()}\n" for name, source in zip(names, sources)]
output = root / "docs" / "APPLY_RELIABLE_LEARNING.sql"
output.write_text(header + "\n".join(parts) + "\ncommit;\n", encoding="utf-8")

bundled = output.read_text(encoding="utf-8")
for source in sources:
    assert source.rstrip() in bundled, "Bundle differs from source migration"
assert bundled.rstrip().endswith("commit;")
print(f"Created {output}\nVerified all 3 source migrations, {len(bundled.splitlines())} lines.")
