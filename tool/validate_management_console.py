"""Run migrations/tests only against the explicitly named disposable local stack."""
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
CONTAINER = "supabase_db_management-validation"


def sql(source: str, database: str = "console_tests") -> str:
    result = subprocess.run(
        ["docker", "exec", "-i", CONTAINER, "psql", "-X", "-U", "supabase_admin",
         "-d", database, "-v", "ON_ERROR_STOP=1", "-At"],
        input=source.encode("utf-8"), capture_output=True,
    )
    if result.returncode:
        raise RuntimeError(result.stderr.decode("utf-8", errors="replace")[-5000:])
    return result.stdout.decode("utf-8", errors="replace")


def transaction_body(source: str) -> str:
    return re.sub(r"(?im)^\s*(begin|commit);\s*$", "", source)


def main() -> None:
    if sql("select count(*) from pg_database where datname='console_tests';", "postgres").strip() == '0':
        if sql("select to_regclass('qari_private.console_release') is not null;", "postgres").strip() == 't':
            raise RuntimeError("Start a fresh management-validation stack before creating the baseline test database.")
        dump = subprocess.check_output(["docker", "exec", CONTAINER, "pg_dump", "-U", "supabase_admin", "-d", "postgres", "--no-owner"])
        sql("create database console_tests;", "postgres")
        restored = subprocess.run(["docker", "exec", "-i", CONTAINER, "psql", "-X", "-U", "supabase_admin", "-d", "console_tests", "-v", "ON_ERROR_STOP=1"], input=dump, capture_output=True)
        if restored.returncode:
            raise RuntimeError(restored.stderr.decode(errors="replace")[-2000:])
    sql("create schema if not exists console_validation; create table if not exists console_validation.applied(name text primary key);")
    applied = set(sql("select name from console_validation.applied;").splitlines())
    all_migrations = sorted((ROOT / "supabase/migrations").glob("*.sql"))
    console_start = next(f.name for f in all_migrations if "management_console" in f.name)
    for file in all_migrations:
        if file.name >= console_start or file.name in applied:
            continue
        if file.name.startswith("20261014120433"):
            sql("""insert into auth.users(id,email,raw_app_meta_data,raw_user_meta_data)
                values('00000000-0000-0000-0000-000000000123','tzay9002@gmail.com','{}',
                '{"full_name":"Local migration fixture","terms_accepted":true}') on conflict(id) do nothing;""")
        sql(file.read_text(encoding="utf-8-sig"))
        sql(f"insert into console_validation.applied values('{file.name}');")
        print("BASE", file.name, flush=True)
    migrations = [f for f in all_migrations if f.name >= console_start]
    script = "begin;\n" + "\n".join(transaction_body(f.read_text(encoding="utf-8-sig")) for f in migrations)
    test = ROOT / "supabase/tests/management_console.sql"
    if test.exists():
        script += "\n" + transaction_body(test.read_text(encoding="utf-8"))
    script += "\nrollback;"
    output = sql(script)
    failures = [line for line in output.splitlines() if re.search(r"\bnot ok\b", line)]
    print("\n".join(line for line in output.splitlines() if re.match(r"(ok|not ok|1\.\.)", line)))
    if failures:
        raise RuntimeError("SQL assertions failed: " + "\n".join(failures))
    print(f"Validated {len(migrations)} console migrations in a rolled-back transaction.")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
