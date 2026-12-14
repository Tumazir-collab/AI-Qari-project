"""Export pixel-identical runtime WebP assets; retain original PNG provenance.

Run with the existing development Python/Pillow installation. This is a build
tool, not an app dependency. --check verifies exports without writing files.
"""

import argparse
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
IMAGES = ROOT / "assets/images"
NAMES = (
    "courtyard-masthead-mint", "courtyard-practice-frame-mint", "courtyard-lesson-art-mint",
    "family-welcome-mint", "qaria-tumazir", "qari-mint-mark", "splash-mint-mark",
    "lesson-ready-mint",
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    entries = []
    for name in NAMES:
        source = IMAGES / f"{name}.png"
        target = IMAGES / f"{name}.webp"
        with Image.open(source) as original:
            if not args.check:
                # Preserve RGB beneath transparent pixels.
                original.save(target, "WEBP", lossless=True, exact=True, method=6)
            with Image.open(target) as exported:
                assert original.size == exported.size, name
                assert original.convert("RGBA").tobytes() == exported.convert("RGBA").tobytes(), name
        assert target.stat().st_size < source.stat().st_size, name
        entries.append({"source": source.relative_to(ROOT).as_posix(),
                        "runtime": target.relative_to(ROOT).as_posix(),
                        "source_bytes": source.stat().st_size,
                        "runtime_bytes": target.stat().st_size,
                        "pixels_identical": True})
    report = {"encoding": "lossless WebP", "images": entries,
              "source_bytes": sum(e["source_bytes"] for e in entries),
              "runtime_bytes": sum(e["runtime_bytes"] for e in entries)}
    if not args.check:
        (ROOT / "docs/evidence/runtime-image-assets.json").write_text(
            json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({k: v for k, v in report.items() if k != "images"}))


if __name__ == "__main__":
    main()
