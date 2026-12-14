"""Offline, consented-dataset pilot. Distances never change learner results."""
import argparse
import hashlib
import json
from pathlib import Path


def distance(left, right):
    """DTW over frozen phoneme-posterior frames; no acceptance threshold."""
    import numpy as np
    left, right = np.asarray(left), np.asarray(right)
    if left.ndim != 2 or right.ndim != 2 or not len(left) or not len(right) or left.shape[1] != right.shape[1]:
        raise ValueError('Incompatible frozen features.')
    if not np.isfinite(left).all() or not np.isfinite(right).all():
        raise ValueError('Non-finite frozen features.')
    prior = np.full(len(right)+1, np.inf); prior[0] = 0
    for frame in left:
        current = np.full(len(right)+1,np.inf)
        for j, other in enumerate(right,1):
            current[j] = float(np.abs(frame-other).mean()) + min(prior[j],current[j-1],prior[j-1])
        prior = current
    return float(prior[-1]/(len(left)+len(right)))


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('dataset',type=Path,help='Extracted, consented dataset containing manifest.json')
    parser.add_argument('--reference',required=True,help='Correct reference entry UUID from the manifest')
    parser.add_argument('--withdrawals',required=True,type=Path,help='Current withdrawal manifest; list of withdrawn speaker IDs')
    parser.add_argument('--output',required=True,type=Path)
    args=parser.parse_args()
    from evaluator import Evaluator, MODEL_ID, MODEL_REVISION, read_wav
    manifest=json.loads((args.dataset/'manifest.json').read_text(encoding='utf-8'))
    withdrawals=set(json.loads(args.withdrawals.read_text(encoding='utf-8'))['withdrawn_speaker_ids'])
    records=manifest['records']
    reference=next(r for r in records if r['entry_id']==args.reference)
    if reference['teacher_label']!='correct' or not reference.get('reference_matching') or reference['speaker_id'] in withdrawals:
        raise ValueError('Choose a correct, consented, non-withdrawn reference.')
    engine=Evaluator()
    def features(record):
        path=(args.dataset/record['audio_file']).resolve()
        if args.dataset.resolve() not in path.parents: raise ValueError('Invalid audio path.')
        data=path.read_bytes()
        if hashlib.sha256(data).hexdigest()!=record['sha256']: raise ValueError('Recording integrity check failed.')
        samples,_=read_wav(data)
        with engine.torch.inference_mode():
            inputs=engine.engine.processor([samples],sampling_rate=16000,return_tensors='pt')
            inputs={k:v.to(engine.engine.device,dtype=engine.engine.dtype) for k,v in inputs.items()}
            return engine.engine.model(**inputs,return_dict=False)[0]['phonemes'][0].float().softmax(-1).cpu().numpy()
    target=features(reference); evidence=[]
    for record in records:
        if (record['entry_id']==reference['entry_id'] or record['speaker_id']==reference['speaker_id']
                or record['speaker_id'] in withdrawals or record['target_version']!=reference['target_version']): continue
        evidence.append(dict(entry_id=record['entry_id'],speaker_id=record['speaker_id'],teacher_label=record['teacher_label'],
            distance=distance(target,features(record))))
    args.output.write_text(json.dumps(dict(schema_version=1,mode='shadow_only',model=MODEL_ID,model_revision=MODEL_REVISION,
        reference_id=reference['entry_id'],target_version=reference['target_version'],export_id=manifest['export_id'],
        learner_results_changed=False,acceptance_threshold=None,evidence=evidence),indent=2),encoding='utf-8')


if __name__=='__main__': main()
