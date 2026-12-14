"""Reproduce and verify the lossless Explore illustration conversion.

Run with --convert to recreate accepted outputs and the verification manifest.
The default verifies hashes, dimensions and every decoded RGBA pixel, and checks
that Flutter bundles WebP outputs without also bundling their PNG sources.
Requires Pillow with libwebp support; no application dependency is added.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import zlib
from io import BytesIO
from pathlib import Path
from PIL import Image, __version__ as pillow_version, features

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / 'docs/evidence/lossless-image-conversion.json'
# Flutter decoded the transparent WebP candidates differently.
SOURCES = [ROOT / 'assets/explore/salah-postures.png']


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def record(source: Path, output: Path) -> dict:
    with Image.open(source) as image:
        before = image.convert('RGBA')
    with Image.open(output) as image:
        after = image.convert('RGBA')
    assert before.size == after.size, f'Dimensions changed: {source}'
    assert before.tobytes() == after.tobytes(), f'RGBA pixels changed: {source}'
    original = source.read_bytes()
    converted = output.read_bytes()
    assert len(converted) < len(original), f'Conversion did not shrink: {source}'
    return {
        'source': source.relative_to(ROOT).as_posix(),
        'output': output.relative_to(ROOT).as_posix(),
        'width': before.width,
        'height': before.height,
        'source_bytes': len(original),
        'output_bytes': len(converted),
        'saved_bytes': len(original) - len(converted),
        'source_sha256': sha(original),
        'output_sha256': sha(converted),
        'rgba_sha256': sha(before.tobytes()),
        'exact_rgba_match': True,
    }


def flutter_assets() -> list[str]:
    yaml = (ROOT / 'pubspec.yaml').read_text(encoding='utf-8')
    section = yaml.split('  assets:', 1)[1].split('  fonts:', 1)[0]
    return [line.strip()[2:] for line in section.splitlines()
            if line.strip().startswith('- ')]


def bundled(path: str, assets: list[str]) -> bool:
    return path in assets or any(
        asset.endswith('/') and str(Path(path).parent).replace('\\', '/') + '/' == asset
        for asset in assets
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--convert', action='store_true')
    args = parser.parse_args()
    if args.convert:
        rows = []
        for source in SOURCES:
            output = source.with_suffix('.webp')
            encoded = BytesIO()
            with Image.open(source) as image:
                before = image.convert('RGBA')
                before.save(encoded, format='WEBP', lossless=True,
                            quality=100, method=6, exact=True)
            converted = encoded.getvalue()
            with Image.open(BytesIO(converted)) as image:
                after = image.convert('RGBA')
            assert before.size == after.size and before.tobytes() == after.tobytes(), (
                f'RGBA pixels changed: {source}'
            )
            assert len(converted) < source.stat().st_size, f'Conversion did not shrink: {source}'
            if output.exists():
                assert output.read_bytes() == converted, (
                    f'Encoder output differs from existing asset; review before replacing: {output}'
                )
            else:
                output.write_bytes(converted)
            rows.append(record(source, output))
            print(f"Verified {output.name}: saved {rows[-1]['saved_bytes']:,} bytes", flush=True)
        previous = json.loads(MANIFEST.read_text(encoding='utf-8')) if MANIFEST.exists() else {}
        manifest = {
            'rejected_candidates': previous.get('rejected_candidates', []),
            'historical_rejected_candidates': previous.get('historical_rejected_candidates', []),
            'flutter_validation': 'Run test/lossless_image_assets_test.dart for exact engine RGBA comparison.',
            'encoder': {'pillow': pillow_version, 'libwebp': features.version('webp'),
                        'format': 'WebP lossless', 'method': 6, 'quality': 100, 'exact': True},
            'pixel_comparison': 'All decoded 8-bit RGBA bytes, including RGB under alpha=0',
            'originals': 'Accepted PNG retained outside the Flutter bundle. The six historical Explore candidates were superseded by original storybook illustrations, verified by tool/export_explore_storybook.py --check.',
            'source_bytes': sum(row['source_bytes'] for row in rows),
            'output_bytes': sum(row['output_bytes'] for row in rows),
            'saved_bytes': sum(row['saved_bytes'] for row in rows),
            'images': rows,
            'deflate_level_6_comparison': {
                'source_bytes': sum(len(zlib.compress((ROOT / row['source']).read_bytes(), 6)) for row in rows),
                'output_bytes': sum(len(zlib.compress((ROOT / row['output']).read_bytes(), 6)) for row in rows),
                'saved_bytes': sum(len(zlib.compress((ROOT / row['source']).read_bytes(), 6)) -
                                   len(zlib.compress((ROOT / row['output']).read_bytes(), 6)) for row in rows),
            },
        }
        MANIFEST.parent.mkdir(parents=True, exist_ok=True)
        MANIFEST.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
        print(f"Converted {len(rows)} images; saved {manifest['saved_bytes']:,} bytes")
        return
    manifest = json.loads(MANIFEST.read_text(encoding='utf-8'))
    assets = flutter_assets()
    for expected in manifest['images']:
        actual = record(ROOT / expected['source'], ROOT / expected['output'])
        assert actual == expected, f"Manifest changed: {expected['source']}"
        assert not bundled(expected['source'], assets), f"PNG still bundled: {expected['source']}"
        assert bundled(expected['output'], assets), f"WebP not bundled: {expected['output']}"
    for rejected in manifest.get('rejected_candidates', []):
        source = ROOT / rejected['source']
        assert sha(source.read_bytes()) == rejected['source_sha256']
        assert bundled(rejected['source'], assets)
        assert not bundled(rejected['output'], assets)
    for field in ('source_bytes', 'output_bytes', 'saved_bytes'):
        assert manifest[field] == sum(row[field] for row in manifest['images'])
    print(f"Verified {len(manifest['images'])} exact RGBA matches and exclusive WebP bundling; "
          f"saved {manifest['saved_bytes']:,} bytes")


if __name__ == '__main__':
    main()
