"""Exercise the hosted model gateway with a disposable login."""
import base64
import io
import json
import math
from pathlib import Path
import secrets
import shutil
import struct
import subprocess
import urllib.error
import urllib.request
import uuid
import wave

PROJECT = 'gfqzpfcxjkvfubaauzvx'
URL = f'https://{PROJECT}.supabase.co'


def request(path, payload=None, *, key, token=None, method='POST'):
    body = None if payload is None else json.dumps(payload).encode()
    req = urllib.request.Request(URL + path, data=body, method=method,
                                 headers={'apikey': key, 'Authorization': 'Bearer ' + (token or key),
                                          'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=140) as response:
            return response.status, json.load(response)
    except urllib.error.HTTPError as error:
        raw = error.read().decode(errors='replace')
        try:
            data = json.loads(raw)
        except json.JSONDecodeError:
            data = {'error': 'Non-JSON error response'}
        return error.code, data


def main():
    result = subprocess.run([shutil.which('npx.cmd') or shutil.which('npx'), '--yes', 'supabase',
                             'projects', 'api-keys', '--project-ref', PROJECT, '--reveal', '--output', 'json'],
                            capture_output=True, text=True, timeout=60)
    assert result.returncode == 0, 'Project key lookup failed.'
    keys = json.loads(result.stdout)
    admin = next(row['api_key'] for row in keys if row['name'] == 'service_role')
    public = next(row['api_key'] for row in keys if row['name'] == 'anon')
    gateway = '/functions/v1/model-pronunciation'
    assert request(gateway, {'action': 'health'}, key=public)[0] == 401
    email = f'modal-smoke-{uuid.uuid4()}@example.invalid'
    password = secrets.token_urlsafe(32)
    status, user = request('/auth/v1/admin/users', {'email': email, 'password': password,
                           'email_confirm': True, 'user_metadata': {'full_name': 'Temporary model gateway check'}}, key=admin)
    assert status in (200, 201) and 'id' in user, 'Could not create temporary test login.'
    user_id = user['id']
    recovery = Path('build/modal-gateway-test-user.json')
    recovery.write_text(json.dumps({'project': PROJECT, 'temporary_user_id': user_id}), encoding='utf-8')
    try:
        status, session = request('/auth/v1/token?grant_type=password', {'email': email, 'password': password}, key=public)
        assert status == 200 and 'access_token' in session, 'Test login failed.'
        token = session['access_token']
        status, health = request(gateway, {'action': 'health'}, key=public, token=token)
        assert status == 200, (status, health)
        assert health['device'] == 'cuda' and health['zipformer']['ready'], health
        print('Gateway login and hosted GPU health passed.', flush=True)
        buffer = io.BytesIO()
        with wave.open(buffer, 'wb') as wav:
            wav.setparams((1, 2, 16000, 0, 'NONE', 'not compressed'))
            wav.writeframes(b''.join(struct.pack('<h', int(6500 * math.sin(2 * math.pi * 220 * i / 16000)))
                                     for i in range(16000)))
        attempt_id = str(uuid.uuid4())
        payload = dict(action='assess', attempt_id=attempt_id, item_id='takhti-1-alif-0',
                       audio_base64=base64.b64encode(buffer.getvalue()).decode(), compare_zipformer=True)
        status, assessed = request(gateway, payload, key=public, token=token)
        assert status == 200 and assessed.get('zipformer', {}).get('status') == 'ok', (status, assessed)
        assert assessed['attempt_id'] == attempt_id and assessed['mastery_eligible'] is False
        status, retried = request(gateway, payload, key=public, token=token)
        assert status == 200 and retried['recovered'] is True
        assert request(gateway, dict(payload, audio_base64='Y2hhbmdlZA=='), key=public, token=token)[0] == 409
        assert request(gateway, {'action': 'review', 'attempt_id': attempt_id, 'tester_verdict': 'unsure'},
                       key=public, token=token)[0] == 200
        report = dict(project=PROJECT, gateway=URL + gateway, authenticated=True, unauthenticated_rejected=True,
                      cuda=True, zipformer=True, paired_inference=True, cached_retry=True, changed_audio_rejected=True,
                      review_saved=True, synthetic_audio=True, mastery_eligible=assessed['mastery_eligible'])
    finally:
        status, _ = request('/auth/v1/admin/users/' + user_id, key=admin, method='DELETE')
        assert status in (200, 204), 'Temporary test login cleanup failed; see the recovery file.'
        recovery.unlink(missing_ok=True)
        print('Temporary test login removed.', flush=True)
    report['temporary_user_removed'] = True
    Path('build/modal-gateway-smoke-result.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    print(json.dumps(report))


if __name__ == '__main__':
    main()
