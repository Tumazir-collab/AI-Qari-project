from contextlib import closing
import base64
import concurrent.futures
import io
import json
from pathlib import Path
import sqlite3
import tempfile
import threading
import time
import unittest
from unittest.mock import patch
import urllib.error
import urllib.request
import uuid
import wave

import numpy as np
from evaluator import ITEMS, LESSON_REFERENCES, edit_operations, judge, lesson_targets, read_wav
from server import create_server, MAX_BODY


def wav_bytes(seconds=1, amplitude=0.2, sample_rate=16000):
    data = (np.sin(np.arange(int(seconds * sample_rate)) * 2 * np.pi * 220 / sample_rate) * amplitude * 32767).astype('<i2')
    out = io.BytesIO()
    with wave.open(out, 'wb') as wav:
        wav.setparams((1, 2, sample_rate, len(data), 'NONE', 'not compressed'))
        wav.writeframes(data.tobytes())
    return out.getvalue()


class EvaluationTests(unittest.TestCase):
    def test_bundled_targets_are_resolved_once_on_first_use(self):
        from evaluator import BaselineTargets, LESSON_REFERENCES
        key = next(k for k, row in LESSON_REFERENCES.items() if row['takhti'] == 13)
        with patch('evaluator.lesson_targets', return_value=(['phonemes'], 'provisional')) as resolve:
            items = BaselineTargets(None, None)
            self.assertEqual(len(items), len(LESSON_REFERENCES))
            self.assertEqual(items[ITEMS[0]['id']], ITEMS[0])
            resolve.assert_not_called()
            self.assertEqual(items[key]['targets'], ['phonemes'])
            self.assertIs(items[key], items[key])
            resolve.assert_called_once()
            with self.assertRaises(KeyError):
                _ = items['missing-target']

    def test_all_ten_full_names(self):
        self.assertEqual(len(ITEMS), 10)
        for item in ITEMS:
            for target in item['targets']:
                result = judge(item, target, [0.9] * len(target))
                self.assertEqual(result['verdict'], 'match')
                self.assertFalse(result['mastery_eligible'])

    def test_wrong_onset_not_hidden_by_long_vowel(self):
        result = judge(ITEMS[1], ITEMS[2]['targets'][0], [0.9] * 4)
        self.assertEqual(result['verdict'], 'different')
        self.assertEqual(result['differences'][0]['kind'], 'substitution')

    def test_shortening_is_not_normalized_away(self):
        result = judge(ITEMS[1], 'بَا', [0.95] * 3)
        self.assertEqual(result['verdict'], 'different')
        self.assertIn('shorter', result['feedback'])

    def test_extra_speech_is_not_ignored(self):
        target = ITEMS[0]['targets'][0]
        self.assertEqual(judge(ITEMS[0], target + 'ب', [0.95] * 5)['verdict'], 'different')

    def test_low_confidence_or_empty_is_uncertain(self):
        for text, confidence in [('', []), ('بَاا', [0.1] * 4), ('بَاا', [1, 1, 1, 0.1])]:
            self.assertEqual(judge(ITEMS[1], text, confidence)['verdict'], 'uncertain')

    def test_omissions_and_insertions(self):
        self.assertEqual(edit_operations('abc', 'ac')[0]['kind'], 'omission')
        self.assertEqual(edit_operations('abc', 'axbc')[0]['kind'], 'insertion')

    def test_valid_wav_and_silence(self):
        audio, quality = read_wav(wav_bytes())
        self.assertEqual(len(audio), 16000)
        self.assertEqual(quality['duration_seconds'], 1)
        with self.assertRaisesRegex(ValueError, 'quiet'): read_wav(wav_bytes(amplitude=0))

    def test_all_curriculum_items_have_model_inference_and_safe_targets(self):
        from quran_transcript import MoshafAttributes, quran_phonetizer
        m = MoshafAttributes(rewaya='hafs', madd_monfasel_len=4,
                             madd_mottasel_len=4, madd_mottasel_waqf=4,
                             madd_aared_len=2)
        self.assertEqual(len(LESSON_REFERENCES), 1099)
        unreviewed = []
        curated = {item['id'] for item in ITEMS}
        for item_id, record in LESSON_REFERENCES.items():
            if item_id in curated: continue
            targets, status = lesson_targets(record['takhti'], record['text'], m, quran_phonetizer)
            if not targets: unreviewed.append(item_id)
            if record['takhti'] == 7 or record['takhti'] >= 11:
                self.assertEqual((len(targets), status), (1, 'provisional'))
        self.assertEqual(unreviewed, ['t9_item_008-0'])

    def test_tashdeed_drills_keep_the_printed_vowel_or_tanween(self):
        for text, expected in [('اَبَّ', 'ءَببَ'), ('اَبِّ', 'ءَببِ'), ('اَبٌّ', 'ءَببُن')]:
            with self.subTest(text=text):
                self.assertEqual(lesson_targets(12, text, None, None), ([expected], 'provisional'))

    def test_takhti_seven_vowels_cannot_pass_as_each_other(self):
        from quran_transcript import MoshafAttributes, quran_phonetizer
        m = MoshafAttributes(rewaya='hafs', madd_monfasel_len=4,
                             madd_mottasel_len=4, madd_mottasel_waqf=4,
                             madd_aared_len=2)
        targets = []
        for vowel in ('aa', 'ee', 'oo'):
            record = LESSON_REFERENCES[f't7_p1_r1_i1_{vowel}-0']
            values, status = lesson_targets(7, record['text'], m, quran_phonetizer)
            self.assertEqual((len(values), status), (1, 'provisional'))
            targets.append(values[0])
        self.assertEqual(len(set(targets)), 3)
        for expected in targets:
            for observed in targets:
                result = judge(dict(targets=[expected], label='Baa vowel'), observed, [0.95] * len(observed))
                self.assertEqual(result['verdict'], 'match' if expected == observed else 'different')

    def test_invalid_short_long_and_wrong_rate(self):
        for audio in [b'not wav', wav_bytes(seconds=.1), wav_bytes(seconds=21), wav_bytes(sample_rate=8000)]:
            with self.assertRaises(ValueError): read_wav(audio)


class FakeEngine:
    device = 'unit-test'
    calls = 0
    def assess(self, item_id, audio):
        read_wav(audio)
        self.calls += 1
        time.sleep(.08)
        return dict(item_id=item_id, verdict='uncertain', mastery_eligible=False)


def stub_noise_provider(test):
    stub = patch('server.analyze_noise', return_value={'status': 'unavailable', 'noise_score': None})
    stub.start()
    test.addCleanup(stub.stop)


class ServerTests(unittest.TestCase):
    def setUp(self):
        stub_noise_provider(self)
        self.tmp = tempfile.TemporaryDirectory()
        self.engine = FakeEngine()
        self.server = create_server(self.engine, self.tmp.name, 0)
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        self.url = f'http://127.0.0.1:{self.server.server_port}'
        self.payload = dict(attempt_id=str(uuid.uuid4()), item_id=ITEMS[0]['id'], audio_base64=base64.b64encode(wav_bytes()).decode())

    def tearDown(self):
        self.server.shutdown(); self.server.server_close(); self.thread.join()
        self.tmp.cleanup()

    def request(self, path='/assess', payload=None, headers=None):
        data = json.dumps(payload or self.payload).encode()
        request = urllib.request.Request(self.url + path, data=data, headers=headers or {}, method='POST')
        try:
            with urllib.request.urlopen(request) as response:
                return response.status, json.load(response)
        except urllib.error.HTTPError as error:
            return error.code, json.load(error)

    def test_retry_recovers_without_reprocessing(self):
        self.assertEqual(self.request()[0], 200)
        status, result = self.request()
        self.assertEqual(status, 200)
        self.assertTrue(result['recovered'])
        self.assertEqual(self.engine.calls, 1)

    def test_noise_advice_is_saved_and_recovered_once(self):
        noise = dict(status='ok', method='gemini-audio-v1', noise_score=33,
                     noise_level='moderate', has_background_noise=True,
                     noise_types=['other_voices'], description='Possible background voices.')
        with patch('server.analyze_noise', return_value=noise) as analyze:
            status, first = self.request()
            self.assertEqual(status, 200)
            self.assertEqual(first['noise_analysis'], noise)
            status, recovered = self.request()
            self.assertEqual(status, 200)
            self.assertEqual(recovered['noise_analysis'], noise)
            self.assertEqual(analyze.call_count, 1)
            self.assertEqual(analyze.call_args.args[0], base64.b64decode(self.payload['audio_base64']))
            self.assertEqual(self.engine.calls, 1)

    def test_noise_runs_alongside_models_and_cannot_change_a_match(self):
        noise_started = threading.Event()
        original = self.engine.assess

        def assess(item_id, audio):
            self.assertTrue(noise_started.wait(1), 'Noise should start alongside pronunciation.')
            return dict(original(item_id, audio), verdict='match', mastery_eligible=True)

        def noisy(audio):
            noise_started.set()
            return dict(status='ok', method='gemini-audio-v1', noise_score=100)

        with patch.object(self.engine, 'assess', side_effect=assess), patch('server.analyze_noise', side_effect=noisy):
            status, result = self.request()
        self.assertEqual(status, 200)
        self.assertEqual(result['verdict'], 'match')
        self.assertTrue(result['mastery_eligible'])
        self.assertEqual(result['noise_analysis']['noise_score'], 100)

    def test_invalid_audio_is_not_uploaded_to_the_noise_provider(self):
        with patch('server.analyze_noise') as analyze:
            status, _ = self.request(payload=dict(self.payload, audio_base64=base64.b64encode(b'not wav').decode()))
        self.assertEqual(status, 422)
        analyze.assert_not_called()

    def test_noise_failure_does_not_discard_pronunciation(self):
        with patch('server.analyze_noise', side_effect=RuntimeError('private-error-body')), self.assertLogs(
                'server', level='ERROR') as logs:
            status, result = self.request()
        self.assertEqual(status, 200)
        self.assertEqual(result['verdict'], 'uncertain')
        self.assertEqual(result['noise_analysis']['status'], 'unavailable')
        self.assertIsNone(result['noise_analysis']['noise_score'])
        self.assertIn(self.payload['attempt_id'], logs.output[0])
        self.assertIn('error_type=RuntimeError', logs.output[0])
        self.assertNotIn('private-error-body', logs.output[0])

    def test_changed_audio_or_item_cannot_reuse_id(self):
        self.request()
        self.assertEqual(self.request(payload=dict(self.payload, item_id=ITEMS[1]['id']))[0], 409)
        different = base64.b64encode(wav_bytes(amplitude=.3)).decode()
        self.assertEqual(self.request(payload=dict(self.payload, audio_base64=different))[0], 409)

    def test_lesson_word_uses_canonical_target_and_recovers(self):
        payload = dict(self.payload, item_id='takhti_2/takhti2_page_1/r01_c01-0')
        self.assertEqual(self.request(payload=payload)[0], 200)
        self.assertTrue(self.request(payload=payload)[1]['recovered'])
        self.assertEqual(self.engine.calls, 1)

    def test_later_takhtis_reach_the_model(self):
        self.assertEqual(self.request(payload=dict(self.payload, item_id='t9_item_101-0'))[0], 200)
        self.assertEqual(self.request(payload=dict(self.payload,
            attempt_id=str(uuid.uuid4()), item_id='t10_item_048-0'))[0], 200)

    def test_concurrent_requests_finalize_once(self):
        with concurrent.futures.ThreadPoolExecutor(2) as pool:
            responses = list(pool.map(lambda _: self.request(), [0, 1]))
        self.assertEqual([r[0] for r in responses], [200, 200])
        self.assertEqual(self.engine.calls, 1)

    def test_slow_noise_releases_models_but_preserves_same_recording_recovery(self):
        noise_started, release_noise, second_started = (threading.Event() for _ in range(3))
        other = dict(self.payload, attempt_id=str(uuid.uuid4()), item_id=ITEMS[1]['id'])
        original = self.engine.assess
        state_lock = threading.Lock()
        active = maximum_active = noise_calls = 0

        def assess(item_id, audio):
            nonlocal active, maximum_active
            with state_lock:
                active += 1
                maximum_active = max(maximum_active, active)
            try:
                if item_id == other['item_id']:
                    second_started.set()
                return original(item_id, audio)
            finally:
                with state_lock:
                    active -= 1

        def noise(_audio):
            nonlocal noise_calls
            with state_lock:
                noise_calls += 1
                first = noise_calls == 1
            if first:
                noise_started.set()
                if not release_noise.wait(5):
                    raise RuntimeError('Test did not release noise advice')
            return dict(status='ok', noise_score=10 if first else 20)

        with patch.object(self.engine, 'assess', side_effect=assess), patch('server.analyze_noise', side_effect=noise):
            with concurrent.futures.ThreadPoolExecutor(3) as pool:
                first = pool.submit(self.request)
                try:
                    self.assertTrue(noise_started.wait(2))
                    duplicate = pool.submit(self.request)
                    second = pool.submit(self.request, payload=other)
                    self.assertTrue(second_started.wait(2), 'Optional noise advice must not hold the model lock.')
                    self.assertEqual(second.result(timeout=2)[0], 200)
                    self.assertFalse(first.done())
                finally:
                    release_noise.set()
                status, result = first.result(timeout=3)
                self.assertEqual(status, 200)
                self.assertEqual(result['noise_analysis']['noise_score'], 10)
                status, recovered = duplicate.result(timeout=3)
                self.assertEqual(status, 200)
                self.assertTrue(recovered['recovered'])
                self.assertEqual(recovered['noise_analysis'], result['noise_analysis'])
        self.assertEqual(maximum_active, 1, 'Stateful recognizers must remain serialized.')
        self.assertEqual((self.engine.calls, noise_calls), (2, 2))

    def test_failed_model_releases_lock_before_optional_noise_finishes(self):
        noise_started, release_noise, second_started = (threading.Event() for _ in range(3))
        other = dict(self.payload, attempt_id=str(uuid.uuid4()), item_id=ITEMS[1]['id'])
        original = self.engine.assess

        def assess(item_id, audio):
            if item_id == self.payload['item_id']:
                raise RuntimeError('Model failed')
            second_started.set()
            return original(item_id, audio)

        def noise(_audio):
            if not noise_started.is_set():
                noise_started.set()
                release_noise.wait(5)
            return dict(status='ok', noise_score=0)

        with patch.object(self.engine, 'assess', side_effect=assess), patch('server.analyze_noise', side_effect=noise):
            with concurrent.futures.ThreadPoolExecutor(2) as pool:
                first = pool.submit(self.request)
                try:
                    self.assertTrue(noise_started.wait(2))
                    second = pool.submit(self.request, payload=other)
                    self.assertTrue(second_started.wait(2), 'A failed model must release its lock before noise joins.')
                    self.assertEqual(second.result(timeout=2)[0], 200)
                finally:
                    release_noise.set()
                self.assertEqual(first.result(timeout=3)[0], 500)
        self.assertEqual(self.request()[0], 200, 'The failed attempt must remain retryable.')

    def test_two_learners_can_submit_overlapping_recordings(self):
        payloads = [dict(self.payload, attempt_id=str(uuid.uuid4())),
                    dict(self.payload, attempt_id=str(uuid.uuid4()), item_id=ITEMS[1]['id'])]
        with concurrent.futures.ThreadPoolExecutor(2) as pool:
            responses = list(pool.map(lambda p: self.request(payload=p), payloads))
        self.assertEqual([r[0] for r in responses], [200, 200])
        self.assertEqual([r[1]['attempt_id'] for r in responses], [p['attempt_id'] for p in payloads])
        self.assertEqual([r[1]['item_id'] for r in responses], [p['item_id'] for p in payloads])
        self.assertEqual(self.engine.calls, 2)

    def test_queue_timeout_releases_its_slot_and_recording_is_retryable(self):
        with tempfile.TemporaryDirectory() as folder:
            server = create_server(FakeEngine(), folder, 0, queue_wait_seconds=.01)
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            old_url = self.url
            self.url = f'http://127.0.0.1:{server.server_port}'
            try:
                payloads = [dict(self.payload, attempt_id=str(uuid.uuid4())) for _ in range(2)]
                with concurrent.futures.ThreadPoolExecutor(2) as pool:
                    responses = list(pool.map(lambda p: self.request(payload=p), payloads))
                self.assertEqual(sorted(r[0] for r in responses), [200, 503])
                waiting = next(p for p, r in zip(payloads, responses) if r[0] == 503)
                self.assertEqual(self.request(payload=waiting)[0], 200)
            finally:
                self.url = old_url
                server.shutdown()
                server.server_close()
                thread.join()

    def test_invalid_item_and_cross_origin_blocked(self):
        self.assertEqual(self.request(payload=dict(self.payload, item_id='takhti-2-item'))[0], 422)
        self.assertEqual(self.request(payload=dict(self.payload, item_id='../bad'))[0], 422)
        self.assertEqual(self.request(headers={'Origin': 'https://example.com'})[0], 403)
        self.assertEqual(self.request(headers={'Host': 'attacker.example'})[0], 403)
        self.assertEqual(self.engine.calls, 0)

    def test_invalid_uuid_and_base64(self):
        self.assertEqual(self.request(payload=dict(self.payload, attempt_id='../escape'))[0], 422)
        self.assertEqual(self.request(payload=dict(self.payload, audio_base64='!'))[0], 422)

    def test_chunked_upload_has_distinct_format_error(self):
        status, result = self.request(headers={'Transfer-Encoding': 'chunked'})
        self.assertEqual(status, 411)
        self.assertIn('updated app', result['error'])
        self.assertEqual(self.engine.calls, 0)

    def test_size_limit_is_still_enforced(self):
        status, result = self.request(headers={'Content-Length': str(MAX_BODY + 1)})
        self.assertEqual(status, 413)
        self.assertIn('too large', result['error'])
        self.assertEqual(self.engine.calls, 0)

    def test_reviews_are_persisted(self):
        self.request()
        self.assertEqual(self.request('/review', {'attempt_id': self.payload['attempt_id'], 'tester_verdict': 'incorrect'})[0], 200)
        with closing(sqlite3.connect(Path(self.tmp.name) / 'checks.sqlite3')) as db:
            self.assertEqual(db.execute('select tester_verdict from checks').fetchone()[0], 'incorrect')
        self.assertEqual(len(list(Path(self.tmp.name).glob('*.wav'))), 1)

    def test_local_browser_preflight_and_upload(self):
        origin = 'http://127.0.0.1:8766'
        request = urllib.request.Request(self.url+'/assess', method='OPTIONS', headers={
            'Origin':origin,'Access-Control-Request-Method':'POST','Access-Control-Request-Headers':'content-type'})
        with urllib.request.urlopen(request) as response:
            self.assertEqual(response.headers['Access-Control-Allow-Origin'], origin)
        self.assertEqual(self.request(headers={'Origin':origin,'Content-Type':'application/json'})[0],200)

    def test_another_server_cannot_claim_the_same_port(self):
        with tempfile.TemporaryDirectory() as other:
            with self.assertRaises(OSError):
                create_server(FakeEngine(), other, self.server.server_port)

    def test_arbitrary_local_ports_and_null_origins_are_blocked(self):
        for origin in ['http://localhost:9999','null','https://example.com']:
            self.assertEqual(self.request(headers={'Origin':origin})[0],403)


if __name__ == '__main__': unittest.main()
