"""HTTP evaluator using a per-recording UUID for retries."""
from contextlib import closing
from concurrent.futures import ThreadPoolExecutor
import argparse
import base64
import binascii
import hashlib
import json
import logging
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sqlite3
import socket
import threading
import time
import uuid

from evaluator import Evaluator, ITEMS, LESSON_REFERENCES, MODEL_ID, MODEL_REVISION, POLICY_VERSION
from catalog import verify_catalog
from noise import analyze_noise, METHOD as NOISE_METHOD, MODEL as NOISE_MODEL

MAX_BODY = 2400000
WEB_ORIGINS = {'http://127.0.0.1:8766', 'http://localhost:8766'}
SERVICE_VERSION = 'catalog-model-comparison-v11'
LOGGER = logging.getLogger(__name__)


class LocalHTTPServer(ThreadingHTTPServer):
    # Windows SO_REUSEADDR can route requests to an older server.
    allow_reuse_address = False
    allow_reuse_port = False

    def server_bind(self):
        if hasattr(socket, 'SO_EXCLUSIVEADDRUSE'):
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()


def create_server(engine, folder, port=8765, zipformer=None, zipformer_error=None,
                  *, bind_host='127.0.0.1', allowed_hosts=('127.0.0.1', 'localhost'),
                  web_origins=WEB_ORIGINS, queue_capacity=8, queue_wait_seconds=30,
                  persist_recordings=True):
    folder = Path(folder).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    db_path = folder / 'checks.sqlite3'
    with closing(sqlite3.connect(db_path)) as db, db:
        db.execute('''create table if not exists checks (
            id text primary key, item_id text not null, audio_sha256 text not null,
            result_json text not null, created_at text not null default current_timestamp,
            tester_verdict text, reviewed_at text)''')
    inference_lock = threading.Lock()
    attempt_locks = {}
    attempt_locks_guard = threading.Lock()
    # Each worker serializes access to mutable model state.
    admission = threading.BoundedSemaphore(queue_capacity)

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_): pass

        def respond(self, status, body):
            encoded = json.dumps(body, ensure_ascii=False).encode()
            self.send_response(status)
            self.send_header('Content-Type', 'application/json; charset=utf-8')
            self.send_header('Content-Length', str(len(encoded)))
            self.send_header('Cache-Control', 'no-store')
            origin = self.headers.get('Origin')
            if origin in web_origins:
                self.send_header('Access-Control-Allow-Origin', origin)
                self.send_header('Vary', 'Origin')
                self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
                self.send_header('Access-Control-Allow-Headers', 'Content-Type')
            self.end_headers()
            try: self.wfile.write(encoded)
            except (BrokenPipeError, ConnectionResetError): pass

        def allowed(self):
            host = self.headers.get('Host', '').split(':')[0]
            origin = self.headers.get('Origin')
            if (allowed_hosts is not None and host not in allowed_hosts) or (origin and origin not in web_origins):
                self.respond(403, {'error': 'Local app requests only.'})
                return False
            return True

        def do_OPTIONS(self):
            if not self.allowed(): return
            method = self.headers.get('Access-Control-Request-Method', '')
            headers = {h.strip().lower() for h in self.headers.get('Access-Control-Request-Headers', '').split(',') if h.strip()}
            if method not in ('GET', 'POST') or not headers.issubset({'content-type'}):
                return self.respond(403, {'error': 'Unsupported browser request.'})
            self.respond(200, {'allowed': True})

        def do_GET(self):
            if not self.allowed(): return
            if self.path == '/health':
                from zipformer import MODEL_ID as ZIPFORMER_ID, MODEL_REVISION as ZIPFORMER_REVISION
                return self.respond(200, dict(ready=True, model=MODEL_ID,
                    service_version=SERVICE_VERSION, browser_origins=sorted(web_origins),
                    retains_recordings=persist_recordings, catalog_schema_version=1,
                    noise_method=NOISE_METHOD,
                    noise_model=NOISE_MODEL,
                    model_revision=MODEL_REVISION, policy_version=POLICY_VERSION,
                    device=engine.device, item_count=len(ITEMS),
                    lesson_item_count=len(LESSON_REFERENCES), lesson_takhtis=list(range(1, 11)),
                    zipformer=dict(zipformer_error or {}, ready=zipformer is not None,
                                   model=ZIPFORMER_ID, model_revision=ZIPFORMER_REVISION, device='cpu')))
            if self.path == '/items': return self.respond(200, {'items': ITEMS})
            self.respond(404, {'error': 'Not found.'})

        def do_POST(self):
            if not self.allowed(): return
            try:
                length = self.headers.get('Content-Length')
                if length is None or self.headers.get('Transfer-Encoding'):
                    return self.respond(411, {'error': 'Upload format is unsupported. Install the updated app and retry.'})
                size = int(length)
                if size <= 0:
                    return self.respond(400, {'error': 'Recording upload is empty. Please record again.'})
                if size > MAX_BODY:
                    return self.respond(413, {'error': 'Recording is too large. Record no more than 20 seconds.'})
                self.connection.settimeout(15)
                payload = json.loads(self.rfile.read(size))
                if self.path == '/catalog/verify':
                    release, items, versions = verify_catalog(payload['catalog'])
                    for item_id, record in items.items():
                        engine.catalog_target(item_id, record)
                    return self.respond(200, dict(catalog_id=release, sha256=payload['catalog']['sha256'], service_version=SERVICE_VERSION))
                check_id = str(uuid.UUID(payload['attempt_id']))
                cache_id = check_id
                target = None
                version = None
                policy = None
                catalog_id = None
                if self.path == '/review' and persist_recordings:
                    verdict = payload['tester_verdict']
                    if verdict not in ('correct', 'incorrect', 'unsure'): raise ValueError('Invalid review.')
                    with closing(sqlite3.connect(db_path)) as db, db:
                        changed = db.execute('update checks set tester_verdict=?, reviewed_at=current_timestamp where id=?',
                                             (verdict, check_id)).rowcount
                    return self.respond(200 if changed else 404, {'saved': bool(changed)})
                if self.path != '/assess': return self.respond(404, {'error': 'Not found.'})
                item_id = payload['item_id']
                compare = payload.get('compare_zipformer', False)
                if type(compare) is not bool:
                    raise ValueError('Comparison flag must be true or false.')
                if 'catalog' in payload:
                    catalog_id, items, versions = verify_catalog(payload['catalog'])
                    if item_id not in items or versions[item_id] != payload.get('target_version'):
                        raise ValueError('Target version mismatch.')
                    version = versions[item_id]
                    policy = str(uuid.UUID(payload['policy_version']))
                    target = engine.catalog_target(item_id, items[item_id])
                    cache_id = str(uuid.uuid5(uuid.UUID(check_id), version + '/' + policy))
                if target is None and item_id not in LESSON_REFERENCES:
                    raise ValueError('This practice item is outside the supported Takhti curriculum.')
                audio = base64.b64decode(payload['audio_base64'], validate=True)
                digest = hashlib.sha256(audio).hexdigest()
                if not admission.acquire(blocking=False):
                    return self.respond(503, {'error': 'The assessment queue is full. Retry this recording shortly.'})
                deadline = time.monotonic() + queue_wait_seconds
                with attempt_locks_guard:
                    entry = attempt_locks.setdefault(cache_id, [threading.Lock(), 0])
                    entry[1] += 1
                attempt_locked = False
                try:
                    attempt_locked = entry[0].acquire(timeout=max(0, deadline - time.monotonic()))
                    if not attempt_locked:
                        return self.respond(503, {'error': 'The assessment queue is busy. Retry this recording shortly.'})
                    with closing(sqlite3.connect(db_path)) as db, db:
                        prior = db.execute('select item_id,audio_sha256,result_json from checks where id=?', (cache_id,)).fetchone() if persist_recordings else None
                        if prior:
                            if prior[:2] != (item_id, digest):
                                return self.respond(409, {'error': 'This recording ID belongs to another recording.'})
                            result = json.loads(prior[2])
                            saved_audio = folder / f'{cache_id}.wav'
                            if compare and result.get('zipformer', {}).get('status') != 'ok':
                                # Reuse the saved baseline during a comparison upgrade.
                                if not inference_lock.acquire(timeout=max(0, deadline - time.monotonic())):
                                    return self.respond(503, {'error': 'The assessment queue is busy. Retry this recording shortly.'})
                                try:
                                    try:
                                        original = saved_audio.read_bytes()
                                        if hashlib.sha256(original).hexdigest() != digest:
                                            raise ValueError('The saved recording could not be verified.')
                                        result['zipformer'] = self.compare(item_id, original, target)
                                    except (OSError, ValueError):
                                        from zipformer import unavailable
                                        result['zipformer'] = unavailable('The saved recording could not be verified. Make a new recording for comparison.', 'error')
                                finally:
                                    inference_lock.release()
                                db.execute('update checks set result_json=? where id=?',
                                           (json.dumps(result, ensure_ascii=False), cache_id))
                            if not compare:
                                result.pop('zipformer', None)
                            return self.respond(200, dict(result, recovered=True))
                        from evaluator import read_wav
                        read_wav(audio)
                        with ThreadPoolExecutor(max_workers=1) as worker:
                            if not inference_lock.acquire(timeout=max(0, deadline - time.monotonic())):
                                return self.respond(503, {'error': 'The assessment queue is busy. Retry this recording shortly.'})
                            try:
                                noise_future = worker.submit(analyze_noise, audio)
                                result = engine.assess(item_id, audio, target=target) if target else engine.assess(item_id, audio)
                                if compare:
                                    result['zipformer'] = self.compare(item_id, audio, target)
                            finally:
                                inference_lock.release()
                            try:
                                result['noise_analysis'] = noise_future.result()
                            except Exception as exc:
                                # Noise advice is optional.
                                LOGGER.error('OpenRouter noise analysis failed: attempt_id=%s error_type=%s',
                                             check_id, type(exc).__name__)
                                result['noise_analysis'] = dict(status='unavailable', method=NOISE_METHOD,
                                    model=NOISE_MODEL, noise_score=None, noise_level=None,
                                    has_background_noise=None)
                        result.update(attempt_id=check_id, recovered=False)
                        if version:
                            result.update(target_version=version, catalog_release_id=catalog_id, assessment_policy_id=policy)
                        if persist_recordings:
                            (folder / f'{cache_id}.wav').write_bytes(audio)
                            db.execute('insert into checks(id,item_id,audio_sha256,result_json) values(?,?,?,?)',
                                       (cache_id, item_id, digest, json.dumps(result, ensure_ascii=False)))
                    self.respond(200, result)
                finally:
                    if attempt_locked:
                        entry[0].release()
                    with attempt_locks_guard:
                        entry[1] -= 1
                        if entry[1] == 0:
                            del attempt_locks[cache_id]
                    admission.release()
            except (ValueError, KeyError, TypeError, binascii.Error) as exc:
                self.respond(422, {'error': str(exc) if isinstance(exc, ValueError) else 'Invalid recording request.'})
            except Exception:
                self.respond(500, {'error': 'The model could not finish. Retry this recording.'})

        def compare(self, item_id, audio, target=None):
            from zipformer import unavailable
            if zipformer is None:
                return zipformer_error or unavailable('Comparison is disabled. Start the service with --compare-zipformer.')
            try:
                return zipformer.assess(item_id, audio, target=target) if target else zipformer.assess(item_id, audio)
            except Exception:
                return unavailable('Zipformer could not finish. Retry this recording; the Muaalem result is saved.', 'error')

    return LocalHTTPServer((bind_host, port), Handler)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--port', type=int, default=8765)
    parser.add_argument('--data-dir', default='build/pronunciation-checks')
    parser.add_argument('--compare-zipformer', action='store_true', help='Load optional Quran-Lab v3 comparison model.')
    args = parser.parse_args()
    print('Loading pinned Quran Muaalem model...', flush=True)
    started = time.monotonic()
    engine = Evaluator()
    zipformer = zipformer_error = None
    if args.compare_zipformer:
        from zipformer import load_comparison
        print('Loading pinned Zipformer v3 on CPU...', flush=True)
        zipformer, zipformer_error = load_comparison(engine)
        print('Zipformer ready.' if zipformer else zipformer_error['error'], flush=True)
    server = create_server(engine, args.data_dir, args.port, zipformer, zipformer_error)
    print(f'Ready on http://127.0.0.1:{server.server_port}; {engine.device}; loaded in {time.monotonic()-started:.1f}s', flush=True)
    server.serve_forever()
