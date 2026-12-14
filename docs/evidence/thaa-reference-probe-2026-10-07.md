# Takhti 1 fourth-item model diagnostic

Tested unchanged hosted Muaalem and Zipformer on identical mono, PCM16, 16 kHz recordings, using `takhti-1-thaa-0`. No production lesson rows, recognition targets, scoring thresholds or bundled assets were changed. Hosted assessment requests save ephemeral diagnostic attempts.

| Sample | Muaalem output | Verdict | Zipformer output | Verdict |
| --- | --- | --- | --- | --- |
| Bundled thaa.wav | َاااه | uncertain | empty | uncertain |
| Online, Apprendre l'arabe facilement | سَع | different | فَ | different |
| Online, Arabic learning memo (Sakura) | سَاا | different | سَ | different |
| Bundled seen.wav, negative control | قُۦۦۦںُۦۦۦۦم | uncertain | ءِۦۦجِ | different |
| Bundled saad.wav, negative control | قَااااااد | different | empty | uncertain |

The Sakura sample differs from Muaalem's expected `ثَاا` only at the initial consonant: ث → س. Its mean token posterior was 0.7981; the initial س posterior was 0.3978. These are uncalibrated model evidence, not pronunciation accuracy. The bundled Thaa clip was within the accepted audio quality bounds (2.474 seconds, -29.86 dB RMS, no clipping), but the model omitted the initial consonant.

This reproduces a decoding problem with source-labelled Thaa recordings, rather than proving a scoring-only problem. Neither downloaded voice was independently certified by a qualified Qaida teacher. The negative controls also decode poorly, suggesting isolated alphabet names are a broader model limitation. Letter-name controls differ in vowels and endings too; they do not establish discrimination of minimal ثا / سا / صا pairs.

Recommendation: do not make س or ص accepted variants of ث. Do not lower a global confidence threshold: the Sakura Muaalem result already passes the current confidence guard, and still has a consonant substitution. Validate teacher-labelled minimal pairs across speakers before changing a Thaa-specific policy. If ambiguity handling is added, report uncertain/retry rather than granting a match; that would require an explicitly scoped implementation and regression validation.

Sources and downloadable clips are retained for local diagnostic use only, without adding them to app assets:

- https://apprendre-larabe-facilement.com/problematiques-communes-dans-la-lecture-et-lecriture/alphabet-arabe/
- https://apprendre-larabe-facilement.com/wp-content/uploads/2022/06/Tha.mp3
- https://alarabiyah.sakura.ne.jp/arabic/pronunciation/alphabet/alphabets-04thaa/
- https://alarabiyah.sakura.ne.jp/wp/wp-content/uploads/04-thaa_m.mp3

Wikimedia downloads failed with connection resets; the Arabic Online School download closed without response. Two other sources downloaded successfully. Raw source URLs, audio quality, model revisions, tokens and paired results are in `output/thaa-reference-probe/results.json`. Reproduce with `python tool/probe_thaa_references.py` (requires existing private proxy credentials and ffmpeg). Completed samples are reused; fresh tests require a new output directory or explicit removal of prior results.
