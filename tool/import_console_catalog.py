"""Verify bundled targets; optionally upload teacher assets into an unpublished draft.
Requires QARI_SUPABASE_URL, QARI_ADMIN_ACCESS_TOKEN and QARI_ANON_KEY for --apply.
Uses authenticated admin operations, never a service key. Never publishes.
"""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import urllib.request
import uuid

ROOT = Path(__file__).resolve().parents[1]


def verified_audio(item):
    if item['audio_path'] is None:
        return None
    path = (ROOT / item['audio_path']).resolve()
    if not path.is_relative_to((ROOT / 'assets/audio').resolve()):
        raise ValueError('Audio must be inside the bundled assets directory.')
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != item['sha256']:
        raise ValueError('Teacher audio hash mismatch.')
    if not 45 <= len(data) <= 2000000 or data[:4] != b'RIFF' or data[8:12] != b'WAVE':
        raise ValueError('Expected a WAV file within the upload limit.')
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('catalog', type=Path)
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    items = json.loads(args.catalog.read_text(encoding='utf-8'))
    if len({item['id'] for item in items}) != len(items):
        raise ValueError('Duplicate curriculum identifiers.')
    available = sum(verified_audio(item) is not None for item in items)
    print(f'Verified {len(items)} targets, {available} teacher examples, {len(items)-available} missing examples.')
    if not args.apply:
        return
    url = os.environ['QARI_SUPABASE_URL'].rstrip('/')
    if not url.startswith('https://'):
        raise ValueError('Use the HTTPS staging endpoint.')
    def request(path, body):
        req = urllib.request.Request(url+path, json.dumps(body).encode(), headers={
            'apikey': os.environ['QARI_ANON_KEY'], 'Authorization': 'Bearer '+os.environ['QARI_ADMIN_ACCESS_TOKEN'],
            'Content-Type': 'application/json'})
        with urllib.request.urlopen(req, timeout=120) as response:
            result = json.load(response)
        if isinstance(result, dict) and result.get('error'):
            raise RuntimeError('The authorized operation did not finish.')
        return result
    envelope = request('/rest/v1/rpc/published_catalog', {})
    current = {item['id']: item for item in json.loads(envelope['manifest_text'])['items']}
    if set(current) != {item['id'] for item in items} or any(current[item['id']]['reference_text'] != item['reference_text'] for item in items):
        raise ValueError('Database and bundled targets differ; reconcile migrations before import.')
    release = None
    revision = 0
    uploaded = {}
    for item in items:
        data = verified_audio(item)
        audio = ''
        if data is not None:
            if item['sha256'] not in uploaded:
                result = request('/functions/v1/admin-operation', {'request_id':str(uuid.uuid4()),'subject_id':str(uuid.UUID(int=0)),
                    'action':'upload_teacher','reason':'Import verified bundled teacher example',
                    'values':{'audio_base64':base64.b64encode(data).decode()}})
                uploaded[item['sha256']] = result['result']['teacher_audio_path']
            audio = uploaded[item['sha256']]
        saved = request('/rest/v1/rpc/admin_save_catalog_draft', {'p_request_id':str(uuid.uuid4()), 'p_release_id':release,
            'p_revision':revision, 'p_title':'Verified bundled curriculum and teacher audio', 'p_item_id':item['id'],
            'p_changes':{'reference_text':item['reference_text'],'teacher_audio_path':audio,
                'description':current[item['id']].get('description',''),'makharij_hint':current[item['id']].get('makharij_hint','')},
            'p_reason':'Import bundled content; preserve missing teacher examples'})
        release, revision = saved['id'], saved['revision']
        print(f'Draft {release}, revision {revision}', flush=True)
    print('Draft complete. Verify service support and preview in the console before publishing.')

if __name__ == '__main__':
    main()
