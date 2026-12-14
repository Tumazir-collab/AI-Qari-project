# Tumazir Mini

Original AI.QARI study companion: a small, friendly interpretation of the current
Qaria Tumazir guide, with an emerald hijab, pale mint tunic, warm cheeks and a
little unlettered Qaida booklet. The artwork contains no copied character,
invented Arabic lettering, raster image, font, sound, Rive branding or network
dependency. The booklet stays attached to the left hand during reactions.

## Deliverables

- Six transparent vector Lottie files: `idle.json`, `happy.json`, `excited.json`,
  `celebration.json`, `sad.json`, `encouraging.json`.
- Six transparent matching expression PNGs under `posters/`, used while loading
  or if runtime animation decoding fails.
- Native editable Glaxnimate projects: `source/<state>.rawr`.
- Animated SVG exports and original authoring JSON under `source/`.
- `manifest.json`: names, durations, playback suggestions, and representative
  expression frames.
- Interactive local preview and rendered expression sheets under
  `output/tumazir-mini/`.
- `output/tumazir-mini/showcase.gif`: all six animated reactions together.
- Reproducible authoring script: `tool/create_tumazir_mascot.py`.
- Retained historical journey `butterfly.json` and matching poster: a butterfly visit with eye
  tracking, a tiny wave and a return to waiting. Its separate reproducible source
  is `tool/create_butterfly_visitor.py` and `source/butterfly.authoring.json`.

Canvas: 512 × 512. Frame rate: 30 fps. The six feedback clips are 90 frames /
3 seconds; the journey butterfly scene is 300 frames / 10 seconds.
The six mood clips and butterfly start visible and end in their matching resting pose.
The current journey `peek.json` instead starts and ends hidden behind a native bush.
The Flutter app loops the selected mood while visible, including idle blinking
and head movement. Ordinary rebuilds and same-mood checklist changes retain the
phase. A mood change or deliberate replay resets it; reduced-motion and static
placements show the authored expression at frame 36.
The butterfly scene's matching static expression is frame 120 (40% of its clip).

Regenerate only the butterfly scene, preserving the six exported reactions:

```sh
python tool/create_butterfly_visitor.py
flutter test --no-pub tool/render_butterfly_visitor_test.dart
python tool/render_butterfly_preview.py
```

This scene is authored as editable Lottie JSON and rendered by Flutter's native
player; it has no new Glaxnimate `.rawr` export. Native timeline/GIF evidence is
in `.impeccable/review/butterfly-visitor/`.

## Edit in Glaxnimate

Open any `source/<state>.rawr` file in Glaxnimate. Layers are named for the whole
character, head, scarf, eyes, eyebrows, mouth, arms, booklet and reward sparkles.
The shoulder and head pivots are explicit. Modify the timeline and export with
File → Export → Lottie Animation.

Generate assets again with Python 3:

```sh
python tool/create_tumazir_mascot.py --glaxnimate /path/to/glaxnimate
```

This rebuilds the original scripted rig and overwrites its generated files; it
does not preserve edits made in the native projects. Export edited `.rawr`
projects directly from Glaxnimate instead.

Without `--glaxnimate`, the script recreates the original Lottie JSON. With it,
the script imports that authored rig into native `.rawr` projects, exports the
runtime Lottie through Glaxnimate, and records the export diagnostics. Existing
SVG exports and preview images need to be rendered again after edits.

The full Linux/WSL render pipeline is `tool/export_tumazir_glaxnimate.sh`.
It downloads the pinned official exporter, extracts two Ubuntu runtime libraries
temporarily and writes the native source, Lottie, SVG and PNG frames. It needs
`curl`, `apt-get`, `dpkg-deb` and Python 3, but installs no system packages. Then
run `tool/render_tumazir_contact_sheet.py` and `tool/verify_tumazir_mascot.py`
with Python and Pillow to build the showcase and check all 540 native frames.

## Preview

```sh
python tool/serve_tumazir_preview.py
```

Open http://127.0.0.1:8793. The local server exposes only this preview, its
animation assets and two bundled app fonts. The preview uses a locally bundled
MIT-licensed Lottie Web 5.13.0 player; its license is in `output/tumazir-mini/vendor/`.

## Current app use

| State | Intended use |
| --- | --- |
| Idle | Ready/listening/submitting; uncertain/demo feedback or service failure |
| Happy | Fully checked preparation; recovered passing result; positive saved streak |
| Excited | A new pronunciation result eligible for mastery |
| Celebration | Existing success/completion surfaces; practice completed today |
| Sad | Mild concern after a checklist uncheck or third consecutive confirmed model miss |
| Encouraging | First two confirmed model misses; streak with neither practice today nor a positive current streak |
| Butterfly visitor | Retained historical journey scene, superseded by bush peek |
| Peek | Current Takhti guide behind a foreground bush/sign; eight-second hide/rise/two-waves/hide loop |

Only unique returned result IDs count toward pronunciation reactions. Confirmed
misses require a model result with `combined_verdict=different`; uncertain/demo
results reset that presentation streak. Recovered historical results retain
looping happy or idle guide motion without counting new misses or replaying
reward notices. Never use sadness for uncertain assessment,
network failures or missed study days. No angry asset is included; gentle concern
implements the user's tentative anger suggestion. The mascot does not change
scoring, attempt limits, lesson progression or reward rules. Supplied lesson-only
character speech is documented below; example pronunciation recordings stay intact.

## Flutter handoff

The approved live integration uses `lib/shared/widgets/misc/qari_mascot.dart`
and Flutter `lottie` 3.6.1 (`archive` and `posix` are transitive dependencies).
`pubspec.yaml` explicitly bundles eleven runtime JSON files and their posters;
`source/`, editable `.rawr` and SVG exports are excluded from the APK. Existing
Qaria Tumazir identity, recordings and the `qari_guide_green` ID remain intact.

The shared player loops the three-second current mood, preserving its phase
unless the mood or explicit `replayKey` changes. It pauses for application
backgrounding, covered routes, disabled TickerMode and offscreen retained scroll
content, and shows frame 36 when `MediaQuery.disableAnimations` is true or the
caller requests a static placement. My streak uses passive page taps for explicit
replay and `replayOnReturn` for page/tab activation; scrolling only pauses and
resumes its retained phase. `AutomaticKeepAliveClientMixin` preserves offscreen
list state. Interactive child gestures and reward data remain unchanged. The
player excludes decorative artwork semantics. On lesson pages the character
exposes a labeled replay action through tap, keyboard and screen reader while
a current-page line is available and recording/busy state permits replay.
Accessible native state information remains the outcome authority.

Use one guide per relevant visible surface: the preparation banner and guide
choice chips omit duplicates; the lower checklist guide adapts to compact and
large-text layouts; focused practice keeps one keyed mascot at the top left
beside its instruction in all states. Dormant overview header mascots, redundant success stars/trophy icons
and blank completion spacers are removed.

The original six mood files were round-tripped and rendered with Glaxnimate and
checked in Lottie Web before the lesson speech-layer extension. Earlier native
fixtures and action captures are in
`.impeccable/review/mascot-motion-refinement/`; motion checks use an
animation-enabled fake clock, while static/layout tests use OS reduced motion.
The current review is awaiting reconciliation after the English feedback and
playback documentation fixes. The earlier SHIP integration review and verified
v8012 release are historical evidence. Final v8013 verification remains separate,
with the intended record `docs/evidence/mascot-motion-apk-verification.json`.
Physical Android performance and live assessment accuracy have not been measured.
See `docs/mascot-integration.md` and
`.impeccable/review/mascot-motion-refinement/design-review.md` for current coverage
and limits.

## Tooling note

The official Glaxnimate 0.6.0 Windows portable exporter failed on this host even
with an empty test composition. Export and rendering used the official 0.6.0
Linux AppImage through the existing Ubuntu WSL environment instead. OpenGL
runtime libraries were extracted temporarily for that tool; no application
dependency or system package was installed. This is build tooling only: the
runtime files are standard Lottie JSON and have no WSL or Glaxnimate dependency.

## Lesson speech layers and current bush peek, 13 October 2026

The six mood assets now include a hidden `Speech mouth` layer controlled by the lesson audio playback-position amplitude envelope. Native `QariMascot` replaces the base mouth only while the envelope is active, closes it for silence/stops and disables speaking-mouth movement for reduced motion. Audio is supplied separately in `assets/audio/lesson_guide/`; the Lottie files contain no sound. Other mascot surfaces remain silent. See [recording audit](../../../docs/lesson-voice-audit.md) for the six selected clips and contexts intentionally left silent.

`peek.json` and its matching poster are the current journey scene: 512 × 512, 240 frames at 30 fps, eight seconds. The guide pauses hidden, rises, waves twice and hides behind the native foreground bush/sign in `JourneyBushNode`. Only the current Takhti has this guide; all other bushes stay static. Frame 96 is the visible reduced-motion/poster pose. Existing viewport, route and app-lifecycle motion rules apply. `source/peek.authoring.json` is editable Lottie source; no new `.rawr` is supplied for this scene.

The current rig uses an upper-left light on the scarf, hands, tunic, book and enamel scarf pin. During recording the guide leans in with her hand by her ear. While assessing, she lifts her book and glances upward. The splash greeting waves once in 30 frames. The other mood and journey clips retain their original durations. The editable Lottie sources for these renditions are the `source/*.authoring.json` files. The original native `.rawr` and SVG exports document the earlier rig.

Rebuild the current clips and render all eleven matching poster frames with Flutter:

```sh
python tool/create_tumazir_mascot.py
python tool/create_butterfly_visitor.py
python tool/create_mascot_speech_and_peek.py
flutter test --no-pub tool/render_mascot_posters_test.dart
```

`python tool/prepare_lesson_voices.py` copies five selected source MP3s and derives `success.mp3` with a 2.95-second trim after “Subhan’Allah! Beautiful reading.”, then rebuilds internal transcript metadata and 40 ms amplitude envelopes without changing originals. `successNext.mp3` is no longer a runtime asset. Every new eligible word match can use this shorter success line, including revision and final-word matches. Current refinement fixtures are under `.impeccable/review/lesson-refinements/`, with updated journey captures under `.impeccable/review/lesson-voices-journey/`. Technical decode/clipping checks and local ASR are not human listening approval. Human listening and physical-device audio/motion verification remain pending; earlier mascot APK results do not validate this extension.

Lesson speech has no captions or separate mute/replay buttons. The character replays the last line only while remaining on the same page and not recording/busy; route departure and backgrounding clear replay memory. The overview greets again on route return. Internal catalog transcripts are metadata, not displayed captions.

The native bush now uses layered foliage, leaves and flowers. A character clip at 80% node height stays inside opaque foliage to prevent downward leakage. Across 61 sampled frames of a 120 dp node, the region at and below y=96 remains pixel-identical. This is fixture evidence, not physical-device acceptance.
