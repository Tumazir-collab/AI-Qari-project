"""Export the deployed navigation migration as a fallback, without old migrations."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]
source=root/'supabase/migrations/20260905094833_learn_revision_navigation.sql'
sql=source.read_text(encoding='utf-8')
output=root/'docs/APPLY_LEARN_REVISION_NAVIGATION.sql'
output.write_text('''-- AI.QARI Learn/Practice navigation migration 20260905094833.
-- Already applied to the authorized hosted project by this task.
-- FALLBACK ONLY: run once on a target where this version has NOT been applied.
-- Requires the learning foundation and Module 8 migrations; do not rerun those bundles.
-- This file contains no credentials and does not reset family data.

begin;

'''+sql.rstrip()+"\n\nnotify pgrst,'reload schema';\ncommit;\n",encoding='utf-8')
assert sql.rstrip() in output.read_text(encoding='utf-8')
print(f'Exported {output}')
