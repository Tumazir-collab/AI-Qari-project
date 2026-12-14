"""Acquire public diagnostic sources; never modifies app assets."""
import concurrent.futures
import hashlib
import html
import json
from pathlib import Path
import re
import subprocess
import urllib.parse
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'output/thaa-reference-probe/expanded'
OUT.mkdir(parents=True, exist_ok=True)
HEADERS = {'User-Agent': 'Mozilla/5.0'}
PAGES = {
    'islamcan': 'https://islamcan.com/learn-arabic/arabic-alphabets.shtml',
    'academie': 'https://academielanguearabe.fr/blog-monde-arabe/langue/alphabet-arabe-audio/',
    'polly': 'https://pollylingu.al/ar/en/alphabet',
    'libretexts': 'https://human.libretexts.org/Bookshelves/Languages/Arabic/Arabic_Level_One/03:_Chapter_Three-_Greeting/3.03:_Letter_Thaa-',
    'welearn': 'https://welearnarabic.com/alphabet/thaa/',
    'englisharabic': 'https://englishtoarabic.org/script/letters/thaa/',
}
DIRECT = {
    'arabicom-name': 'https://arabic-om.com/wp-content/uploads/2026/06/THAA.mp3',
    'arabicom-sound': 'https://arabic-om.com/wp-content/uploads/2026/06/THA-1.mp3',
}

def fetch(url):
    url = urllib.parse.quote(url, safe=':/?=&%')
    with urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS), timeout=45) as response:
        return response.read()

def page_task(item):
    name, url = item
    try:
        data = fetch(url).decode('utf-8', errors='replace')
        (OUT / f'{name}-page.html').write_text(data, encoding='utf-8')
        links = sorted(set(html.unescape(x) for x in re.findall(r'''["']([^"'<>]+\.(?:mp3|wav|ogg)(?:\?[^"'<>]*)?)["']''', data)))
        youtube = sorted(set(re.findall(r'(?:youtube\.com/embed/|youtu\.be/)([\w-]{11})', data)))
        print(json.dumps({'page':name, 'audio':links, 'youtube':youtube},ensure_ascii=True),flush=True)
        return {'name':name,'page_url':url,'audio_links':links,'youtube_ids':youtube}
    except Exception as exc:
        return {'name':name,'page_url':url,'error':str(exc)}

def download(name, url, page=None):
    try:
        source = OUT / (name + Path(urllib.parse.urlparse(url).path).suffix)
        data = fetch(url)
        source.write_bytes(data)
        duration = subprocess.check_output(['ffprobe','-v','error','-show_entries','format=duration','-of','default=noprint_wrappers=1:nokey=1',str(source)],text=True).strip()
        row = {'name':name,'source_url':url,'page_url':page,'path':str(source.relative_to(ROOT)), 'duration':float(duration),'sha256':hashlib.sha256(data).hexdigest()}
        print(json.dumps(row),flush=True)
        return row
    except Exception as exc:
        return {'name':name,'source_url':url,'error':str(exc)}

if __name__ == '__main__':
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        pages = list(pool.map(page_task,PAGES.items()))
    (OUT / 'discovery.json').write_text(json.dumps(pages,indent=2,ensure_ascii=False),encoding='utf-8')
    jobs = [(name,url,None) for name,url in DIRECT.items()]
    for page in pages:
        for index, link in enumerate(page.get('audio_links', [])):
            if re.search(r'thaa|tha[._/-]|5-T|th_a|04',link,re.I) or page['name'] in ('libretexts','welearn','englisharabic'):
                jobs.append((f"{page['name']}-{index}",urllib.parse.urljoin(page['page_url'],link),page['page_url']))
        if page['name']=='islamcan':
            # Source order follows the Letter 4 (Tha) entry.
            links=page.get('audio_links',[])
            print('ISLAMCAN LINKS '+json.dumps(links),flush=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        rows=list(pool.map(lambda job:download(*job),jobs))
    (OUT / 'downloads.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False),encoding='utf-8')
