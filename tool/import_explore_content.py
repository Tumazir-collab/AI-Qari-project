"""Import immutable source text; fail rather than publish a partial Quran.

Network downloads are cached under build/. Run --check for offline validation.
Editorial Urdu devotional meanings and Hanafi instructions are maintained
separately and require content review before distribution.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import re
from pathlib import Path
import time
from urllib.request import Request, urlopen
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / 'build/explore-import'
DEST = ROOT / 'assets/explore'
DAILY = [1, 28, 69, 70, 6, 7, 8, 9, 2, 3, 10, 11, 13, 14, 15,
         95, 96, 105, 97, 98, 64, 65, 61, 77, 78, 49, 124, 34, 129]


def fetch(name, url):
    path = CACHE / name
    if path.exists():
        return path.read_bytes()
    for attempt in range(4):
        try:
            data = urlopen(Request(url, headers={'User-Agent': 'Mozilla/5.0'}), timeout=45).read()
            path.write_bytes(data)
            return data
        except Exception:
            if attempt == 3:
                raise
            time.sleep(2 ** attempt)


def source_json(name, url):
    return json.loads(fetch(name, url).decode('utf-8-sig'))


def validate(quran):
    assert len(quran['surahs']) == 114
    assert sum(len(s['ayahs']) for s in quran['surahs']) == 6236
    for number, surah in enumerate(quran['surahs'], 1):
        assert surah['id'] == number
        for index, ayah in enumerate(surah['ayahs'], 1):
            assert ayah['id'] == index
            assert all(isinstance(ayah[k], str) and ayah[k].strip() for k in ['ar', 'en', 'ur'])
    assert len(quran['juz']) == 30


def main():
    args = argparse.ArgumentParser()
    args.add_argument('--check', action='store_true')
    options = args.parse_args()
    if options.check:
        validate(json.loads((DEST / 'quran.json').read_text(encoding='utf-8')))
        print('114 surahs, 6236 ayahs, two translations and 30 juz validated.')
        return
    CACHE.mkdir(parents=True, exist_ok=True)
    DEST.mkdir(parents=True, exist_ok=True)
    text = fetch('quran.txt', 'https://tanzil.net/pub/download/index.php?quranType=uthmani&outType=txt&agree=true').decode('utf-8-sig')
    meta = ET.fromstring(fetch('quran-data.xml', 'https://tanzil.net/res/text/metadata/quran-data.xml'))
    lines = [line for line in text.splitlines() if line and not line.startswith('#')]
    assert len(lines) == 6236, len(lines)
    arabic = {}
    for node in meta.find('suras'):
        for i in range(1, int(node.attrib['ayas']) + 1):
            arabic[int(node.attrib['index']), i] = lines[int(node.attrib['start']) + i - 1]
    jobs = [(lang, key, n) for lang, key in [('en', 'english_saheeh'), ('ur', 'urdu_junagarhi')] for n in range(1, 115)]

    def translation(job):
        lang, key, n = job
        rows = source_json(f'{lang}{n}.json', f'https://quranenc.com/api/v1/translation/sura/{key}/{n}')['result']
        assert all(int(row['sura']) == n for row in rows)
        return (lang, n), {int(row['aya']): row for row in rows}

    with ThreadPoolExecutor(max_workers=4) as pool:
        translations = dict(pool.map(translation, jobs))
    surahs = []
    for node in meta.find('suras'):
        n = int(node.attrib['index'])
        ayahs = []
        for i in range(1, int(node.attrib['ayas']) + 1):
            raw = arabic[n, i]
            a = {'id': i, 'ar': raw}
            if i == 1 and n not in (1, 9):
                # Tanzil prepends the unnumbered basmala.
                parts=raw.split(' ',4)
                prefix=' '.join(parts[:4])
                normalize=lambda s: re.sub('[\u064B-\u065F\u0670\u06D6-\u06ED]','',s).replace('ٱ','ا')
                assert len(parts)==5 and normalize(prefix)==normalize(arabic[1,1])
                a.update(ar_source=raw, ar=parts[4])
            for lang in ['en', 'ur']:
                row = translations[lang, n][i]
                a[lang] = row['translation']
                a[lang + '_notes'] = row.get('footnotes', '')
            ayahs.append(a)
        surahs.append({'id': n, 'ar': node.attrib['name'], 'name': node.attrib['tname'],
                       'meaning': node.attrib['ename'], 'ayahs': ayahs,
                       **({'bismillah': ' '.join(arabic[n,1].split(' ',4)[:4])} if n not in (1, 9) else {})})
    quran = {'version': 1, 'surahs': surahs,
             'juz': [{'id': int(e.attrib['index']), 'surah': int(e.attrib['sura']), 'ayah': int(e.attrib['aya'])} for e in meta.find('juzs')]}
    validate(quran)
    quran['license'] = '\n'.join(line for line in text.splitlines() if line.startswith('#')) + '\nhttps://tanzil.net/docs/text_license'
    editions = {}
    for language, key in [('en','english_saheeh'),('ur','urdu_junagarhi')]:
        metadata = source_json(f'editions-{language}.json', f'https://quranenc.com/api/v1/translations/list/{language}')
        editions[key] = next(row for row in next(iter(metadata.values())) if row['key'] == key)
    quran['translation_editions'] = editions
    (DEST / 'quran.json').write_text(json.dumps(quran, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
    index = source_json('duas_en.json', 'https://www.hisnmuslim.com/api/en/husn_en.json')['English']
    index = {int(r['ID']): r for r in index}
    chapters = []
    for n in sorted(set(DAILY + [16, 17, 18, 19, 20, 22, 23, 24, 25, 27, 32])):
        rows = next(iter(source_json(f'dua{n}.json', f'https://www.hisnmuslim.com/api/en/{n}.json').values()))
        chapters.append({'id': n, 'title': index[n]['TITLE'], 'items': [
            {'id': int(r['ID']), 'ar': r['ARABIC_TEXT'], 'en': r['TRANSLATED_TEXT'],
             'repeat': int(r['REPEAT']), 'audio': r['AUDIO'].replace('http://', 'https://'),
             'reference': f'Hisn al-Muslim, chapter {n}, entry {r["ID"]}'} for r in rows]})
    assert len({r['id'] for r in chapters}) == len(chapters)
    (DEST / 'devotions.json').write_text(json.dumps({'daily': DAILY, 'chapters': chapters}, ensure_ascii=False, indent=2), encoding='utf-8')
    notice = '\n'.join(line for line in text.splitlines() if line.startswith('#'))
    (DEST / 'TANZIL-LICENSE.txt').write_text(notice + '\nhttps://tanzil.net/docs/text_license\n', encoding='utf-8')
    (DEST / 'sources.json').write_text(json.dumps({
        'quran': 'https://tanzil.net', 'translations': ['https://quranenc.com/en/browse/english_saheeh', 'https://quranenc.com/en/browse/urdu_junagarhi'],
        'devotions': 'https://www.hisnmuslim.com/',
        'urdu_reference': 'https://islamhouse.com/ur/books/1584/',
        'quran_source_sha256': hashlib.sha256(text.encode('utf-8')).hexdigest(),
        'translation_editions': editions,
        'urdu_meanings': 'Prepared for AI.QARI from the sourced Arabic and English at the user\u2019s request, without an in-app review label.',
        'quran_audio': 'MP3Quran reciter 123, moshaf 123, Hafs an Asim',
        'quran_ayah_audio': {'reciter': 'Mishary Rashid Alafasy', 'catalog': 'https://everyayah.com/recitations_ayat.html', 'base_url': 'https://everyayah.com/data/Alafasy_128kbps/', 'checksum_manifest': 'https://everyayah.com/data/Alafasy_128kbps/000_checksum.md5', 'mapping': 'SSSAAA.mp3: 3-digit surah followed by 3-digit ayah', 'coverage_checked': 6236},
        'editorial_review': 'User will check the Urdu meanings. Qualified Hanafi guidance and physical-device validation are release gates.'
    }, indent=2) + '\n', encoding='utf-8')
    print(f'Imported {len(surahs)} surahs and {len(chapters)} devotional chapters.')


if __name__ == '__main__':
    main()
