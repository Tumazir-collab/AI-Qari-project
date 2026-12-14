"""Compare the applied learning/rewards definitions without reading family data."""
import hashlib
import json
import os
from pathlib import Path
import sys

try:
    import psycopg
except ImportError:
    sys.path.insert(0,str(Path(os.environ.get('TEMP','/tmp'))/'qari-db-client'))
    import psycopg

TABLES=['qaida_practice_items','learner_reward_events','learner_reward_routines',
        'children','lesson_sessions','recitation_attempts','qaida_item_progress','takhti_completions']

def definitions(connection):
    with connection.cursor() as cur:
        cur.execute("""select n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||')',
          p.prosrc, p.prosecdef,p.proconfig,
          has_function_privilege('authenticated',p.oid,'EXECUTE'),has_function_privilege('anon',p.oid,'EXECUTE'),
          has_function_privilege('service_role',p.oid,'EXECUTE'),pg_get_function_result(p.oid),p.provolatile,l.lanname
          from pg_proc p join pg_namespace n on n.oid=p.pronamespace join pg_language l on l.oid=p.prolang
          where n.nspname='qari_private' or (n.nspname='public' and p.proname in
            ('start_lesson_session','prepare_recitation','mark_recitation_uploaded','claim_recitation','finalize_recitation',
             'complete_lesson_item','replace_future_study_plan','refresh_study_forecast','learner_progress_summary',
             'learner_dashboard_summary','save_study_routine','takhti_assessment_metrics','learner_rewards_summary','learner_curriculum_summary'))
          order by 1""")
        functions={row[0]:list(row[1:]) for row in cur.fetchall()}
        for value in functions.values(): value[0]=value[0].replace('\r\n','\n').strip()
        cur.execute("""select table_name,column_name,data_type,is_nullable,column_default from information_schema.columns
          where table_schema='public' and table_name=any(%s) order by table_name,ordinal_position""",(TABLES,))
        columns=cur.fetchall()
        cur.execute("""select c.relname,t.tgname,pg_get_triggerdef(t.oid) from pg_trigger t join pg_class c on c.oid=t.tgrelid
          join pg_namespace n on n.oid=c.relnamespace where not t.tgisinternal and n.nspname='public'
          and c.relname=any(%s) order by 1,2""",(TABLES+['child_study_routines'],))
        triggers=cur.fetchall()
        cur.execute("""select c.relname,c.relrowsecurity,p.polname,p.polcmd,p.polroles::regrole[]::text,
          pg_get_expr(p.polqual,p.polrelid),pg_get_expr(p.polwithcheck,p.polrelid)
          from pg_class c join pg_namespace n on n.oid=c.relnamespace left join pg_policy p on p.polrelid=c.oid
          where n.nspname='public' and c.relname=any(%s) order by 1,3""",(TABLES,))
        policies=cur.fetchall()
        cur.execute("""select c.relname,k.conname,pg_get_constraintdef(k.oid) from pg_constraint k join pg_class c on c.oid=k.conrelid
          join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relname=any(%s) order by 1,2""",(TABLES,))
        constraints=cur.fetchall()
        cur.execute("""select table_name,grantee,privilege_type from information_schema.role_table_grants
          where table_schema='public' and table_name=any(%s) and grantee in ('authenticated','anon','service_role') order by 1,2,3""",(TABLES,))
        grants=cur.fetchall()
        cur.execute("select id,lesson_item_id,takhti_number,item_order,display_text,reference_text from public.qaida_practice_items order by id")
        catalog=cur.fetchall()
        cur.execute("select c.relname,pg_get_viewdef(c.oid),c.reloptions from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relname in ('learner_attempt_history','learner_session_history','learner_revision_items') order by 1")
        views=cur.fetchall()
        cur.execute("select tablename,indexname,indexdef from pg_indexes where schemaname='public' and tablename=any(%s) order by 1,2",(TABLES,))
        indexes=cur.fetchall()
        return dict(functions=functions,columns=columns,triggers=triggers,policies=policies,constraints=constraints,grants=grants,catalog=catalog,views=views,indexes=indexes)

def compare(local,remote):
    differences=[]
    for group in local:
        if group=='functions':
            for key,value in local[group].items():
                if remote[group].get(key)!=value: differences.append(f'function:{key}')
        elif group in ('columns','constraints'):
            if not {json.dumps(x,default=str) for x in local[group]} <= {json.dumps(x,default=str) for x in remote[group]}: differences.append(group)
        elif local[group]!=remote[group]: differences.append(group)
    return differences

def main():
    remote=os.environ['QARI_DATABASE_URL']
    with psycopg.connect('postgresql://postgres:postgres@127.0.0.1:54322/postgres',options='-c default_transaction_read_only=on') as local_conn, psycopg.connect(remote,sslmode='require',connect_timeout=8,options='-c default_transaction_read_only=on -c statement_timeout=15000') as remote_conn:
        local=definitions(local_conn);live=definitions(remote_conn)
        report={'differences':compare(local,live),'catalog_items':len(live['catalog']),
                'functions_compared':len(local['functions']), 'remote_host':remote_conn.info.host,
                'remote_fingerprint':hashlib.sha256(json.dumps(live,default=str,sort_keys=True).encode()).hexdigest(),
                'preserved_extra_columns':[list(x) for x in live['columns'] if x not in local['columns']]}
        print(json.dumps(report))
        if report['differences']:
            for group in ('columns','triggers','policies','constraints','grants','views'):
                if group in report['differences']:
                    a={json.dumps(x,default=str) for x in local[group]};b={json.dumps(x,default=str) for x in live[group]}
                    print(json.dumps({'group':group,'local_only':sorted(a-b),'remote_only':sorted(b-a)}))
        if not report['differences']:
            path=Path(__file__).resolve().parents[1]/os.environ.get('QARI_PARITY_REPORT','docs/evidence/navigation-schema-parity.json')
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_text(json.dumps(report,indent=2),encoding='utf-8')
        return report

if __name__=='__main__':main()
