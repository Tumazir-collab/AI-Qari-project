# Audio and interface refinement, 5 October 2026

The refinement preserves the approved courtyard identity, Arabic text and colour
groups, parent/child roles, authentication, ten-Takhti boundary, lesson progression,
and the distinction between review feedback, assessed results and rewards.

## Findings implemented

- Progress used fixed 145 dp statistics, which collapsed into a long column on
  320 dp phones. Its values now share one compact panel with two responsive
  columns on phones, three on wide screens, and one at very large text scales.
  Embedded progress omits its duplicate heading while keeping the app-bar context.
- Practice repeated the chapter label even when one Takhti was already selected.
  Filtered results now omit that repeated label. Wide layouts use two or three
  columns; large text uses one. Empty collections have a clear explanation and
  the existing lesson action instead of floating text and a disconnected button.
- Home/secondary headers spent excessive vertical space on scenery. The existing
  illustrations remain, with shorter scene/guide heights and consistent spacing.
  Preparation uses one direct introduction rather than repeated readiness questions.
- Large-text Learn cards omitted their chapter context; the subtitle now remains
  visible as the card grows naturally with text.
- Scrolling Progress exposed ExpansionTiles sharing PageStorage with the scroll
  offset. Every expandable section/result now has a distinct stable key, preventing
  a saved double offset from being read as a bool expansion state.

No new decorative assets, production dependencies, database tables or hosted
model changes were introduced. No scores, teacher certification, or new features
were inferred from the supplied recordings.

## Recordings

The four new files supply 33 Takhti 7 clips and 48 Takhti 10 clips. Takhti 7's
three vowel readings stay together for each printed cell. There are 421 bundled
reference clips overall, covering Takhtis 1-5, 7 and 10. See
[mapping and import details](recorded-reference-audio.md).

## Verification and limits

Targeted Flutter tests pass with the hosted review/comparison flags, including
audio asset coverage, parent navigation, normal/review playback, 320/360/430/800 dp
history, keyboard handling and 1x/2x text layouts. Flutter analysis is clean.

Native Android screenshots were captured from an isolated, read-only emulator
session using explicitly fictional preview data. Phone (360x800 and 720x360 dp), phone at
1.3x text, tablet portrait (900x1100 dp), and tablet landscape (1000x600 dp) cover
Home, Learn, preparation, Progress, Plan, focused practice and empty/populated
Practice collections. Initial and confirmation passes are stored under
`.impeccable/review/2026-10-05-native-first` and `2026-10-05-native`.
No Flutter errors or RenderFlex overflows appeared in the confirmation logs.
Phone-landscape native captures cover Learn and preparation; Progress landscape
was captured at the tablet size and its narrow-phone layout was tested separately.

These are emulator and automated-test results, not physical-device microphone
validation, pronunciation-accuracy certification or usability testing with children.

The ARM64 review APK is
`output/apk/AI-QARI-audio-ui-refined-arm64-2026-10-05.apk`, version code 2004.
Its signature matches the preceding release, 16 KiB alignment passes, all 421
audio files match the workspace assets byte-for-byte, and private Modal
credentials and the preview harness are absent. The preview build was moved into
`build/ui-preview` to avoid leaving sample data in the normal debug delivery path.
The isolated emulator was shut down after verification.
