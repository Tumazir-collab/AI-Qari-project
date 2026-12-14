"""Phoneme inference for Qaida letter names and lesson examples."""
from collections.abc import Mapping
import io
import itertools
import json
import math
from pathlib import Path
import re
import time
import wave

MODEL_ID = 'obadx/muaalem-model-v3_2'
MODEL_REVISION = '01a1ef9fbe40d144ef845101e89ff924aed3fef5'
POLICY_VERSION = 'takhti1-letter-names-v1'
# QPS uses repeated long vowels. Some letter names allow a final hamza.
ITEMS = [
    dict(id='takhti-1-alif-0', arabic='ا', label='Alif', targets=['ءَلِف']),
    dict(id='takhti-1-baa-0', arabic='ب', label='Baa', targets=['بَاا', 'بَااء']),
    dict(id='takhti-1-taa-0', arabic='ت', label='Taa', targets=['تَاا', 'تَااء']),
    dict(id='takhti-1-thaa-0', arabic='ث', label='Thaa', targets=['ثَاا', 'ثَااء']),
    dict(id='takhti-1-jeem-0', arabic='ج', label='Jeem', targets=['جِۦۦم']),
    dict(id='takhti-1-haa-0', arabic='ح', label='Haa', targets=['حَاا', 'حَااء']),
    dict(id='takhti-1-khaa-0', arabic='خ', label='Khaa', targets=['خَاا', 'خَااء']),
    dict(id='takhti-1-daal-0', arabic='د', label='Daal', targets=['دَاال']),
    dict(id='takhti-1-dhaal-0', arabic='ذ', label='Dhaal', targets=['ذَاال']),
    dict(id='takhti-1-raa-0', arabic='ر', label='Raa', targets=['رَاا', 'رَااء']),
]
ITEM_BY_ID = {item['id']: item for item in ITEMS}
LESSON_REFERENCES = {
    **json.loads(Path(__file__).with_name('takhti_1_10_references.json').read_text(encoding='utf-8')),
    **json.loads(Path(__file__).with_name('takhti_11_16_references.json').read_text(encoding='utf-8')),
}


def extended_lesson_targets(takhti, text, moshaf, phonetizer):
    # The phonetizer expects shadda before the vowel and Qur'anic wasl alifs.
    text = re.sub(r'([\u064b-\u0650])ّ', r'ّ\1', text)
    if takhti == 12:
        match = re.fullmatch(r'ا([َُِ])([بتثج])ّ([ًٌٍَُِ])ا?', text)
        if match:
            first, consonant, ending = match.groups()
            ending = {'ً': 'َن', 'ٍ': 'ِن', 'ٌ': 'ُن'}.get(ending, ending)
            return [f'ء{first}{consonant}{consonant}{ending}'], 'provisional'

    text = text.replace('اٰلْٰٔنَ', 'ءَآلْءَانَ')
    text = text.replace('ٰى', 'َىٰ').replace('اٰ', 'آ').replace('اْ', 'أْ').replace('ْٓ', 'ٓ')
    text = re.sub(r'آ(?=[ءئ])', 'آ', text).replace('آ', 'ءَا')
    text = re.sub(r'(?<=ِ)ى(?!ٰ)|ى(?=[َُِْ])', 'ي', text)
    text = re.sub(r'(?<!\S)([وفبكل][َِ])?اَ?(?=ل)', r'\1ٱ', text)
    text = re.sub(r'(?<!\S)ا(?=نْش)', 'ٱ', text)
    text = re.sub(r'(?<!\S)([وف][َ])?ا(?=[َُِ])',
                  lambda match: (match[1] or '') + ('إ' if text[match.end()] == 'ِ' else 'أ'), text)
    text = re.sub(r'(?<=ٱلْ)ا(?=[َُِ])',
                  lambda match: 'إ' if text[match.end()] == 'ِ' else 'أ', text)
    text = re.sub(r'(?<![َُِ])ٰ(?!$)', 'َا', text)
    text = text.replace('وْا', 'وْ')
    try:
        return [phonetizer(text, moshaf, remove_spaces=True).phonemes], 'provisional'
    except (ValueError, IndexError):
        return [], 'unreviewed'


def lesson_targets(takhti, reference, moshaf, phonetizer):
    """Provisional Qaida reading targets; unsupported spellings stay uncertain."""
    text = reference.translate(str.maketrans({'ی': 'ي', 'ک': 'ك', 'ہ': 'ه', 'ۡ': 'ْ'})).replace('ـ', '')
    if takhti >= 11:
        return extended_lesson_targets(takhti, text, moshaf, phonetizer)
    if takhti == 4:
        base = 'ء' if text[0] == 'ا' else text[0]
        return [base + text[1:]], 'provisional'
    if takhti == 5:
        base = 'ت' if text[0] == 'ة' else text[0]
        mark = {'ً': 'َ', 'ٍ': 'ِ', 'ٌ': 'ُ'}[text[1]]
        return [base + mark + 'ن'], 'provisional'
    text = text.replace('اٰ', 'آ').replace('ٰ', 'َا').replace('ٖ', 'ِي').replace('ٗ', 'ُو')
    text = text.replace('وْا', 'وْ')
    text = re.sub(r'^اَ', 'أَ', text)
    text = re.sub(r'^اِ', 'إِ', text)
    text = re.sub(r'^اُ', 'أُ', text)
    try:
        return [''.join(phonetizer(word, moshaf, remove_spaces=True).phonemes for word in text.split())], 'provisional'
    except (ValueError, IndexError):
        return [], 'unreviewed'


def read_wav(data):
    import numpy as np
    try:
        with wave.open(io.BytesIO(data)) as wav:
            rate = wav.getframerate()
            if (wav.getnchannels(), wav.getsampwidth(), rate, wav.getcomptype()) != (1, 2, 16000, 'NONE'):
                raise ValueError('Record mono 16-bit PCM WAV at 16000 Hz.')
            frames = wav.getnframes()
            if not rate // 4 <= frames <= rate * 20:
                raise ValueError('Record between 0.25 and 20 seconds.')
            pcm = wav.readframes(frames)
            if len(pcm) != frames * 2:
                raise ValueError('The recording is incomplete. Record again.')
    except (wave.Error, EOFError) as exc:
        raise ValueError('The recording is not a readable PCM WAV.') from exc
    samples = np.frombuffer(pcm, dtype='<i2').astype(np.float32) / 32768
    rms = float(np.sqrt(np.mean(samples ** 2)))
    db = 20 * math.log10(max(rms, 1e-10))
    clipping = float(np.mean(np.abs(samples) >= 0.999))
    if db < -45:
        raise ValueError('The recording is too quiet. Move closer and record again.')
    if clipping > 0.03:
        raise ValueError('The recording is distorted. Move farther away and record again.')
    return samples, dict(duration_seconds=len(samples) / 16000,
                         rms_db=round(db, 2), clipped_fraction=round(clipping, 5))


def edit_operations(expected, observed):
    """Levenshtein traceback: preserve substitutions, insertions and omissions."""
    n, m = len(expected), len(observed)
    costs = [[0] * (m + 1) for _ in range(n + 1)]
    for i in range(n + 1): costs[i][0] = i
    for j in range(m + 1): costs[0][j] = j
    for i in range(1, n + 1):
        for j in range(1, m + 1):
            costs[i][j] = min(costs[i-1][j] + 1, costs[i][j-1] + 1,
                              costs[i-1][j-1] + (expected[i-1] != observed[j-1]))
    i, j = n, m
    edits = []
    while i or j:
        if i and j and costs[i][j] == costs[i-1][j-1] + (expected[i-1] != observed[j-1]):
            if expected[i-1] != observed[j-1]:
                edits.append(dict(kind='substitution', expected=expected[i-1], observed=observed[j-1]))
            i -= 1; j -= 1
        elif i and costs[i][j] == costs[i-1][j] + 1:
            edits.append(dict(kind='omission', expected=expected[i-1], observed=''))
            i -= 1
        else:
            edits.append(dict(kind='insertion', expected='', observed=observed[j-1]))
            j -= 1
    return list(reversed(edits))


def judge(item, observed, token_confidences):
    target = min(item['targets'], key=lambda t: len(edit_operations(t, observed)))
    edits = edit_operations(target, observed)
    mean = sum(token_confidences) / max(1, len(token_confidences))
    minimum = min(token_confidences, default=0)
    # These posterior thresholds need calibration on labelled child recordings.
    if not observed or mean < 0.65 or minimum < 0.20:
        verdict, message = 'uncertain', 'I could not judge the sounds clearly. Please record again.'
    elif not edits:
        verdict, message = 'match', f'The recognized sounds match {item["label"]}.'
    else:
        verdict = 'different'
        message = f'The recognized sounds differ from {item["label"]}. Say the complete letter name and try again.'
        if any(e['kind'] == 'omission' and e['expected'] in 'اۦۥ' for e in edits):
            message = 'The model heard a shorter or missing long vowel. Repeat the full letter name clearly.'
    return dict(verdict=verdict, feedback=message, expected_phonemes=target,
                observed_phonemes=observed, differences=edits,
                model_evidence=dict(mean_token_posterior=round(mean, 4),
                                    minimum_token_posterior=round(minimum, 4)),
                mastery_eligible=False)


class BaselineTargets(Mapping):
    """Resolve only the bundled targets requested during this worker's lifetime."""

    def __init__(self, moshaf, phonetizer):
        self._moshaf = moshaf
        self._phonetizer = phonetizer
        self._resolved = dict(ITEM_BY_ID)

    def __iter__(self):
        return iter(LESSON_REFERENCES)

    def __len__(self):
        return len(LESSON_REFERENCES)

    def __getitem__(self, item_id):
        if item_id not in self._resolved:
            record = LESSON_REFERENCES[item_id]
            targets, status = lesson_targets(record['takhti'], record['text'], self._moshaf, self._phonetizer)
            self._resolved[item_id] = dict(id=item_id, label=record['text'], targets=targets, target_status=status)
        return self._resolved[item_id]


class Evaluator:
    def __init__(self):
        import torch
        from huggingface_hub import snapshot_download
        from quran_muaalem import Muaalem
        from quran_transcript import MoshafAttributes, quran_phonetizer
        self.torch = torch
        self.device = 'cuda' if torch.cuda.is_available() else 'cpu'
        try:
            folder = snapshot_download(MODEL_ID, revision=MODEL_REVISION, local_files_only=True)
        except FileNotFoundError:
            folder = None
        if folder is None or not (Path(folder) / 'model.safetensors').is_file():
            folder = snapshot_download(MODEL_ID, revision=MODEL_REVISION,
                                       allow_patterns=['*.json', '*.safetensors'], max_workers=1)
        self.engine = Muaalem(folder, device=self.device,
                              dtype=torch.bfloat16 if self.device == 'cuda' else torch.float32)
        self.engine.model.eval()
        moshaf = MoshafAttributes(rewaya='hafs', madd_monfasel_len=4,
                                 madd_mottasel_len=4, madd_mottasel_waqf=4,
                                 madd_aared_len=2)
        self.moshaf = moshaf
        self.phonetizer = quran_phonetizer
        self.lesson_items = BaselineTargets(moshaf, quran_phonetizer)

    def _decode(self, samples, quality):
        engine, torch = self.engine, self.torch
        with torch.inference_mode():
            inputs = engine.processor([samples], sampling_rate=16000, return_tensors='pt')
            inputs = {k: v.to(engine.device, dtype=engine.dtype) for k, v in inputs.items()}
            logits = engine.model(**inputs, return_dict=False)[0]['phonemes'][0].float()
            probs = logits.softmax(-1).cpu()
        ids = probs.argmax(-1).tolist()
        vocabulary = engine.multi_level_tokenizer.id_to_vocab['phonemes']
        tokens = []
        for token_id, frames in itertools.groupby(enumerate(ids), key=lambda pair: pair[1]):
            indexes = [index for index, _ in frames]
            if token_id == 0: continue
            symbol = vocabulary[token_id]
            if symbol.startswith('['): continue
            probability = max(float(probs[index, token_id]) for index in indexes)
            tokens.append(dict(symbol=symbol, posterior=round(probability, 4),
                emission_start_seconds=round(indexes[0] / len(ids) * quality['duration_seconds'], 3),
                emission_end_seconds=round((indexes[-1] + 1) / len(ids) * quality['duration_seconds'], 3)))
        return ''.join(t['symbol'] for t in tokens), tokens

    def catalog_target(self, item_id, record):
        baseline = LESSON_REFERENCES.get(item_id)
        if baseline and baseline['text'] == record['reference_text']:
            return self.lesson_items[item_id]
        targets, status = lesson_targets(record['takhti_number'], record['reference_text'], self.moshaf, self.phonetizer)
        return dict(id=item_id, label=record['reference_text'], targets=targets, target_status=status)

    def assess(self, item_id, data, target=None):
        samples, quality = read_wav(data)
        started = time.monotonic()
        observed, tokens = self._decode(samples, quality)
        item = target or self.lesson_items[item_id]
        if item['targets']:
            result = judge(item, observed, [t['posterior'] for t in tokens])
        else:
            result = dict(verdict='uncertain',
                          feedback='This exercise needs a reviewed pronunciation target. The model heard the recording but cannot compare it reliably.',
                          expected_phonemes='', observed_phonemes=observed,
                          differences=[], mastery_eligible=False)
        policy = POLICY_VERSION if item_id in ITEM_BY_ID else (
            'takhti11-16-review-targets-v1' if LESSON_REFERENCES.get(item_id, {}).get('takhti', 0) >= 11
            else 'takhti1-10-review-targets-v1'
        )
        return dict(result, item_id=item_id, label=item['label'], tokens=tokens,
                    target_status=item.get('target_status', 'provisional'),
                    audio_quality=quality, model=MODEL_ID, model_revision=MODEL_REVISION,
                    policy_version=policy,
                    inference_seconds=round(time.monotonic()-started, 3),
                    timing_status='CTC emission evidence only; harakat duration is not certified')
