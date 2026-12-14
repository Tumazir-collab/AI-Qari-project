"""Cut the supplied recordings in canonical cell order (Takhtis 2-7, 9-10).

First export build/reference-audio-catalog.json with
QARI_AUDIO_CATALOG=build/reference-audio-catalog.json flutter test
--no-pub tool/export_reference_audio_catalog_test.dart.
Original recordings are never modified. No model or online service is needed.
"""
import hashlib
import argparse
import json
from pathlib import Path
import re
import subprocess
import wave

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT.parent
PARTS = {
    2: [('t 2 part 1.m4a.mp4', .5, -35, 35), ('t2 p2.m4a.mp4', .5, -35, 50), ('t2 p3.m4a.mp4', .8, -35, 42)],
    3: [('takhti 3.m4a.mp4', .5, -35, 14)],
    4: [('T4 P1.m4a.mp4', .5, -35, 57), ('T4 P2.m4a.mp4', .5, -35, 27)],
    5: [('T 5 P1.m4a.mp4', .5, -35, 45), ('T5 P2.m4a.mp4', .5, -35, 39)],
    6: [('t6 p1.m4a.mp4', .5, -28, 30), ('t6p2.m4a.mp4', .5, -28, 24)],
    7: [('t7 part1.m4a.mp4', .5, -28, 45), ('T7 Part 2.m4a.mp4', .5, -28, 54)],
    9: [('T9 p1.m4a.mp4', .5, -28, 52), ('T9 P2.m4a.mp4', .5, -28, 49)],
    10: [('T 10 P1.m4a.mp4', .5, -35, 30), ('T 10 P2.m4a.mp4', .5, -35, 18)],
}


def speech_regions(path, pause, noise=-35, minimum_duration=.15):
    duration = float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries',
                     'format=duration', '-of', 'default=noprint_wrappers=1:nokey=1', str(path)], text=True))
    result = subprocess.run(['ffmpeg', '-hide_banner', '-i', str(path), '-af',
                             f'silencedetect=noise={noise}dB:d={pause}', '-f', 'null', '-'],
                            capture_output=True, text=True, check=True)
    regions, cursor = [], 0.0
    events = re.findall(r'silence_(start|end): ([\d.]+)', result.stderr)
    for kind, value in events:
        value = float(value)
        if kind == 'start' and value - cursor > minimum_duration:
            regions.append((cursor, value))
        if kind == 'end':
            cursor = value
    if (not events or events[-1][0] == 'end') and duration - cursor > minimum_duration:
        regions.append((cursor, duration))
    return regions


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--takhti', type=int, nargs='+', choices=PARTS, default=[2, 3, 4, 5])
    parser.add_argument('--output-map', default='docs/evidence/takhti2-5-audio-map.json')
    args = parser.parse_args()
    catalog = json.loads((ROOT / 'build/reference-audio-catalog.json').read_text(encoding='utf-8'))
    plan, sources = [], {}
    for takhti in args.takhti:
        parts = PARTS[takhti]
        recordings = []
        for filename, pause, noise, count in parts:
            path = SOURCE / filename
            regions = speech_regions(path, pause, noise)
            assert len(regions) == count, f'{filename}: expected {count} regions, found {len(regions)}'
            sources[filename] = {'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
                                 'silence_seconds': pause, 'silence_db': noise}
            for index, (start, end) in enumerate(regions):
                if takhti == 3 and index == 11:
                    # The two continuous letter groups meet at 118.000 s.
                    recordings.extend([(filename, max(0, start - .1), 118.0),
                                       (filename, 118.0, end + .12)])
                else:
                    recordings.append((filename, max(0, start - .1), end + .12))
        cells = [(page['page'], cell) for page in catalog if page['takhti'] == takhti for cell in page['cells']]
        assert len(recordings) == len(cells), f'Takhti {takhti}: recordings do not match the catalog'
        for (page, cell), (filename, start, end) in zip(cells, recordings):
            assert cell['audioKey'] == cell['id']
            plan.append(dict(takhti=takhti, item_id=cell['id'], arabic=cell['arabic'],
                             source=filename, start=round(start, 6), end=round(end, 6),
                             asset=f"assets/audio/takhti_{takhti}/{page}/{cell['audioKey'].split('/')[-1]}.wav"))
    assert len({item['asset'] for item in plan}) == len(plan)
    for item in plan:
        target = ROOT / item['asset']
        target.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', str(item['start']), '-i',
                        str(SOURCE / item['source']), '-t', str(item['end'] - item['start']),
                        '-ac', '1', '-ar', '24000', '-c:a', 'pcm_s16le', str(target)], check=True)
        with wave.open(str(target)) as wav:
            assert (wav.getnchannels(), wav.getsampwidth(), wav.getframerate()) == (1, 2, 24000)
            assert .25 <= wav.getnframes() / 24000 <= 20, item['asset']
        item['sha256'] = hashlib.sha256(target.read_bytes()).hexdigest()
    evidence = ROOT / args.output_map
    evidence.write_text(json.dumps({'sources': sources, 'clips': plan}, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print('Imported:', {takhti: sum(item['takhti'] == takhti for item in plan) for takhti in args.takhti})


if __name__ == '__main__':
    main()
