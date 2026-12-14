# Supplied reference recordings

The app bundles 1,099 mono 24 kHz FLAC reference clips. Flutter plays them
offline. The matching WAV files are kept for authoring and console uploads.
Two clips from the split Takhti 13 exercise are retained for lessons pinned to
the older catalog. The current catalog has 1,099 exercises, including the
combined Takhti 13 phrase and Takhti 11's `ضَبْحًا`, which have no matching clip.

| Takhti | Clips | Source recordings |
| --- | ---: | --- |
| 1 | 30 | Existing Takhti One clips, unchanged |
| 2 | 127 | `t 2 part 1.m4a.mp4`, `t2 p2.m4a.mp4`, `t2 p3.m4a.mp4` |
| 3 | 15 | `takhti 3.m4a.mp4` |
| 4 | 84 | `T4 P1.m4a.mp4`, `T4 P2.m4a.mp4` |
| 5 | 84 | `T5.mp3` |
| 6 | 54 | `t6 p1.m4a.mp4`, `t6p2.m4a.mp4` |
| 7 | 99 | `t7 part1.m4a.mp4`, `T7 Part 2.m4a.mp4` |
| 8 | 140 | `T8P1.mp3`, `T8P2.mp3` |
| 9 | 101 | `T9 p1.m4a.mp4`, `T9 P2.m4a.mp4` |
| 10 | 48 | `T10.mp3` |
| 11 | 147 | `T11.mp3` |
| 12 | 69 | `T12 Final.mp3` |
| 13 | 56 | `T13.mp3` |
| 14 | 24 | `T14.mp3` |
| 15 | 10 | `TK15.mp3` |
| 16 | 11 | `T16.mp3` |

The original files remain in `D:\Study\Tumazir-fyp`. Clip
order follows the canonical catalog's page/row/RTL-cell order. Takhti 7 now has
99 separate vowel items instead of 33 stacked-vowel groups. Each new item has
one base letter, one original standing-vowel mark, a distinct ID and its own clip.

## December archive import

`All Audios.zip` replaces the references for Takhtis 5 and 10, supplies both
parts of Takhti 8, and adds recordings for Takhtis 11–16. IDs and ordering for
Takhtis 1–10 are preserved. The
[archive map](evidence/takhti-archive-audio-map.json) gives the source file, time
range, and both output hashes for each imported clip.

Takhti 11 keeps `ضَبْحًا` as an exercise with no reference clip. The archive
reads `وَانْحَرْ` after `فَانْصَبْ`, which resolves the repeated `فَانْصَبْ` in
the supplied transcription. Phrase boundaries follow the continuous
readings, including the last phrase in Takhti 16. Alignment was checked with
recording timings and local speech recognition. Teacher review of the readings
and pronunciation scoring is pending.

```powershell
$env:QARI_AUDIO_CATALOG = 'build/reference-audio-catalog.json'
flutter test --no-pub tool/export_reference_audio_catalog_test.dart
python tool/import_takhti_archive.py 'D:\Study\Tumazir-fyp\All Audios.zip'
python tool/audit_reference_audio.py
```

For hosted use, coordinate the learner app update, pronunciation worker, and
database migration. The previous app version rejects a 16-takhti manifest.
The migration preserves pinned releases on existing sessions and attempts.

## Earlier recording boundary checks

Takhti 2 parts 1 and 2 have 35 and 50 utterances. Part 3 has two pauses inside
words; a 0.8-second silence threshold keeps those words intact, yielding 42 clips.
Other files use `silencedetect=noise=-35dB:d=0.5` plus short edge padding.

Takhti 3 reads the second `حٰمٓ` and `عٓسٓقٓ` continuously. They are separated at
118.000 seconds. Local unconstrained phoneme decoding of each resulting excerpt
supported the boundary: the first ends with Meem; the second starts with Ayn.
The model was used only to inspect the boundary, not to certify pronunciation.

Takhti 4 part 1 spans all 42 page-one items and the first 15 page-two items,
ending at `صُ`. Part 2 starts at `سَ` and supplies the remaining 27 items across
pages two and three. Takhti 5's two files are parts of one app page: 45 items
through `نٌ`, followed by 39 items starting with `لًا`.

The recordings are assigned by supplied part labels and canonical reading order;
diagnostic samples checked the part transitions and special cuts. They are not
an independent teacher certification of every recorded pronunciation.

Takhti 6 parts match the app's two pages, with 30 and 24 readings. The new
Takhti 7 files contain 45 and 54 separate sounds: part 1 ends at `ثٗ`, and part 2
starts at `جٰ`. The app's pages contain 54 and 45 items, so the recording boundary
falls within page one. Each row now shows the three individually selectable
vowels for one base letter, such as `بٰ`, `بٖ`, `بٗ`.

Takhti 9 has 52 readings in part 1 through `تُرٰبًا`, followed by 49 readings in
part 2 starting at `حِسَابًا`. These are mapped across the existing five app pages.
The new Takhti 6, 7 and 9 sources need `silencedetect=noise=-28dB:d=0.5` because
their background level exceeds the old -35 dB threshold. The importer checks
each source count before exporting individual clips with short edge padding.
Takhti 10 retains its 30 and 18 readings. The new mapping is in
[the Takhti 6, 7, 9 and 10 manifest](evidence/takhti6-7-9-10-audio-map.json).

The [mapping manifest](evidence/takhti2-5-audio-map.json) contains each clip's
canonical item ID, display text, original filename, source time range, asset path,
source hash, and clip hash. `tool/import_takhti_recordings.py` validates all source
counts before exporting, so a changed source cannot silently shift the mapping.

## Playback

In ordinary Learn previews, tapping a cell with a speaker icon plays its
recording. Development review opens the selected word's practice screen. The
Hear example action in lessons and model review plays the bundled recording
when the current pronunciation reference matches it.

## Reproduce the earlier imports

From the repository root in PowerShell, with FFmpeg/FFprobe installed:

```powershell
$env:QARI_AUDIO_CATALOG = 'build/reference-audio-catalog.json'
flutter test --no-pub tool/export_reference_audio_catalog_test.dart
$env:PYTHONUTF8 = '1'
python tool/import_takhti_recordings.py
python tool/import_takhti_recordings.py --takhti 6 7 9 10 --output-map docs/evidence/takhti6-7-9-10-audio-map.json
```

## Takhti 7 rollout

The active catalog has 782 items after the split. Deploy the updated
`services/pronunciation/takhti_1_10_references.json` with the Modal worker and apply
`supabase/migrations/20261016151038_separate_takhti_seven_vowels.sql` before using
the new client for hosted lessons. The migration checks the 33 original groups,
preserves recording/result snapshots and completed-session history, and carries
uncleared skips to the individual vowels. Active Takhti 7 queues restart their
grouped sounds as individual targets; old grouped passes do not grant new vowel
mastery. A running assessment, unexpected catalog, or invalid active queue aborts
the transaction. Completed Takhti history and later learner placement remain intact.
The approved migration and worker/secret rollout completed on 16 October 2026.
The live database has 99 Takhti 7 items and 782 catalog items. Existing counts
were preserved: 116 attempts, 106 results, 15 sessions, 23 progress records,
zero Takhti completions and seven reward events. Live rollback validation and
post-commit verification passed; the stored migration matches the local source
with Windows line endings normalized. See [migration evidence](evidence/takhti7-catalog-deployment-2026-10-16.json).

The complete [coverage audit](evidence/reference-audio-coverage-2026-10-16.json)
checks every item against its file and Flutter bundle. Takhtis 1-7, 9 and 10
have all 642 recordings. Takhti 8 is missing all 140 recordings: Part 1 has 84
items and Part 2 has 56. No other Takhti is missing a recording.

Post-deployment verification also identified three pre-existing Takhti 2 database
reading-reference differences, including two garbled references. This migration
left the entire non-Takhti-7 catalog unchanged. The exact IDs and values are
recorded in the migration evidence for a separate correction.

Validate the migration without a hosted database:

```powershell
npm install --prefix build/takhti7-sql-test --no-save --package-lock=false @electric-sql/pglite
node --test tool/verify_takhti_seven_migration.mjs
```

The audio audit checks all 642 files for format, silence, clipping and duplicates,
and verifies 612 imported clip hashes. Counts and mapping checks do not certify
every spoken word or physical-device playback. Original source recordings remain
unchanged; replaced grouped clips are backed up under `build/reference-audio-grouped-backup/`.

## Verified delivery, 4 October 2026

The hosted review build at
`output/apk/AI-QARI-takhti1-5-audio-hosted-arm64-2026-10-04.apk` contains all 340
reference clips, each verified byte-for-byte against the workspace asset. Version
code 2003 upgrades the preceding 2002 build, with the same signing certificate.
APK signature and 16 KiB alignment checks passed, and no private Modal credentials
were found in native libraries or Flutter assets.

All 67 selected Flutter tests passed with hosted review/comparison flags enabled.
Four ordinary-mode preview checks also passed; Flutter analysis reported no
issues. All 310 new clip hashes and eight original source hashes were verified.
New clips range from 0.642 to 11.648 seconds; the quietest RMS level is -31.7 dB.
The original recordings are unchanged.

## Verified client build, 16 October 2026

`output/apk/AI-QARI-takhti-audio-openrouter-arm64-v10028-2026-10-16.apk`
contains all 642 WAV clips, verified byte-for-byte against the current assets.
Version code 10028 upgrades 10027 with the same signing certificate. ARM64,
v2 signature, ZIP integrity and 16 KiB alignment passed. The private OpenRouter
key and `.env` files are absent. Physical-phone installation/playback was not
performed. See [APK evidence](evidence/takhti-audio-openrouter-apk-2026-10-16.json).

The hosted Bii sample verified the API/inference path and noise advice, but its
Muaalem output repeated the long vowel four times against a provisional two-token
target. That phonetic length discrepancy is recorded in the hosted evidence;
the request success does not establish pronunciation accuracy or a learner pass.
