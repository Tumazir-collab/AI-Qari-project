"""Verify packaged mascot assets and report the local ARM64 build evidence."""
import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path
from zipfile import ZipFile


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--apk', type=Path, required=True)
    parser.add_argument('--build-tools', type=Path, required=True)
    parser.add_argument('--expected-version', type=int, required=True)
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    assets = root / 'assets/animations/tumazir_mini'
    manifest = json.loads((assets / 'manifest.json').read_text())
    verified = []
    voice_verified = []
    with ZipFile(args.apk) as bundle:
        assert bundle.testzip() is None
        names = bundle.namelist()
        for state in [*manifest['states'], *manifest.get('scenes', [])]:
            for file in [assets / state['asset'], assets / 'posters' / (state['id'] + '.png')]:
                name = 'assets/flutter_assets/' + file.relative_to(root).as_posix()
                assert bundle.read(name) == file.read_bytes(), name
                verified.append(name)
        assert not any('/tumazir_mini/source/' in name for name in names)
        assert not any(name.endswith('/.env') for name in names)
        assert 'lib/arm64-v8a/libapp.so' in names
        voice_dir = root / 'assets/audio/lesson_guide'
        if (voice_dir / 'catalog.json').exists():
            catalog = json.loads((voice_dir / 'catalog.json').read_text(encoding='utf-8'))
            for file in [voice_dir / 'catalog.json',
                         *(voice_dir / clip['file'] for clip in catalog.values())]:
                name = 'assets/flutter_assets/' + file.relative_to(root).as_posix()
                assert bundle.read(name) == file.read_bytes(), name
                voice_verified.append(name)
            bundled_voices = {name for name in names
                              if name.startswith('assets/flutter_assets/assets/audio/lesson_guide/')}
            assert bundled_voices == set(voice_verified), 'Unexpected guide audio in APK'
            bush = root / 'assets/icons/journey_shrub.svg'
            assert bundle.read('assets/flutter_assets/' + bush.relative_to(root).as_posix()) == bush.read_bytes()

    def run(name, *arguments):
        result = subprocess.run([str(args.build_tools / name), *arguments],
                                capture_output=True, text=True)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout

    badging = run('aapt.exe', 'dump', 'badging', str(args.apk))
    version = int(re.search(r"versionCode='(\d+)'", badging).group(1))
    assert version == args.expected_version
    signature = run('apksigner.bat', 'verify', '--verbose', str(args.apk))
    assert 'v2 scheme (APK Signature Scheme v2): true' in signature
    run('zipalign.exe', '-c', '4', str(args.apk))
    report = {
        'apk': args.apk.relative_to(root).as_posix() if args.apk.is_absolute() else args.apk.as_posix(),
        'package': re.search(r"package: name='([^']+)'", badging).group(1),
        'version_code': version, 'abi': 'arm64-v8a',
        'sha256': hashlib.sha256(args.apk.read_bytes()).hexdigest(),
        'bytes': args.apk.stat().st_size, 'signature_v2_verified': True,
        'zip_alignment_verified': True, 'zip_integrity_verified': True,
        'runtime_mascot_files_verified': len(verified), 'all_mascot_bytes_match_source': True,
        'runtime_voice_files_verified': len(voice_verified),
        'all_voice_bytes_match_source': True,
        'authoring_sources_bundled': False, 'env_file_bundled': False,
        'physical_device_tested': False,
    }
    target = root / (args.report or 'docs/evidence/mascot-integration-apk-verification.json')
    target.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
