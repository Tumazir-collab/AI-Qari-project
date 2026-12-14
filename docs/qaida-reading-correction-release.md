# Qaida reading correction

Delivered locally and applied to the hosted catalog on 6 September 2026 (Asia/Karachi).

## Problem and fix

The focused screen took the first recognized letter as the label for a whole group and used that letter's color for every glyph. Reference playback sent the printed connected group directly to speech synthesis, which treated it as a word. The server catalog contained the same unsuitable assessment target.

- Takhtis 2 and 3 now expand the complete letter sequence into names. Audio separates names with Arabic commas; assessment references use the same names with spaces. The Muqattaat short names for ح, ه, ط, ي and ر omit the final hamza.
- Focused cards reuse the original cell renderer, semantic colors and helper glyphs, with regular-weight NotoNaskhArabic. Complete labels wrap when necessary. Later unlabeled words no longer inherit only their first letter's name; existing curated labels remain available.
- Preview and focused playback share the reading policy. Existing vowel/word exercises retain their assessment references, verified by catalog parity tests.
- Reopened lesson recovery includes the current expected reference. Historical recordings retain their original reference snapshots and are still available in history. No old result or mastery was regraded or reset.

The letter-by-letter teaching rule was checked against eQuranSchool's [joined-letter lesson](https://www.equranschool.com/noorani-qaida-lesson-in-english/noorani-qaida-lesson-2) and [Muqattaat lesson](https://www.equranschool.com/noorani-qaida-lesson-in-english/noorani-qaida-lesson-3). This is not a verification of every printed word, diacritic, or the synthesized voice's elongation timing.

## Database deployment

[Incremental migration](../supabase/migrations/20260905194844_correct_qaida_reading_references.sql) was applied to project `gfqzpfcxjkvfubaauzvx` through its session pooler using TLS. Its identity/display checks passed; 113 references changed and the Takhti 3 description was corrected. All 922 IDs and printed values, plus learning history counts, were unchanged. The migration ledger entry and committed Alif Laam Meem reference were independently reread afterward.

[Sanitized evidence](evidence/reading-reference-deployment.json) records the migration digest and live checks. The deployment helper takes its credential only through `QARI_DATABASE_URL`; no credential is stored in the repository. Do not rerun earlier combined SQL. The new migration is the standalone fallback for other environments; apply it transactionally after reviewing its catalog checks. No Edge Function deployment is required because both existing functions accept the corrected references.

## Validation and limits

- Flutter analysis: no issues. Flutter suite: 294 tests pass, including exact names for all 15 Muqattaat entries, catalog-reference parity, stale-target recovery, source rendering, and Hear example at 360/430dp with 1.0/1.4 text scaling.
- Local database: 137 assertions pass across five SQL suites. Hosted correction suite: 9 assertions pass; test account/learner/attempt rows and the temporary catalog mutation are rolled back.
- Both existing Edge Functions pass Deno type checks; both assessment-normalization tests pass.
- Live `synthesize-reference`: authenticated requests for Alif Laam Meem and Kaaf Haa Yaa Ayn Saad returned HTTP 200 and valid 24kHz WAV files (3.01 and 4.93 seconds). The temporary authentication account was removed; this check created no learner, assessment, or reward. Example files are in `build/reading-qa/` for listening review.
- The configured debug APK built successfully at `build/app/outputs/flutter-apk/app-debug.apk`. Existing Gradle/AGP/Kotlin future-compatibility warnings remain separate maintenance work.
- Card screenshots were inspected at narrow widths. Audio bytes and request text were verified; an expert listening review and a genuine microphone assessment against the corrected target remain manual checks. These results do not establish recitation accuracy or teacher-approved Tajweed.

Install the matching APK or restart/rebuild the app to load the corrected client labels and audio text. The backend correction is already deployed.
