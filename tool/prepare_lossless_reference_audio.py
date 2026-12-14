"""Create/verify lossless bundled FLAC references; retain the source WAV archive.

Run: python tool/prepare_lossless_reference_audio.py [--verify-only]
Requires ffmpeg on PATH. No resampling, filtering, or normalization is performed.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import hashlib
import json
from pathlib import Path
import subprocess
import wave

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'assets/audio'
DEST = ROOT / 'assets/audio_lossless'
MANIFEST = ROOT / 'docs/evidence/reference-audio-lossless.json'


def sha(data):
    return hashlib.sha256(data).hexdigest()


def convert(source, verify_only):
    target = DEST / source.relative_to(SOURCE).with_suffix('.flac')
    original = source.read_bytes()
    with wave.open(str(source), 'rb') as wav:
        channels, rate, width, frames = wav.getnchannels(), wav.getframerate(), wav.getsampwidth(), wav.getnframes()
        assert (channels, rate, width) == (1, 24000, 2), f'Unexpected source format: {source}'
        pcm = wav.readframes(frames)
    assert len(pcm) == frames * channels * width
    if not verify_only:
        target.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-y', '-i', str(source), '-map', '0:a:0',
                        '-map_metadata', '-1', '-metadata_header_padding', '0', '-c:a', 'flac', '-compression_level', '8', '-sample_fmt', 's16',
                        str(target)], check=True, capture_output=True)
    compressed = target.read_bytes()
    assert compressed[:4] == b'fLaC' and compressed[4] & 0x7f == 0 and int.from_bytes(compressed[5:8], 'big') == 34
    stream = int.from_bytes(compressed[18:26], 'big')
    assert (stream >> 44, ((stream >> 41) & 7) + 1, ((stream >> 36) & 31) + 1, stream & ((1 << 36) - 1)) == (rate, channels, width * 8, frames), str(target)
    decoded = subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-i', str(target), '-map', '0:a:0',
                              '-c:a', 'pcm_s16le', '-f', 's16le', 'pipe:1'], check=True, capture_output=True).stdout
    assert decoded == pcm, f'PCM changed: {source}'
    assert source.read_bytes() == original, f'Source modified: {source}'
    return dict(source=source.relative_to(ROOT).as_posix(), asset=target.relative_to(ROOT).as_posix(),
                source_sha256=sha(original), asset_sha256=sha(compressed), source_pcm_sha256=sha(pcm),
                decoded_pcm_sha256=sha(decoded), channels=channels, sample_rate=rate,
                bits_per_sample=width * 8, frames=frames, source_bytes=len(original), asset_bytes=len(compressed))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--verify-only', action='store_true')
    parser.add_argument('--workers', type=int, default=4)
    args = parser.parse_args()
    # The original Takhti 13 archive reads the current combined phrase in two clips.
    split_source = SOURCE / 'takhti_13/takhti13_page_2'
    archive_only = {split_source / f'item_{number:03}.wav' for number in (25, 26)}
    files = sorted(set(SOURCE.glob('takhti_*/**/*.wav')) - archive_only)
    assert len(files) == 1097, f'Expected 1097 references, found {len(files)}'
    clips = []
    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        for future in as_completed([pool.submit(convert, path, args.verify_only) for path in files]):
            clips.append(future.result())
            if len(clips) % 50 == 0:
                print(f'Verified {len(clips)}/{len(files)}', flush=True)
    clips.sort(key=lambda clip: clip['source'])
    assert {p.relative_to(ROOT).as_posix() for p in DEST.rglob('*.flac')} == {c['asset'] for c in clips}
    report = dict(format='FLAC, lossless PCM16, mono 24000 Hz', clips_verified=len(clips),
                  source_bytes=sum(c['source_bytes'] for c in clips), asset_bytes=sum(c['asset_bytes'] for c in clips),
                  all_decoded_pcm_identical=True, clips=clips)
    MANIFEST.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({k:v for k,v in report.items() if k != 'clips'}))


if __name__ == '__main__':
    main()
