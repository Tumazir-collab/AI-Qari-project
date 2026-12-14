"""Optional local Quran-Lab v3 comparison. No reference conditions inference.

ONNX contract and phonetic vocabulary: Quran-Lab/zipformer_p-arabic-v3.
Kaldi feature extraction/cache stepping follows icefall's streaming CTC export.
Weights and LICENSE stay in the ignored local model cache; access must already
be granted by Hugging Face. This never accepts gated-model conditions.
"""
import itertools
from pathlib import Path
import time

from evaluator import edit_operations, read_wav

MODEL_ID = 'Quran-Lab/zipformer_p-arabic-v3'
MODEL_REVISION = '3da514fc833b22c902ee466a7710cf399896f2f0'
MODEL_FILE = 'zipformer_p_arabic_v3.onnx'
LOCAL_CACHE = Path(__file__).resolve().parent.parent.parent / 'build/pronunciation-model-cache/zipformer-v3-3da514fc'


def unavailable(message, status='unavailable'):
    return dict(status=status, error=message, model=MODEL_ID,
                model_revision=MODEL_REVISION, experimental=True,
                mastery_eligible=False)


def tokenize_target(text, vocabulary):
    """Lossless longest-unit split. Never strip harakat or collapse madd."""
    units = sorted((v for v in vocabulary if not v.startswith('<')), key=len, reverse=True)
    result = []
    while text:
        unit = next((u for u in units if text.startswith(u)), None)
        if unit is None:
            return None
        result.append(unit)
        text = text[len(unit):]
    return result


def compare_sounds(item, observed, vocabulary):
    targets = [t for t in item['targets'] if tokenize_target(t, vocabulary) is not None]
    target = min(targets, key=lambda t: len(edit_operations(t, observed))) if targets else ''
    differences = edit_operations(target, observed) if target else []
    if not targets or not observed:
        verdict = 'uncertain'
        feedback = ('This target is not supported by the Zipformer vocabulary.' if not targets
                    else 'Zipformer did not recognize clear sounds. Please record again.')
    else:
        verdict = 'different' if differences else 'match'
        feedback = ('The recognized sounds differ from the reading target.' if differences
                    else 'The recognized sounds match the reading target.')
    return dict(verdict=verdict, feedback=feedback, expected_phonemes=target,
                observed_phonemes=observed, differences=differences,
                target_status=item.get('target_status', 'provisional'),
                confidence_status='Not calibrated for Qaida or children; experimental sound comparison only.',
                mastery_eligible=False)


def decode_ctc(log_probs, id_to_token, duration):
    import numpy as np
    ids = log_probs.argmax(-1).tolist()
    blank = next(i for i, t in id_to_token.items() if t == '<blank>')
    tokens = []
    for _, group in itertools.groupby(enumerate(ids), key=lambda pair: pair[1]):
        frames = list(group)
        token_id = frames[0][1]
        if token_id == blank:
            continue
        unit = id_to_token[token_id]
        positions = [i for i, _ in frames]
        # Use the publisher's peak-frame margin.
        probs = np.exp(log_probs[positions])
        peak = probs[probs[:, token_id].argmax()]
        best_two = np.sort(peak)[-2:]
        tokens.append(dict(symbol=unit, posterior=round(float(probs[:, token_id].mean()), 4),
                           margin_peak=round(float(best_two[-1] - best_two[-2]), 4),
                           emission_start_seconds=round(min(positions[0] * .04, duration), 3),
                           emission_end_seconds=round(min((positions[-1] + 1) * .04, duration), 3)))
    return ''.join(t['symbol'] for t in tokens), tokens


class Zipformer:
    device = 'cpu'

    def __init__(self, items):
        import kaldi_native_fbank as knf
        import onnxruntime as ort
        from huggingface_hub import snapshot_download
        self.knf = knf
        self.items = items
        folder = LOCAL_CACHE
        if not all((folder / f).is_file() for f in (MODEL_FILE, 'tokens.txt', 'LICENSE')):
            folder = Path(snapshot_download(MODEL_ID, revision=MODEL_REVISION,
                          allow_patterns=[MODEL_FILE, 'tokens.txt', 'LICENSE']))
        self.id_to_token = {}
        for line in (folder / 'tokens.txt').read_text(encoding='utf-8').splitlines():
            symbol, token_id = line.rsplit(' ', 1)
            self.id_to_token[int(token_id)] = symbol
        if self.id_to_token.get(250) != '<blank>' or set(self.id_to_token) != set(range(251)):
            raise ValueError('Unsupported Zipformer token table.')
        options = ort.SessionOptions()
        options.intra_op_num_threads = 4
        options.inter_op_num_threads = 1
        self.session = ort.InferenceSession(str(folder / MODEL_FILE), options,
                                           providers=['CPUExecutionProvider'])
        meta = self.session.get_modelmeta().custom_metadata_map
        if meta.get('model_type') != 'zipformer2':
            raise ValueError('Unsupported Zipformer ONNX contract.')
        self.segment, self.step = int(meta['T']), int(meta['decode_chunk_len'])
        self.inputs = self.session.get_inputs()
        self.output_names = ['log_probs'] + ['new_' + i.name for i in self.inputs if i.name != 'x']
        self.vocabulary = list(self.id_to_token.values())

    def _decode(self, samples, duration):
        import numpy as np
        opts = self.knf.FbankOptions()
        opts.frame_opts.samp_freq = 16000
        opts.frame_opts.dither = 0
        opts.frame_opts.snip_edges = False
        opts.frame_opts.window_type = 'povey'
        opts.mel_opts.num_bins = 80
        opts.mel_opts.high_freq = -400
        fbank = self.knf.OnlineFbank(opts)
        # Flush lookahead before padding the final chunk.
        fbank.accept_waveform(16000, np.concatenate([samples, np.zeros(4800, dtype=np.float32)]).tolist())
        fbank.input_finished()
        features = np.stack([fbank.get_frame(i) for i in range(fbank.num_frames_ready)])
        state = {}
        for info in self.inputs:
            if info.name == 'x':
                continue
            shape = [1 if d == 'N' else d for d in info.shape]
            if not all(isinstance(d, int) for d in shape):
                raise ValueError('Unsupported Zipformer cache shape.')
            state[info.name] = np.zeros(shape, dtype=np.int64 if info.type == 'tensor(int64)' else np.float32)
        chunks = []
        # CTC token collapse spans chunk boundaries.
        for start in range(0, int(np.ceil(duration * 100)), self.step):
            chunk = features[start:start + self.segment]
            if len(chunk) < self.segment:
                chunk = np.pad(chunk, ((0, self.segment - len(chunk)), (0, 0)), constant_values=np.log(1e-10))
            outputs = self.session.run(self.output_names, dict(state, x=chunk[None].astype(np.float32)))
            chunks.append(outputs[0][0])
            state = dict(zip(state, outputs[1:]))
        return decode_ctc(np.concatenate(chunks), self.id_to_token, duration)

    def assess(self, item_id, audio, target=None):
        samples, quality = read_wav(audio)
        started = time.monotonic()
        observed, tokens = self._decode(samples, quality['duration_seconds'])
        item = target or self.items[item_id]
        return dict(compare_sounds(item, observed, self.vocabulary),
                    status='ok', model=MODEL_ID, model_revision=MODEL_REVISION,
                    experimental=True, item_id=item_id, tokens=tokens,
                    audio_quality=quality, device=self.device,
                    inference_seconds=round(time.monotonic() - started, 3),
                    timing_status='CTC emission evidence only; harakat duration is not certified')


def load_comparison(engine):
    """Startup failures leave the baseline available; never log credentials."""
    try:
        return Zipformer(engine.lesson_items), None
    except Exception as exc:
        name = type(exc).__name__
        return None, unavailable(f'Zipformer could not load ({name}). Check its runtime, cached files, and authorized Hugging Face access.')
