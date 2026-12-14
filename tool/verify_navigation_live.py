"""Check navigation SQL using synthetic rows in a rolled-back transaction."""
import json
import os
from pathlib import Path
from urllib.parse import urlsplit
from uuid import uuid4
import check_learning_schema_parity as parity

dsn=os.environ['QARI_DATABASE_URL']
assert urlsplit(dsn).hostname=='db.gfqzpfcxjkvfubaauzvx.supabase.co','Unexpected target.'
parent,child=uuid4(),uuid4()
pg=parity.psycopg
connection=pg.connect(dsn,sslmode='require',connect_timeout=8,options='-c statement_timeout=15000 -c lock_timeout=5000')
checks=[]
def check(condition,label):
    assert condition,label
    checks.append(label)

try:
    with connection.cursor() as cur:
        cur.execute("insert into auth.users(id,instance_id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at) values(%s,'00000000-0000-0000-0000-000000000000','authenticated','authenticated',%s,'{}','{\"full_name\":\"Navigation smoke test\",\"terms_accepted\":true}',now(),now())",(parent,f'{parent}@local.test'))
        cur.execute('insert into public.children(id,parent_id,display_name) values(%s,%s,%s)',(child,parent,'Synthetic navigation fixture'))
        cur.execute("select set_config('request.jwt.claims',%s,true)",(json.dumps({'sub':str(parent),'role':'authenticated'}),))
        cur.execute('set local role authenticated')
        cur.execute("select public.save_study_routine(%s,array[1,2,3,4,5,6,7],'17:00',30,60,current_date)",(child,))
        cur.execute('select id from public.study_plan_items where child_id=%s order by lesson_date limit 1',(child,));plan=cur.fetchone()[0]
        cur.execute('select public.start_lesson_session(%s)',(plan,));session=cur.fetchone()[0];item=session['current_item_id']
        cur.execute('select public.learner_curriculum_summary(%s)',(child,));check(len(cur.fetchone()[0]['takhtis'])==12,'curriculum_has_12_takhtis')
        cur.execute('select count(*) from public.recitation_attempts where child_id=%s',(child,));check(cur.fetchone()[0]==0,'browse_has_no_attempt_side_effect')

        def assess(purpose):
            attempt,token=uuid4(),uuid4()
            cur.execute('select public.prepare_recitation(%s,%s,%s,%s)',(attempt,plan,item,purpose));a=cur.fetchone()[0]
            cur.execute('reset role')
            cur.execute("insert into storage.objects(bucket_id,name) values('recitation-recordings',%s)",(a['storage_path'],))
            cur.execute('select public.mark_recitation_uploaded(%s)',(attempt,))
            cur.execute('select public.claim_recitation(%s,%s,%s)',(attempt,parent,token))
            payload=json.dumps(dict(accuracy=90,fluency=90,completeness=90,pronunciation=90,provider='azure_speech',
                raw={'test':'rolled_back_sql_contract_test','not_audio_assessment':True},feedback='Synthetic SQL fixture',weak_letters=[],makharij_hints=[]))
            cur.execute("select public.finalize_recitation(%s,%s,%s::jsonb,'[]')",(attempt,token,payload));result=cur.fetchone()[0]
            cur.execute('set local role authenticated')
            return result

        lesson=assess('lesson')
        cur.execute('select public.complete_lesson_item(%s,%s,%s)',(session['id'],item,lesson['id']));updated=cur.fetchone()[0]
        cur.execute('select count(*) from public.learner_revision_items where child_id=%s',(child,));check(cur.fetchone()[0]==1,'verified_item_available_for_revision')
        revision=assess('revision')
        blocked=False
        try:
            with connection.transaction():
                cur.execute('select public.complete_lesson_item(%s,%s,%s)',(session['id'],item,revision['id']))
        except pg.errors.InsufficientPrivilege:
            blocked=True
        check(blocked,'revision_rejected_by_completion_rpc')
        cur.execute('select current_item_id from public.lesson_sessions where id=%s',(session['id'],));check(cur.fetchone()[0]==updated['current_item_id'],'revision_does_not_advance_queue')
        cur.execute('select public.replace_future_study_plan(%s,current_date,%s::jsonb)',(child,'[]'))
        cur.execute('select count(*) from public.lesson_sessions where id=%s',(session['id'],));check(cur.fetchone()[0]==1,'regeneration_preserves_started_session')
        cur.execute('select count(*) from public.learner_attempt_history where child_id=%s and practice_purpose=%s',(child,'revision'));check(cur.fetchone()[0]==1,'history_labels_revision')
        cur.execute('select public.learner_rewards_summary(%s)',(child,));check(cur.fetchone()[0]['total_stars']==1,'revision_does_not_duplicate_daily_reward')
        cur.execute("select set_config('request.jwt.claims',%s,true)",(json.dumps({'sub':str(uuid4()),'role':'authenticated'}),))
        cur.execute('select count(*) from public.learner_revision_items where child_id=%s',(child,));check(cur.fetchone()[0]==0,'revision_isolated_from_other_parent')
finally:
    connection.rollback()
    connection.close()

with pg.connect(dsn,sslmode='require',options='-c default_transaction_read_only=on') as connection:
    with connection.cursor() as cur:
        cur.execute('select count(*) from auth.users where id=%s',(parent,));check(cur.fetchone()[0]==0,'fixture_rolled_back')
        versions=['20260905074831','20260905075154','20260905075244','20260905090341','20260905094833']
        cur.execute('select version from supabase_migrations.schema_migrations where version=any(%s) order by version',(versions,));recorded=[r[0] for r in cur.fetchall()]
        check(recorded==versions,'migration_history_complete')
report={'target':urlsplit(dsn).hostname,'checks_passed':checks,'all_fixture_changes_rolled_back':True,'real_audio_assessment_tested':False,'migration_versions':recorded}
output=Path(__file__).resolve().parents[1]/'docs/evidence/navigation-live-smoke.json'
output.write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report))
