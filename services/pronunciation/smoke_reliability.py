"""Exercise the hosted gateway with two disposable families and synthetic audio."""
import concurrent.futures
from datetime import datetime, timezone, timedelta
import io
import json
from pathlib import Path
import secrets
import shutil
import subprocess
import time
import urllib.error
import urllib.request
import uuid
import wave
import math
import struct

ROOT = Path(__file__).resolve().parents[2]
PROJECT = 'gfqzpfcxjkvfubaauzvx'
URL = f'https://{PROJECT}.supabase.co'


def request(path, body=None, *, key, token=None, method='POST', binary=False):
    data = body if binary else None if body is None else json.dumps(body).encode()
    headers = {'apikey': key, 'Authorization': 'Bearer ' + (token or key),
               'Content-Type': 'audio/wav' if binary else 'application/json',
               'Prefer': 'return=representation'}
    req = urllib.request.Request(URL + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=140) as response:
            raw = response.read()
            return response.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as error:
        return error.code, {'code': 'http_error'}


def require(response, stage):
    status, body = response
    assert status in (200, 201, 204), f'{stage}: HTTP {status}'
    return body


def main():
    keys_result = subprocess.run([shutil.which('npx.cmd') or shutil.which('npx'),
        '--offline', 'supabase', 'projects', 'api-keys', '--project-ref', PROJECT,
        '--reveal', '--output', 'json'], capture_output=True, text=True, timeout=60)
    assert keys_result.returncode == 0, 'Could not retrieve project keys.'
    keys = json.loads(keys_result.stdout)
    admin = next(k['api_key'] for k in keys if k['name'] == 'service_role')
    public = next(k['api_key'] for k in keys if k['name'] == 'anon')
    families = []
    recovery = ROOT / 'build/reliability-deployment/test-identities.json'
    report = {'project': PROJECT, 'synthetic_audio_only': True, 'two_parent_accounts': True}
    today = (datetime.now(timezone.utc) + timedelta(hours=5)).date().isoformat()
    audio = io.BytesIO()
    with wave.open(audio, 'wb') as wav:
        wav.setparams((1, 2, 16000, 0, 'NONE', 'not compressed'))
        wav.writeframes(b''.join(struct.pack('<h', int(6500 * math.sin(2 * math.pi * 220 * i / 16000))) for i in range(16000)))
    try:
        for index in range(2):
            email = f'qari-reliability-{uuid.uuid4()}@example.invalid'
            password = secrets.token_urlsafe(32)
            user = require(request('/auth/v1/admin/users', {'email': email, 'password': password,
                'email_confirm': True, 'user_metadata': {'full_name': 'Temporary reliability check'}}, key=admin), 'create test login')
            family = {'user_id': user['id']}
            families.append(family)
            recovery.write_text(json.dumps([{k:v for k,v in f.items() if k != 'token'} for f in families]), encoding='utf-8')
            session = require(request('/auth/v1/token?grant_type=password', {'email': email, 'password': password}, key=public), 'test sign-in')
            family['token'] = session['access_token']
            token = family['token']
            child_id = str(uuid.uuid4())
            require(request('/rest/v1/children', {'id': child_id, 'parent_id': user['id'],
                'display_name': 'Temporary learner', 'learning_pace': 'standard', 'current_takhti': 1}, key=public, token=token), 'create test learner')
            family['child_id'] = child_id
            recovery.write_text(json.dumps([{k:v for k,v in f.items() if k != 'token'} for f in families]), encoding='utf-8')
            require(request('/rest/v1/rpc/save_study_routine', {'p_child_id': child_id,
                'p_days': [1,2,3,4,5,6,7], 'p_time': '17:00:00', 'p_minutes': 30,
                'p_reminder': 60, 'p_start_date': today}, key=public, token=token), 'save test routine')
            plans = require(request(f'/rest/v1/study_plan_items?child_id=eq.{child_id}&select=id&order=lesson_date.asc&limit=1', key=public, token=token, method='GET'), 'read test plan')
            lesson = require(request('/rest/v1/rpc/start_lesson_session', {'p_plan_id': plans[0]['id']}, key=public, token=token), 'start test lesson')
            attempt_id = str(uuid.uuid4())
            attempt = require(request('/rest/v1/rpc/prepare_recitation', {'p_attempt_id': attempt_id,
                'p_plan_id': plans[0]['id'], 'p_item_id': lesson['current_item_id'], 'p_purpose': 'lesson'}, key=public, token=token), 'prepare test recording')
            require(request('/storage/v1/object/recitation-recordings/' + attempt['storage_path'], audio.getvalue(),
                key=public, token=token, binary=True), 'upload synthetic audio')
            require(request('/rest/v1/rpc/mark_recitation_uploaded', {'p_attempt_id': attempt_id}, key=public, token=token), 'mark test upload')
            family['attempt_id'] = attempt_id
        print('Two isolated parent/learner fixtures prepared.', flush=True)

        def assess(family):
            start = time.monotonic()
            response = request('/functions/v1/assess-recitation', {'attempt_id': family['attempt_id']}, key=public, token=family['token'])
            return response, round(time.monotonic()-start, 3)

        with concurrent.futures.ThreadPoolExecutor(2) as pool:
            responses = list(pool.map(assess, families))
        report['simultaneous_http_statuses'] = [r[0][0] for r in responses]
        report['request_seconds'] = [r[1] for r in responses]
        verdicts = []
        for family, (response, _) in zip(families, responses):
            data = require(response, 'overlapping assessment')
            result = data['result']
            assert result['child_id'] == family['child_id'] and result['parent_id'] == family['user_id']
            verdict = result['provider_payload']['combined_verdict']
            verdicts.append(verdict)
            assert result['pronunciation_score'] is None
            if verdict != 'match':
                assert result['makharij_hints'], 'Expected canonical articulation suggestions'
            summary = require(request('/rest/v1/rpc/learner_progress_summary', {'p_child_id': family['child_id'], 'p_since': None},
                key=public, token=family['token']), 'verify summary')
            assert summary['uncertain_attempts'] == int(verdict == 'uncertain')
            assert summary['retry_attempts'] == int(verdict == 'different')
            rows = require(request('/rest/v1/pronunciation_letter_results?result_id=eq.'+result['id']+'&select=letter_score,detail_source',
                key=public, token=family['token'], method='GET'), 'verify saved guidance')
            if verdict != 'match': assert rows
            assert all(r['letter_score'] is None and r['detail_source'] == 'rule_mapped' for r in rows)
            retry = require(request('/functions/v1/assess-recitation', {'attempt_id': family['attempt_id']},
                key=public, token=family['token']), 'recover saved result')
            assert retry['result']['id'] == result['id']
        foreign = require(request('/rest/v1/pronunciation_results?child_id=eq.'+families[0]['child_id']+'&select=id',
            key=public, token=families[1]['token'], method='GET'), 'cross-parent read')
        assert foreign == []
        report.update(verdicts=verdicts, guidance_persisted=True, uncertainty_counts_correct=True,
                      cross_parent_read_blocked=True, saved_result_retry_idempotent=True)
    finally:
        cleanup = []
        for family in families:
            if family.get('child_id'):
                status, _ = request('/functions/v1/delete-learner', {'child_id': family['child_id']}, key=public, token=family['token'])
                if status != 200:
                    cleanup.append(False)
                    continue
            status, _ = request('/auth/v1/admin/users/' + family['user_id'], key=admin, method='DELETE')
            cleanup.append(status in (200, 204))
        report['temporary_families_removed'] = len(cleanup) == 2 and all(cleanup)
        report['verified_at_utc'] = datetime.now(timezone.utc).isoformat()
        (ROOT/'docs/evidence/learning-reliability-live-smoke.json').write_text(json.dumps(report,indent=2)+'\n', encoding='utf-8')
        if all(cleanup): recovery.unlink(missing_ok=True)
        assert all(cleanup), 'Temporary test cleanup incomplete; inspect recovery IDs.'
    print(json.dumps(report,indent=2))


if __name__ == '__main__': main()
