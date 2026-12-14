"""Run a fixed, source-selected Thaa panel through both unchanged models."""
import base64
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import urllib.request
import uuid

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'output/thaa-reference-probe/expanded'
sys.path.insert(0, str(ROOT / 'services/pronunciation'))
from evaluator import judge, edit_operations

downloads = {row['name']: row for row in json.loads((OUT / 'downloads.json').read_text(encoding='utf-8'))}
panel = []
for name, kind, targets in [
    ('arabicom-name', 'letter-name', ['ثَاا', 'ثَااء']),
    ('islamcan-2', 'letter-name', ['ثَاا', 'ثَااء']),
    ('academie-72', 'letter-name', ['ثَاا', 'ثَااء']),
    ('welearn-3', 'letter-name', ['ثَاا', 'ثَااء']),
    ('libretexts-6', 'long-aa', ['ثَاا']),
    ('arabicom-sound', 'source-labelled-demonstration-provisional', ['ثَ','ثَاا','ثَااء']),
    ('libretexts-3', 'short-a', ['ثَ']),
]:
    row = downloads[name]
    panel.append({**row, 'kind':kind, 'diagnostic_targets':targets})
panel.append(dict(name='polly-thaa',path=str((OUT/'polly-thaa.mp3').relative_to(ROOT)),source_url='https://s3.amazonaws.com/lang_src/thaa_a.mp3',page_url='https://pollylingu.al/ar/en/alphabet',kind='letter-name',diagnostic_targets=['ثَاا','ثَااء']))
for name, video, start, end, kind in [
    ('youtube-badri-first', '2PD_dp8uc1Y', .27, 1.04, 'thaa-demonstration-provisional'),
    ('youtube-writing', 'dRN_NJ8EW44', 8.13, 8.98, 'letter-name-provisional'),
]:
    metadata=json.loads((OUT/f'youtube-{video}.info.json').read_text(encoding='utf-8'))
    panel.append(dict(name=name,path=str((OUT/f'youtube-{video}.webm').relative_to(ROOT)),source_url=f'https://www.youtube.com/watch?v={video}',page_url=f'https://www.youtube.com/watch?v={video}',title=metadata['title'],channel=metadata.get('channel'),start=start,end=end,kind=kind,diagnostic_targets=['ثَ','ثَاا','ثَااء'] if name=='youtube-badri-first' else ['ثَاا','ثَااء'],boundary_evidence='silencedetect regions, source lesson and visual Thaa label; not teacher verified'))

# Score the two repetitions separately from the full recording.
for source_name, cuts in [
    ('arabicom-name', [(0, .91), (1.63, 2.47)]),
    ('arabicom-sound', [(0, .89), (1.81, 2.821224)]),
    ('academie-72', [(.67, 1.66), (2.69, 3.75)]),
]:
    original=next(row for row in panel if row['name']==source_name)
    for index,(start,end) in enumerate(cuts,1):
        panel.append({**original,'name':f'{source_name}-utterance-{index}','parent_sample':source_name,'start':start,'end':end,'boundary_evidence':'Both speech regions from fixed -35dB, 0.3s silence detection; 150ms margins where available.'})

credentials=json.loads((Path.home()/'.config/ai-qari/modal-proxy.json').read_text())
headers={key:credentials[key] for key in ('Modal-Key','Modal-Secret')}
headers['Content-Type']='application/json'
results_path=OUT/'paired-results.json'
results=json.loads(results_path.read_text(encoding='utf-8')) if results_path.exists() else []
for existing in results:
    current=next((row for row in panel if row['name']==existing['sample']['name']),None)
    if current:
        existing['sample'].update(current)
        result=existing['result']
        if 'observed_phonemes' in result:
            item=dict(label=current['kind'],targets=current['diagnostic_targets'])
            observed=result['zipformer']['observed_phonemes']
            target=min(item['targets'],key=lambda t:len(edit_operations(t,observed)))
            differences=edit_operations(target,observed)
            existing['posthoc_expected_form']=dict(muaalem=judge(item,result['observed_phonemes'],[t['posterior'] for t in result['tokens']]),zipformer=dict(verdict='uncertain' if not observed else 'different' if differences else 'match',expected_phonemes=target,observed_phonemes=observed,differences=differences,note='Raw phoneme comparison only; no new inference or vocabulary certification.'))
results_path.write_text(json.dumps(results,indent=2,ensure_ascii=False),encoding='utf-8')
for row in panel:
    if any(x['sample']['name']==row['name'] and 'error' not in x['result'] for x in results):
        continue
    wav=OUT/(row['name']+'-16k.wav')
    args=['ffmpeg','-y','-loglevel','error']
    if 'start' in row:
        args += ['-ss',str(row['start'])]
    args += ['-i',str(ROOT/row['path'])]
    if 'end' in row:
        args += ['-t',str(row['end']-row['start'])]
    args += ['-ar','16000','-ac','1','-c:a','pcm_s16le',str(wav)]
    subprocess.run(args,check=True)
    audio=wav.read_bytes()
    row['converted_sha256']=hashlib.sha256(audio).hexdigest()
    payload=dict(attempt_id=str(uuid.uuid4()),item_id='takhti-1-thaa-0',audio_base64=base64.b64encode(audio).decode(),compare_zipformer=True)
    req=urllib.request.Request('https://tumazir--ai-qari-pronunciation-review-web.modal.run/assess',data=json.dumps(payload).encode(),headers=headers)
    try:
        with urllib.request.urlopen(req,timeout=600) as response:
            result=json.load(response)
        item=dict(label=row['kind'],targets=row['diagnostic_targets'])
        zip_observed=result['zipformer']['observed_phonemes']
        target=min(item['targets'],key=lambda t:len(edit_operations(t,zip_observed)))
        edits=edit_operations(target,zip_observed)
        posthoc=dict(muaalem=judge(item,result['observed_phonemes'],[t['posterior'] for t in result['tokens']]),zipformer=dict(verdict='uncertain' if not zip_observed else 'different' if edits else 'match',expected_phonemes=target,observed_phonemes=zip_observed,differences=edits,note='Raw phoneme comparison only; no new model inference or vocabulary certification.'))
        print(json.dumps(dict(name=row['name'],kind=row['kind'],muaalem=result['observed_phonemes'],muaalem_verdict=result['verdict'],zipformer=result['zipformer']['observed_phonemes'],zipformer_verdict=result['zipformer']['verdict'],diagnostic_muaalem=posthoc['muaalem']['verdict'],diagnostic_zipformer=posthoc['zipformer']['verdict']),ensure_ascii=True),flush=True)
    except Exception as exc:
        result={'error':str(exc)}
        posthoc={}
        print(row['name']+': '+str(exc),flush=True)
    results.append(dict(sample=row,result=result,posthoc_expected_form=posthoc))
    results_path.write_text(json.dumps(results,indent=2,ensure_ascii=False),encoding='utf-8')
