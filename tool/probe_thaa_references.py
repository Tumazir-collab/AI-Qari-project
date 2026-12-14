"""Download attributed alphabet audio and compare unchanged hosted models."""
import base64
import json
from pathlib import Path
import subprocess
import urllib.request
import uuid

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'output/thaa-reference-probe'
OUT.mkdir(parents=True, exist_ok=True)
HEADERS = {'User-Agent': 'AIQariReferenceProbe/1.0 (pronunciation research)'}

def request(url, headers=HEADERS, payload=None):
    data = None if payload is None else json.dumps(payload).encode()
    with urllib.request.urlopen(urllib.request.Request(url, data=data, headers=headers), timeout=600) as response:
        return response.read()

samples = []
for name, url in [
    ('school-thaa', 'https://arabiconlineschool.com/wp-content/uploads/2020/03/thaa.mp3'),
    ('facile-thaa', 'https://apprendre-larabe-facilement.com/wp-content/uploads/2022/06/Tha.mp3'),
    ('sakura-thaa', 'https://alarabiyah.sakura.ne.jp/wp/wp-content/uploads/04-thaa_m.mp3'),
]:
    try:
        source = OUT / f'{name}-original.mp3'
        source.write_bytes(request(url))
        samples.append((name, source, {'source_url': url, 'use': 'diagnostic only; not redistributed as app assets'}))
    except Exception as exc:
        print(f'Download {name}: {type(exc).__name__}: {exc}', flush=True)
for name in ['thaa', 'seen', 'saad']:
    source = ROOT / f'assets/audio/takhti_1/{name}.wav'
    if source.exists():
        samples.append((f'bundled-{name}', source, {'source': str(source.relative_to(ROOT))}))
credentials = json.loads((Path.home() / '.config/ai-qari/modal-proxy.json').read_text())
headers = {key: credentials[key] for key in ('Modal-Key', 'Modal-Secret')}
headers['Content-Type'] = 'application/json'
endpoint = 'https://tumazir--ai-qari-pronunciation-review-web.modal.run'
results = json.loads((OUT / 'results.json').read_text(encoding='utf-8')) if (OUT / 'results.json').exists() else []
for name, source, metadata in samples:
    if any(row['sample'] == name and 'error' not in row['result'] for row in results):
        continue
    converted = OUT / f'{name}-16k.wav'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', str(source), '-ar', '16000', '-ac', '1', '-c:a', 'pcm_s16le', str(converted)], check=True)
    payload = dict(attempt_id=str(uuid.uuid4()), item_id='takhti-1-thaa-0', audio_base64=base64.b64encode(converted.read_bytes()).decode(), compare_zipformer=True)
    try:
        result = json.loads(request(endpoint + '/assess', headers, payload))
    except Exception as exc:
        result = {'error': f'{type(exc).__name__}: {exc}'}
    results.append(dict(sample=name, metadata=metadata, result=result))
    (OUT / 'results.json').write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps(dict(sample=name, result=result), ensure_ascii=True), flush=True)
