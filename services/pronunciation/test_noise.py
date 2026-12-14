import base64
import io
import json
import unittest
from unittest.mock import patch
from urllib.error import HTTPError

from noise import analyze_noise, parse_response, METHOD, MODEL, MAX_RESPONSE_BYTES


def response(score=25, **changes):
    data = dict(status='ok', noise_score=score,
                noise_types=['other_voices'] if score else [],
                description='Possible background voices.' if score else 'No noticeable background noise.')
    data.update(changes)
    return {'choices': [{'finish_reason': 'stop', 'message': {'content': json.dumps(data)}}]}


class NoiseTests(unittest.TestCase):
    def test_quiet_and_audible_noise_use_the_same_independent_scale(self):
        for score, level in [(0, 'low'), (25, 'low'), (30, 'moderate'), (65, 'high'), (100, 'high')]:
            result = parse_response(response(score))
            self.assertEqual(result['noise_score'], score)
            self.assertEqual(result['noise_level'], level)
            self.assertEqual(result['has_background_noise'], score > 0)
            self.assertEqual((result['method'], result['model']), (METHOD, MODEL))
            self.assertNotIn('passed', result)
            self.assertNotIn('verdict', result)

    def test_uncertainty_has_no_percentage(self):
        result = parse_response(response(None, status='uncertain', noise_types=[]))
        self.assertIsNone(result['noise_score'])
        self.assertIsNone(result['noise_level'])
        self.assertIsNone(result['has_background_noise'])

    def test_invalid_or_inconsistent_scores_are_rejected(self):
        for score in (-1, 101, 1.5, True, '25', None):
            with self.subTest(score=score), self.assertRaises(ValueError):
                parse_response(response(score))
        for changes in [dict(noise_types=[]), dict(status='uncertain'),
                        dict(noise_types=['invented_source']), dict(noise_types='tv'),
                        dict(noise_types=['tv']*4), dict(description='x'*101), dict(description='')]:
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                parse_response(response(**changes))

    def test_incomplete_or_blocked_responses_are_not_zero(self):
        for payload in ({}, {'choices': []}, {'choices': [{'finish_reason': 'length'}]},
                        {'choices': [{'finish_reason': 'stop', 'message': {'refusal': 'blocked'}}]},
                        {'choices': [{'finish_reason': 'content_filter'}]}):
            with self.assertRaises((ValueError, KeyError, IndexError)):
                parse_response(payload)

    def test_request_contains_only_audio_and_fixed_instructions(self):
        with patch.dict('os.environ', {'OPENROUTER_API_KEY': 'test-key'}), patch(
                'noise.urllib.request.urlopen', return_value=io.BytesIO(json.dumps(response()).encode())) as send:
            result = analyze_noise(b'validated wav')
        request = send.call_args.args[0]
        body = json.loads(request.data)
        self.assertEqual(request.full_url, 'https://openrouter.ai/api/v1/chat/completions')
        self.assertEqual(body['model'], 'google/gemini-3.6-flash')
        self.assertEqual(body['reasoning'], {'effort': 'low', 'exclude': True})
        self.assertEqual(body['provider'], {'require_parameters': True, 'data_collection': 'deny'})
        self.assertEqual(body['response_format']['type'], 'json_schema')
        self.assertTrue(body['response_format']['json_schema']['strict'])
        self.assertNotIn('test-key', request.full_url)
        self.assertNotIn('test-key', request.data.decode())
        self.assertEqual(request.get_header('Authorization'), 'Bearer test-key')
        audio_part = body['messages'][1]['content'][0]
        self.assertEqual((audio_part['type'], audio_part['input_audio']['format']), ('input_audio', 'wav'))
        encoded = audio_part['input_audio']['data']
        self.assertEqual(base64.b64decode(encoded), b'validated wav')
        self.assertFalse(body['store'])
        self.assertEqual(result['noise_score'], 25)

    def test_missing_key_does_not_make_a_request(self):
        with patch.dict('os.environ', {}, clear=True), patch('noise.urllib.request.urlopen') as send:
            with self.assertRaises(ValueError):
                analyze_noise(b'wav')
        send.assert_not_called()

    def test_transient_failure_gets_one_retry_with_remaining_timeout(self):
        error = HTTPError('https://example.com', 503, 'Busy', {}, io.BytesIO())
        with patch.dict('os.environ', {'OPENROUTER_API_KEY': 'test-key'}), patch('noise.time.sleep'), patch(
                'noise.urllib.request.urlopen', side_effect=[error, io.BytesIO(json.dumps(response()).encode())]) as send:
            self.assertEqual(analyze_noise(b'wav')['noise_score'], 25)
        self.assertEqual(send.call_count, 2)
        self.assertLessEqual(send.call_args_list[1].kwargs['timeout'], send.call_args_list[0].kwargs['timeout'])

    def test_auth_quota_and_timeout_failures_do_not_retry(self):
        for error in [HTTPError('https://example.com', code, 'Unavailable', {}, io.BytesIO())
                      for code in (400, 403, 429)] + [TimeoutError()]:
            with self.subTest(error=type(error).__name__), patch.dict('os.environ', {'OPENROUTER_API_KEY': 'test-key'}), patch(
                    'noise.urllib.request.urlopen', side_effect=error) as send:
                with self.assertRaises((HTTPError, TimeoutError)):
                    analyze_noise(b'wav')
            self.assertEqual(send.call_count, 1)

    def test_provider_logging_keeps_diagnostic_codes_without_private_content(self):
        body = {'error': {'code': 429,
            'message': 'Quota exceeded. Check billing. test-key private-recording',
            'metadata': {'provider_name': 'Google', 'raw': 'test-key private-recording'}}}
        error = HTTPError('https://example.com?key=test-key', 429, 'test-key', {},
                          io.BytesIO(json.dumps(body).encode()))
        with patch.dict('os.environ', {'OPENROUTER_API_KEY': 'test-key'}), patch(
                'noise.urllib.request.urlopen', side_effect=error), self.assertLogs('noise', level='WARNING') as logs:
            with self.assertRaises(HTTPError):
                analyze_noise(b'private-recording')
        logged = '\n'.join(logs.output)
        self.assertIn('"provider_code": 429', logged)
        self.assertIn('"message_flags": ["billing", "quota"]', logged)
        self.assertIn('"http_status": 429', logged)
        self.assertNotIn('test-key', logged)
        self.assertNotIn('private-recording', logged)
        self.assertTrue(error.closed)

    def test_non_json_error_still_logs_status_and_preserves_original_failure(self):
        error = HTTPError('https://example.com', 403, 'Forbidden', {}, io.BytesIO(b'private-provider-body'))
        with patch.dict('os.environ', {'OPENROUTER_API_KEY': 'test-key'}), patch(
                'noise.urllib.request.urlopen', side_effect=error), self.assertLogs('noise', level='WARNING') as logs:
            with self.assertRaises(HTTPError):
                analyze_noise(b'wav')
        self.assertIn('"http_status": 403', logs.output[0])
        self.assertNotIn('private-provider-body', logs.output[0])

    def test_oversized_response_is_rejected(self):
        with patch.dict('os.environ', {'OPENROUTER_API_KEY': 'test-key'}), patch(
                'noise.urllib.request.urlopen', return_value=io.BytesIO(b'x'*(MAX_RESPONSE_BYTES+1))):
            with self.assertRaises(ValueError):
                analyze_noise(b'wav')


if __name__ == '__main__':
    unittest.main()
