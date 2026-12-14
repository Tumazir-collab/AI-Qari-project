import base64
from contextlib import closing
import json
from pathlib import Path
import sqlite3
import urllib.request
from unittest.mock import patch
import unittest

import numpy as np

from evaluator import ITEMS
from review_report import summarize
from test_evaluator import ServerTests, FakeEngine, wav_bytes
from zipformer import compare_sounds, decode_ctc, load_comparison, tokenize_target


class FakeZipformer:
    calls = 0
    fail = False
    audio = None

    def assess(self, item_id, audio):
        self.calls += 1
        self.audio = audio
        if self.fail:
            raise RuntimeError('Inference failed')
        return dict(status='ok', item_id=item_id, verdict='different', observed_phonemes='بَاا',
                    expected_phonemes='ءَلِف', mastery_eligible=False)


class ComparisonTests(ServerTests):
    def setUp(self):
        from server import create_server
        self.zipformer = FakeZipformer()
        with patch('test_evaluator.create_server', side_effect=lambda engine, folder, port:
                   create_server(engine, folder, port, self.zipformer)):
            super().setUp()

    def compare(self, **extra):
        return self.request(payload=dict(self.payload, compare_zipformer=True, **extra))

    def test_both_receive_identical_recording_and_retry_is_cached(self):
        status, result = self.compare()
        self.assertEqual(status, 200)
        self.assertEqual(result['zipformer']['status'], 'ok')
        self.assertEqual(self.zipformer.audio, base64.b64decode(self.payload['audio_base64']))
        self.assertEqual((self.engine.calls, self.zipformer.calls), (1, 1))
        self.assertTrue(self.compare()[1]['recovered'])
        self.assertEqual((self.engine.calls, self.zipformer.calls), (1, 1))
        self.assertEqual(len(list(Path(self.tmp.name).glob('*.wav'))), 1)
        self.assertNotIn('zipformer', self.request()[1])

    def test_ordinary_request_does_not_run_zipformer(self):
        self.assertNotIn('zipformer', self.request()[1])
        self.assertEqual(self.zipformer.calls, 0)

    def test_upgrade_old_attempt_preserves_baseline_review_and_recording(self):
        self.request()
        self.request('/review', {'attempt_id': self.payload['attempt_id'], 'tester_verdict': 'correct'})
        result = self.compare()[1]
        self.assertTrue(result['recovered'])
        self.assertEqual((self.engine.calls, self.zipformer.calls), (1, 1))
        with closing(sqlite3.connect(Path(self.tmp.name) / 'checks.sqlite3')) as db:
            raw, label = db.execute('select result_json,tester_verdict from checks').fetchone()
        self.assertEqual(label, 'correct')
        self.assertEqual(json.loads(raw)['zipformer']['status'], 'ok')

    def test_changed_recording_cannot_upgrade_an_attempt(self):
        self.request()
        changed = base64.b64encode(wav_bytes(amplitude=.3)).decode()
        self.assertEqual(self.compare(audio_base64=changed)[0], 409)
        self.assertEqual(self.zipformer.calls, 0)

    def test_zipformer_failure_preserves_baseline_and_retry_only_runs_zipformer(self):
        self.zipformer.fail = True
        status, result = self.compare()
        self.assertEqual(status, 200)
        self.assertEqual(result['verdict'], 'uncertain')
        self.assertEqual(result['zipformer']['status'], 'error')
        self.zipformer.fail = False
        self.assertEqual(self.compare()[1]['zipformer']['status'], 'ok')
        self.assertEqual((self.engine.calls, self.zipformer.calls), (1, 2))

    def test_flag_must_be_boolean(self):
        self.assertEqual(self.request(payload=dict(self.payload, compare_zipformer='true'))[0], 422)
        self.assertEqual(self.engine.calls, 0)

    def test_missing_saved_audio_keeps_baseline_visible(self):
        self.request()
        (Path(self.tmp.name) / (self.payload['attempt_id'] + '.wav')).unlink()
        status, result = self.compare()
        self.assertEqual(status, 200)
        self.assertEqual(result['verdict'], 'uncertain')
        self.assertEqual(result['zipformer']['status'], 'error')
        self.assertEqual(self.zipformer.calls, 0)


class UnavailableComparisonTests(ServerTests):
    def setUp(self):
        from server import create_server
        from zipformer import unavailable
        with patch('test_evaluator.create_server', side_effect=lambda engine, folder, port:
                   create_server(engine, folder, port, zipformer_error=unavailable('Model access unavailable.'))):
            super().setUp()

    def test_startup_failure_does_not_break_health_or_baseline(self):
        with urllib.request.urlopen(self.url + '/health') as response:
            health = json.load(response)
        self.assertTrue(health['ready'])
        self.assertFalse(health['zipformer']['ready'])
        self.assertEqual(health['zipformer']['error'], 'Model access unavailable.')
        status, result = self.request(payload=dict(self.payload, compare_zipformer=True))
        self.assertEqual(status, 200)
        self.assertEqual(result['zipformer']['status'], 'unavailable')
        self.assertEqual(self.engine.calls, 1)


class AdapterTests(unittest.TestCase):
    def test_target_conversion_is_lossless_and_shortening_stays_a_difference(self):
        vocabulary = ['ءَ', 'لِ', 'ف', 'بَ', 'ا', 'اا', 'ء', '<blank>']
        self.assertEqual(''.join(tokenize_target('بَاا', vocabulary)), 'بَاا')
        self.assertEqual(compare_sounds(ITEMS[1], 'بَا', vocabulary)['verdict'], 'different')
        self.assertEqual(compare_sounds(ITEMS[1], 'بَاا', vocabulary)['verdict'], 'match')
        self.assertEqual(compare_sounds(ITEMS[1], '', vocabulary)['verdict'], 'uncertain')
        self.assertEqual(compare_sounds(ITEMS[1], 'بَاا', ['بَ'])['verdict'], 'uncertain')

    def test_ctc_uses_blank_250_and_collapses_across_chunk_boundaries(self):
        probs = np.full((7, 251), -30.0, dtype=np.float32)
        ids = [42, 42, 250, 45, 45, 250, 45]
        for i, token in enumerate(ids):
            probs[i, token] = 0
        heard, tokens = decode_ctc(probs, {42: 'ءَ', 45: 'اا', 250: '<blank>'}, 1)
        self.assertEqual(heard, 'ءَاااا')
        self.assertEqual(len(tokens), 3)
        self.assertIn('margin_peak', tokens[0])

    def test_load_failure_is_safe_and_does_not_leak_exception_details(self):
        engine = FakeEngine()
        engine.lesson_items = {}
        with patch('zipformer.Zipformer', side_effect=RuntimeError('private credentials')):
            model, error = load_comparison(engine)
        self.assertIsNone(model)
        self.assertEqual(error['status'], 'unavailable')
        self.assertNotIn('private', error['error'])

    def test_report_compares_paired_results_without_inventing_accuracy(self):
        base = dict(verdict='match', observed_phonemes='ا')
        rows = [('x', json.dumps(base), 'correct'),
                ('y', json.dumps(dict(base, zipformer=dict(status='ok', verdict='different', observed_phonemes='ب'))), 'incorrect'),
                ('z', json.dumps(dict(base, zipformer=dict(status='error'))), None)]
        report = summarize(rows)
        self.assertEqual(report['incorrect_matches'], 1)
        self.assertEqual(report['zipformer']['incorrect_matches'], 0)
        self.assertEqual(report['zipformer']['unavailable'], 1)
        self.assertEqual(report['paired']['verdict_disagreements'], 1)


if __name__ == '__main__':
    unittest.main()
