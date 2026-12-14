"""Two real concurrent finalizers against a disposable LOCAL Supabase database."""
import concurrent.futures
import json
import os
from pathlib import Path
import sys
import threading
from urllib.parse import urlsplit
from uuid import uuid4

try:
    import psycopg
except ImportError:
    sys.path.insert(0, str(Path(os.environ.get('TEMP', '/tmp')) / 'qari-db-client'))
    import psycopg

dsn = os.environ.get('QARI_TEST_DATABASE_URL', 'postgresql://postgres:postgres@127.0.0.1:54322/postgres')
assert urlsplit(dsn).hostname in ('localhost', '127.0.0.1', '::1'), 'Use a disposable local database.'
parent, child = uuid4(), uuid4()
claims = json.dumps({'sub': str(parent), 'role': 'authenticated'})
attempts = []
barrier = threading.Barrier(2)

def worker(attempt):
    with psycopg.connect(dsn) as connection:
        with connection.cursor() as cur:
            token = uuid4()
            cur.execute("select set_config('request.jwt.claims',%s,true)", (claims,))
            barrier.wait(timeout=10)
            cur.execute('select public.claim_recitation(%s,%s,%s)', (attempt,parent,token))
            data = json.dumps(dict(accuracy=65,fluency=65,completeness=65,pronunciation=65,
                                  provider='azure_speech',raw={},feedback='Concurrent test',weak_letters=[],makharij_hints=[]))
            cur.execute('select public.finalize_recitation(%s,%s,%s::jsonb,%s::jsonb)',(attempt,token,data,'[]'))
            result = cur.fetchone()[0]
            cur.execute('select pg_sleep(0.3)')
            return result.get('new_reward')

try:
    with psycopg.connect(dsn) as connection:
        with connection.cursor() as cur:
            cur.execute("insert into auth.users(id,instance_id,aud,role,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at) values(%s,'00000000-0000-0000-0000-000000000000','authenticated','authenticated',%s,'{}','{\"full_name\":\"Concurrency test\",\"terms_accepted\":true}',now(),now())",(parent,f'{parent}@local.test'))
            cur.execute('insert into public.children(id,parent_id,display_name) values(%s,%s,%s)',(child,parent,'Concurrent learner'))
            cur.execute("select set_config('request.jwt.claims',%s,true)",(claims,))
            cur.execute("select public.save_study_routine(%s,array[1,2,3,4,5,6,7],'17:00',30,60,current_date)",(child,))
            cur.execute('select id from public.study_plan_items where child_id=%s order by lesson_date limit 1',(child,))
            plan = cur.fetchone()[0]
            cur.execute('select public.start_lesson_session(%s)',(plan,))
            item = cur.fetchone()[0]['current_item_id']
            for _ in range(2):
                attempt = uuid4()
                cur.execute('select public.prepare_recitation(%s,%s,%s)',(attempt,plan,item))
                record = cur.fetchone()[0]
                cur.execute("insert into storage.objects(bucket_id,name) values('recitation-recordings',%s)",(record['storage_path'],))
                cur.execute('select public.mark_recitation_uploaded(%s)',(attempt,))
                attempts.append(attempt)
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        receipts = list(pool.map(worker,attempts))
    with psycopg.connect(dsn) as connection:
        with connection.cursor() as cur:
            cur.execute('select count(*),sum(stars) from public.learner_reward_events where child_id=%s',(child,))
            assert cur.fetchone() == (1,1), 'Concurrent attempts duplicated the daily reward.'
            cur.execute('select count(*) from public.pronunciation_results where child_id=%s',(child,))
            assert cur.fetchone()[0] == 2, 'Both assessments should commit.'
    assert sum(receipt is not None for receipt in receipts)==1, 'Exactly one response should animate an award.'
    print('PASS: two concurrent assessments, one daily star, one new-award receipt.')
finally:
    with psycopg.connect(dsn) as connection:
        with connection.cursor() as cur:
            cur.execute("set local storage.allow_delete_query='true'")
            cur.execute("delete from storage.objects where bucket_id='recitation-recordings' and name like %s",(f'{parent}/%',))
            cur.execute('delete from auth.users where id=%s',(parent,))
