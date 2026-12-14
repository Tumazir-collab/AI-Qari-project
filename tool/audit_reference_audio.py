"""Validate bundled WAV integrity and report signal/size metrics without changes."""

import array
import hashlib
import json
import math
from pathlib import Path
import sys
import wave
import zlib

ROOT = Path(__file__).resolve().parents[1]


def main():
    files = sorted((ROOT / "assets/audio").rglob("*.wav"))
    assert len(files) == 1099, f"Unexpected clip count: {len(files)}"
    current_clips = {}
    for name in ("takhti2-5-audio-map.json", "takhti6-7-9-10-audio-map.json",
                 "takhti-archive-audio-map.json"):
        manifest = json.loads((ROOT / "docs/evidence" / name).read_text(encoding="utf-8"))
        for clip in manifest["clips"]:
            current_clips[clip["asset"]] = clip
    for clip in current_clips.values():
        data = (ROOT / clip["asset"]).read_bytes()
        assert hashlib.sha256(data).hexdigest() == clip["sha256"], clip["asset"]
        if "flac" in clip:
            data = (ROOT / clip["flac"]).read_bytes()
            assert hashlib.sha256(data).hexdigest() == clip["flac_sha256"], clip["flac"]
    durations = []
    levels = []
    hashes = set()
    raw_bytes = compressed_bytes = 0
    for file in files:
        with wave.open(str(file)) as wav:
            assert (wav.getnchannels(), wav.getframerate(), wav.getsampwidth()) == (1, 24000, 2), file
            pcm = wav.readframes(wav.getnframes())
            assert len(pcm) == wav.getnframes() * 2, file
            samples = array.array("h", pcm)
            if sys.byteorder != "little":
                samples.byteswap()
            assert samples and any(samples), f"Silent/empty: {file}"
            assert all(abs(sample) < 32767 for sample in samples), f"Clipping: {file}"
            rms = math.sqrt(sum(sample * sample for sample in samples) / len(samples))
            level = 20 * math.log10(rms / 32768)
            assert level > -40, f"Unusually quiet: {file}"
            levels.append(level)
            durations.append(wav.getnframes() / wav.getframerate())
            digest = hashlib.sha256(pcm).hexdigest()
            assert digest not in hashes, f"Duplicate PCM: {file}"
            hashes.add(digest)
        data = file.read_bytes()
        raw_bytes += len(data)
        compressed_bytes += len(zlib.compress(data))
    report = {"clips": len(files), "import_hashes_verified": len(current_clips),
              "format": "mono 24000 Hz PCM16 WAV",
              "min_seconds": min(durations), "max_seconds": max(durations),
              "quietest_rms_dbfs": min(levels), "loudest_rms_dbfs": max(levels),
              "silent_clips": 0, "clipped_samples": 0, "duplicate_pcm": 0,
              "raw_bytes": raw_bytes, "estimated_deflate_bytes": compressed_bytes}
    if "--report" in sys.argv:
        (ROOT / "docs/evidence/reference-audio-audit.json").write_text(
            json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
