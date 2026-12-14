"""Private hosted smoke test using synthetic audio, never learner recordings."""
import argparse
import base64
import io
import json
import math
import random
from pathlib import Path
import struct
import time
import urllib.error
import urllib.request
import uuid
import wave


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('url')
    parser.add_argument('--expected-device', choices=('cpu', 'cuda'), default='cuda')
    parser.add_argument('--credentials', type=Path,
                        default=Path.home() / '.config/ai-qari/modal-proxy.json')
    parser.add_argument('--output', type=Path, default=Path('build/modal-smoke-result.json'))
    args = parser.parse_args()
    credentials = json.loads(args.credentials.read_text(encoding='utf-8'))
    headers = {name: credentials[name] for name in ('Modal-Key', 'Modal-Secret')}

    def request(path, body=None, authenticated=True, extra=None):
        data = None if body is None else json.dumps(body).encode()
        req = urllib.request.Request(args.url.rstrip('/') + path, data=data,
                                     headers={**(headers if authenticated else {}),
                                              'Content-Type': 'application/json', **(extra or {})})
        try:
            with urllib.request.urlopen(req, timeout=600) as response:
                return response.status, json.load(response)
        except urllib.error.HTTPError as error:
            raw = error.read().decode(errors='replace')
            try:
                return error.code, json.loads(raw)
            except json.JSONDecodeError:
                return error.code, {'error': raw[:300]}

    assert request('/health', authenticated=False)[0] == 401, 'Endpoint must reject missing credentials.'
    started = time.monotonic()
    status, health = request('/health')
    assert status == 200, (status, health)
    assert health.get('noise_method') == 'gemini-audio-v1', health
    assert health.get('noise_model') == 'google/gemini-3.6-flash', health
    assert health['device'] == args.expected_device and health['zipformer']['ready'], health
    startup_seconds = round(time.monotonic() - started, 3)
    print(f'Authenticated health passed: {args.expected_device} and Zipformer ready.', flush=True)
    buffer = io.BytesIO()
    with wave.open(buffer, 'wb') as wav:
        wav.setparams((1, 2, 16000, 0, 'NONE', 'not compressed'))
        wav.writeframes(b''.join(struct.pack('<h', int(6500 * math.sin(2 * math.pi * 220 * i / 16000)))
                                 for i in range(16000)))
    payload = dict(attempt_id=str(uuid.uuid4()), item_id='takhti-1-alif-0',
                   audio_base64=base64.b64encode(buffer.getvalue()).decode(), compare_zipformer=True)
    status, result = request('/assess', payload)
    assert status == 200 and result.get('zipformer', {}).get('status') == 'ok', (status, result)
    assert result['mastery_eligible'] is False and result['zipformer']['mastery_eligible'] is False
    assert result['noise_analysis']['status'] in ('ok', 'uncertain')
    status, retry = request('/assess', payload)
    assert status == 200 and retry['recovered'] is True
    assert retry['noise_analysis'] == result['noise_analysis']
    changed = dict(payload, audio_base64=base64.b64encode(b'different audio').decode())
    assert request('/assess', changed)[0] == 409
    assert request('/review', {'attempt_id': payload['attempt_id'], 'tester_verdict': 'unsure'})[0] == 200
    assert request('/health', extra={'Origin': 'https://example.com'})[0] == 403
    noise_checks = []
    for level in (.0001, .02):
        rng = random.Random(17)
        recording = io.BytesIO()
        frames = []
        for i in range(35200):
            sample = rng.gauss(0, level)
            if 9600 <= i < 25600:
                t = (i - 9600) / 16000
                sample += sum(amplitude * math.sin(2 * math.pi * frequency * t)
                              for amplitude, frequency in ((.16, 220), (.08, 440), (.04, 660)))
            frames.append(struct.pack('<h', max(-32768, min(32767, int(sample * 32768)))))
        with wave.open(recording, 'wb') as wav:
            wav.setparams((1, 2, 16000, 0, 'NONE', 'not compressed'))
            wav.writeframes(b''.join(frames))
        status, checked = request('/assess', dict(payload, attempt_id=str(uuid.uuid4()),
            audio_base64=base64.b64encode(recording.getvalue()).decode(), compare_zipformer=False))
        assert status == 200, (status, checked)
        noise = checked['noise_analysis']
        assert noise['status'] == 'ok' and 0 <= noise['noise_score'] <= 100, noise
        assert noise['method'] == 'gemini-audio-v1' and noise['model'] == 'google/gemini-3.6-flash', noise
        assert isinstance(noise['noise_types'], list) and 0 < len(noise['description']) <= 100, noise
        noise_checks.append(noise)
    # Synthetic tones exercise the API contract.
    report = dict(url=args.url, health=health, cold_health_seconds=startup_seconds,
                  muaalem_inference_seconds=result['inference_seconds'],
                  zipformer_inference_seconds=result['zipformer']['inference_seconds'],
                  synthetic_audio=True, authentication=True, paired_inference=True,
                  cached_retry=True, changed_audio_rejected=True, review_saved=True,
                  browser_origin_rejected=True, noise_advice=result['noise_analysis'],
                  noise_synthetic_checks=noise_checks, noise_cached_retry=True)
    report['noise_calibration_verified'] = False
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps(report, ensure_ascii=False))


if __name__ == '__main__':
    main()
