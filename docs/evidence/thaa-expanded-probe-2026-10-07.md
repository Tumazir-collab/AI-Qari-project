# Expanded Thaa diagnostic, 7 October 2026

Downloaded and tested **10 additional source clips from eight publishers/channels**, including two YouTube excerpts. This is in addition to the two online recordings and bundled recordings in the first probe. Publisher count is not a verified distinct-speaker count. Six more inference runs tested both repetitions individually in three two-utterance sources. Duplicate Académie download URLs with identical SHA-256 hashes were excluded.

All 16 new paired requests completed successfully through the unchanged private hosted Muaalem and Zipformer endpoint. Both models received the same mono PCM16 16 kHz WAV on every request. No app assets, scoring policy, production lesson rows or model revisions were changed. Requests save ephemeral diagnostic attempts on the existing model service.

## Source panel and raw outputs

| Additional source clip | Source label / form | Muaalem decoded | Zipformer decoded |
| --- | --- | --- | --- |
| [Arabic OM, name](https://arabic-om.com/alphabet-in-arabic-28-letters/) | Letter name, twice | فَااءفَااء | فَفَ |
| [IslamCan](https://islamcan.com/learn-arabic/arabic-alphabets.shtml) | Tha letter name | فَاا | فَ |
| [Académie Langue Arabe](https://academielanguearabe.fr/blog-monde-arabe/langue/alphabet-arabe-audio/) | Letter name, twice | حَكسَااك | سَاا |
| [We Learn Arabic](https://welearnarabic.com/alphabet/thaa/) | Letter-name button | تَاا | فَ |
| [LibreTexts, ثا](https://human.libretexts.org/Bookshelves/Languages/Arabic/Arabic_Level_One/03:_Chapter_Three-_Greeting/3.03:_Letter_Thaa-) | Long aa | سَاا | فَ |
| [Arabic OM, demonstration](https://arabic-om.com/alphabet-in-arabic-28-letters/) | Pronunciation button; repeated, exact vowel length unverified | تَااثَاا | فَفَ |
| [LibreTexts, ثَ](https://human.libretexts.org/Bookshelves/Languages/Arabic/Arabic_Level_One/03:_Chapter_Three-_Greeting/3.03:_Letter_Thaa-) | Explicit short fatha | َ | empty |
| [Polly Lingual](https://pollylingu.al/ar/en/alphabet) | Thaa alphabet audio | سَ | سَ |
| [YouTube, Abdullah Al Badri](https://www.youtube.com/watch?v=2PD_dp8uc1Y) | Thaa mouth-position demonstration, provisional form | َاا | فَ |
| [YouTube, writing lesson](https://www.youtube.com/watch?v=dRN_NJ8EW44) | Caption-labelled Thaa name, provisional cut | تَه | هَاا |

None returned `match` against the deployed full-name target. Short-fatha and provisional demonstrations are supplementary consonant diagnostics, not full-name pass/fail references. Whole two-utterance files are not valid single-name grading examples; the separate cuts below address that confound. All references remain source-labelled, not independently teacher-certified. Thus these counts are not a pronunciation accuracy measurement or a false-rejection rate.

## Repetitions tested separately

Both speech regions in each file were identified using -35 dB silence detection with a 0.3-second pause, then cut with approximately 150 ms margins where available. These cuts were fixed from speech boundaries, not selected for favorable model output.

| Source utterance | Original interval (seconds) | Muaalem | Verdict | Zipformer | Verdict |
| --- | --- | --- | --- | --- | --- |
| Arabic OM name 1 | 0–0.91 | سَاا | uncertain | فَ | different |
| Arabic OM name 2 | 1.63–2.47 | فَا | uncertain | empty | uncertain |
| Arabic OM demonstration 1 | 0–0.89 | تَاا | uncertain | فَ | different |
| Arabic OM demonstration 2 | 1.81–2.821224 | تَا | uncertain | فَي | different |
| Académie 1 | 0.67–1.66 | سَا | uncertain | فَاا | different |
| Académie 2 | 2.69–3.75 | سَاا | different | empty | uncertain |

YouTube intervals: Abdullah Al Badri 0.27–1.04 seconds; writing lesson 8.13–8.98 seconds. Speech boundaries and visual ث lesson content support their selection, but they have not been manually certified by a teacher. Al Badri's downloaded automatic caption timings do not align with the 11.261-second media, so they were not used as timing authority. The writing lesson's English caption explicitly labels Thaa at that point. Source frames are saved as `badri-contact.png` and `writing-frame.png`.

Two further YouTube recordings were downloaded but excluded from the panel: a longer Thaa lesson without usable captions, and a writing-animation video whose short periodic audio activity did not establish a spoken letter-name reference. Their downloaded metadata remains available; neither is counted as a tested reference.

## Findings and recommendation

- The expanded panel reproduces unreliable initial-consonant decoding, with substitutions to س, ف or ت and omissions. Several recordings also show vowel-length or extra-token errors.
- Some outcomes change when repeated utterances are isolated. This shows input duration/context sensitivity; it does not identify the correct acoustic diagnosis by itself.
- Reducing the Muaalem confidence guard cannot fix a confidently decoded consonant substitution. Zipformer has no analogous calibrated confidence guard in this exact-comparison policy.
- These tests do not establish that every source pronounces ث correctly. Dialect, reference quality, short-utterance model limitations and preprocessing/context sensitivity remain possible contributors.
- **Do not add س or ص as accepted Thaa variants.** This panel has no independently labelled minimal ثا / سا / صا controls, so it cannot establish a safe acceptance threshold.
- Before changing leniency, obtain teacher-labelled isolated ثاء and matching ثا / سا / صا syllables from several speakers; include deliberately incorrect controls and real device recordings. Calibrate an uncertainty/retry policy separately from accepting a pronunciation as correct.

The earlier bundled Seen and Saad controls were not accepted as Thaa, but they differ in vowel/end sounds too and were also decoded poorly. That is insufficient evidence of minimal-pair discrimination. No additional live student recordings were sent in this run.

## Reproduction and evidence

- `tool/acquire_thaa_sources.py` discovers public site audio and retains page URLs, hashes and download outcomes. Polly's player maps to an S3 bucket; the TLS-valid path-style object URL was used without disabling certificate verification.
- `tool/evaluate_thaa_expanded.py` evaluates the fixed panel and stores complete model results. It reuses completed samples rather than silently rerunning them. Short-form offline comparisons do not condition model inference or modify deployed targets.
- `output/thaa-reference-probe/expanded/downloads.json`: source URLs, file hashes and durations.
- `output/thaa-reference-probe/expanded/paired-results.json`: 16 successful paired runs with raw tokens, confidence evidence, audio quality, pinned model revisions and intervals.
- `output/thaa-reference-probe/expanded/*-16k.wav`: playable exact model inputs, including every individual utterance cut.
- YouTube originals and metadata are retained locally. yt-dlp was installed only under `build/thaa-diagnostic-tools`, with no production dependency change. Initial translated-caption downloads were rate-limited; audio-only retry succeeded.

Validation: both diagnostic Python scripts compile; all 16 results have successful Zipformer status and both model outputs; 10 primary clips and six repetition cuts verified; no full-target matches; repository diff whitespace check passed. These recordings are retained for local diagnostic use, without redistributing them as app assets.
