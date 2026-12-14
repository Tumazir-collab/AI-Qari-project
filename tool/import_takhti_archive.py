"""Import per-exercise reference audio from the reviewed All Audios.zip archive."""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path, PurePosixPath
import subprocess
from tempfile import TemporaryDirectory
import wave
from zipfile import ZipFile

from import_takhti_recordings import ROOT, speech_regions

SOURCES = {
    'T5.mp3': (5, 0, 84, '2dbe818b96a8949dc36840a8171294a0cc0373b65f4e0724715859872efecb44'),
    'T8P1.mp3': (8, 0, 84, 'b868fe7c8d15d5cd393016a5763717a544f43ed40c5e9e1a2120554076a96445'),
    'T8P2.mp3': (8, 84, 56, '2d80422f47671bfbf47d4c820285346cfa8b03e62b1377302cdbcd4a95007c1f'),
    'T10.mp3': (10, 0, 48, '363d3179acd12629f61b3fc7c4a72c2864b1462ed5dde17c55fc7d41e9dd5673'),
    'T11.mp3': (11, 0, 147, 'e0f155cce97d2e3d385fd83dcd3aac2e75a1d9bdbfc1fab74b64c6777b47a313'),
    'T12 Final.mp3': (12, 0, 69, 'cff6812872a2a57a17505b4605f1cd7424a9907aded25dae0f2240e672374930'),
    'T13.mp3': (13, 0, 56, 'ff2d8bccdaa1a409d3e8bd81e50786f85b27919b7e441c4aff0d70f84fcc926c'),
    'T14.mp3': (14, 0, 24, 'f3ece3568369fb29d008ebc65b52f698610a7586c2e56e10cd0c53d764357801'),
    'TK15.mp3': (15, 0, 10, 'f7671a5523557dcaf4945426fafe76e4278d6a3e378c2349018e7e68c1b59dd3'),
    'T16.mp3': (16, 0, 11, '2358da31effdeadfc74ae5dddfb42afa83e2cc3645583462276cf586127af3c9'),
}
MISSING_ITEMS = ('takhti_11/item_018', 'takhti_13/item_025')
# Takhti 13 source positions 25 and 26 were read as separate exercises.
ARCHIVE_ONLY_REGIONS = {13: {25, 26}}
SILENCE_SECONDS = .65
SILENCE_DB = -42


def map_clips(archive, catalog, work):
    clips = []
    with ZipFile(archive) as contents:
        for name, (takhti, offset, count, digest) in SOURCES.items():
            members = [member for member in contents.namelist()
                       if PurePosixPath(member).name == name]
            if len(members) != 1:
                raise ValueError(f'Expected exactly one recording named {name}.')
            recording = contents.read(members[0])
            if hashlib.sha256(recording).hexdigest() != digest:
                raise ValueError(f'{name}: recording differs from the reviewed source.')
            source = work / name
            source.write_bytes(recording)
            # The fourth Takhti 10 sound has only about 120 ms above threshold.
            minimum = .085 if takhti == 10 else .15
            regions = speech_regions(source, SILENCE_SECONDS, SILENCE_DB, minimum)
            if len(regions) != count:
                raise ValueError(f'{name}: expected {count} regions, found {len(regions)}.')
            regions = [region for index, region in enumerate(regions, 1)
                       if index not in ARCHIVE_ONLY_REGIONS.get(takhti, ())]
            cells = [(page['page'], cell) for page in catalog if page['takhti'] == takhti
                     for cell in page['cells'] if cell['id'] not in MISSING_ITEMS]
            if takhti == 8:
                cells = cells[offset:offset + count]
            for (page, cell), (start, end) in zip(cells, regions, strict=True):
                asset = f"assets/audio/takhti_{takhti}/{page}/{cell['audioKey'].rsplit('/', 1)[-1]}.wav"
                flac = asset.replace('assets/audio/', 'assets/audio_lossless/').replace('.wav', '.flac')
                clips.append(dict(takhti=takhti, item_id=cell['id'], arabic=cell['arabic'],
                                  source=name, start=round(max(0, start - .12), 6),
                                  end=round(end + .13, 6), asset=asset, flac=flac))
    expected = {(page['takhti'], cell['id']) for page in catalog
                if page['takhti'] in {spec[0] for spec in SOURCES.values()}
                for cell in page['cells'] if cell['id'] not in MISSING_ITEMS}
    if {(clip['takhti'], clip['item_id']) for clip in clips} != expected or len(clips) != len(expected):
        raise ValueError('The archive mapping does not cover the current catalog exactly.')
    return clips


def encode_clip(clip, work):
    wav = work / clip['asset']
    flac = work / clip['flac']
    for target in (wav, flac):
        target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(clip['start']), '-i', str(work / clip['source']),
                    '-t', str(clip['end'] - clip['start']), '-ac', '1', '-ar', '24000',
                    '-map_metadata', '-1', '-c:a', 'pcm_s16le', str(wav)], check=True)
    with wave.open(str(wav)) as audio:
        if not .25 <= audio.getnframes() / 24000 <= 20:
            raise ValueError(f'{clip["item_id"]}: unsupported clip duration')
    subprocess.run(['ffmpeg', '-v', 'error', '-i', str(wav), '-map_metadata', '-1', '-metadata_header_padding', '0',
                    '-c:a', 'flac', '-compression_level', '8', str(flac)], check=True)
    clip['sha256'] = hashlib.sha256(wav.read_bytes()).hexdigest()
    clip['flac_sha256'] = hashlib.sha256(flac.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archive', type=Path)
    parser.add_argument('--catalog', type=Path, default=ROOT / 'build/reference-audio-catalog.json')
    args = parser.parse_args()
    catalog = json.loads(args.catalog.read_text(encoding='utf-8'))
    with TemporaryDirectory(prefix='takhti-audio-', dir=ROOT / 'build') as directory:
        work = Path(directory)
        clips = map_clips(args.archive, catalog, work)
        with ThreadPoolExecutor(max_workers=6) as executor:
            list(executor.map(lambda clip: encode_clip(clip, work), clips))
        for clip in clips:
            for asset in (clip['asset'], clip['flac']):
                target = ROOT / asset
                target.parent.mkdir(parents=True, exist_ok=True)
                (work / asset).replace(target)

    manifest = dict(
        sources={name: {'sha256': spec[3], 'silence_seconds': SILENCE_SECONDS, 'silence_db': SILENCE_DB}
                 for name, spec in SOURCES.items()},
        missing_item_ids=MISSING_ITEMS,
        clips=clips,
    )
    evidence = ROOT / 'docs/evidence/takhti-archive-audio-map.json'
    evidence.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(dict(sorted(Counter(clip['takhti'] for clip in clips).items())))


if __name__ == '__main__':
    main()
