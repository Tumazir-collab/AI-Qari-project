"""Bundle source MP3s and their 40 ms speech envelopes."""
import array
import json
import math
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT.parent / 'chatacter voices'
OUT = ROOT / 'assets/audio/lesson_guide'
CLIPS = {
    'greeting': ('Assalamu', 'Assalamu alaikum, dear! Ready for today’s lesson? Let’s begin!'),
    'instruction': ('Listen carefully', 'Listen carefully, then hold the mic to repeat after me.'),
    'success': ('Wow,', 'Subhan’Allah! Beautiful reading.'),
    'retryShort': ("Oops! Let's listen again..", 'Oops! Let’s listen again.'),
    'retryKind': ("Oops! Let's listen again,", 'Oops! Let’s listen again. You can do it!'),
    'tricky': ('Hmm,', 'Hmm, that’s a tricky one. Give it your best this time.'),
}

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    catalog = {}
    for event, (prefix, transcript) in CLIPS.items():
        source, = [p for p in SOURCE.iterdir() if p.name.startswith(prefix)]
        destination = OUT / f'{event}.mp3'
        if event == 'success':
            # Cut in the pause between "reading" (2.58 s) and "Let's" (3.22 s).
            subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', str(source),
                '-t', '2.95', '-af', 'afade=t=out:st=2.80:d=0.15',
                '-codec:a', 'libmp3lame', '-q:a', '2', str(destination)], check=True)
        else:
            shutil.copyfile(source, destination)
        pcm = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(destination),
            '-f', 's16le', '-ac', '1', '-ar', '16000', '-'])
        samples = array.array('h', pcm)
        envelope = []
        for offset in range(0, len(samples), 640):
            window = samples[offset:offset + 640]
            rms = math.sqrt(sum(float(s) ** 2 for s in window) / len(window)) / 32768
            envelope.append(round(min(1, max(0, (rms - .012) / .12)), 3))
        catalog[event] = dict(file=f'{event}.mp3', transcript=transcript,
            step_ms=40, envelope=envelope, duration_ms=round(len(samples)/16),
            source=source.name, listening_verified=False)
    (OUT / 'catalog.json').write_text(json.dumps(catalog, ensure_ascii=False, indent=2), encoding='utf-8')
    print(f'Prepared {len(catalog)} clips; human listening verification remains pending.')

if __name__ == '__main__':
    main()
