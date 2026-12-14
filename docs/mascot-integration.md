# Tumazir Mini Flutter integration

Character artwork, startup and practice expressions updated 20 November 2026.

Home now uses the existing encouraging clip as a welcoming wave. The shared
vector courtyard arch omits the hanging lamp. The Takhti journey now places one companion behind the current stage’s
foreground bush and numbered sign; all other bushes are static. The guide
follows the current Takhti without changing lesson actions or scroll spacing. Compact landscape uses a smaller guide; existing reduced-motion and
offscreen playback rules apply. Plan omits the duplicate Adjust routine action
and retains its expandable routine editor.

The historical 11 October journey refinement replaced its idle clip with the original
Butterfly visitor scene: a ten-second loop with an approaching gold/coral
butterfly, coordinated pupil/head tracking, a small right-hand wave, and a return
to an attentive waiting pose. The beginning and end include quiet waiting time.
The butterfly and guide share one Lottie timeline and the existing visibility,
route, app-lifecycle and reduced-motion rules. It is decorative and silent.
The 13 October bush-peek scene supersedes this adjacent butterfly placement;
the butterfly asset remains available. The original six feedback moods retain
their state mappings and gain a runtime-controlled speaking-mouth layer.

Tumazir Mini is the approved original miniature presentation of Qaria Tumazir.
The emerald-hijab character is decorative. Lesson overview and focused practice
now use supplied character speech; other surfaces remain silent. Existing female
example recordings use the persisted `qari_guide_green` ID. The original six feedback moods
are idle, happy, excited, celebration, sad and encouraging. Sad depicts mild
concern, without tears or punitive anger; there is no separate angry asset.

## Shared rendering and placement

`lib/shared/widgets/misc/qari_mascot.dart` owns the native Lottie player, portrait
crop, matching poster fallback and motion lifecycle. It is used by lesson guide
greetings, lower checklist guidance,
parent Home, focused pronunciation and My streak. Shared authentication and
Practice landing headers, guide chooser, existing success dialog, daily lesson
completion and Takhti completion use the same character where relevant.
Each relevant visible surface has one guide. The checklist banner contains only
lesson context; its lower guide also appears on compact and large-text layouts,
with flexible height so the guidance can grow. The ten dormant Takhti overview
header mascots are removed. Redundant success stars/trophy icons and unused
completion spacers are removed.
The learner-profile guide chooser uses the same static 64px portrait, preserving
its existing selection label, border and action. Preparation guide-choice chips
omit their duplicate avatar while retaining selection behavior.

Focused practice owns one mascot with a shared `GlobalKey`. It remains at the
top left beside the instruction in every state; no duplicate appears below the
reading panel. Model comparison and local review render the English empty-phoneme
message “No clear sounds recognized” with ordinary body typography and inherited
direction. Actual phonemes retain 26sp RTL Noto Naskh Arabic.

The streak banner now uses native mint/teal composition instead of the former
night-garden image. Native reading targets, feedback, controls, saved counts and
dates remain visible and authoritative. Decorative placements ignore pointer input and accessibility semantics. Lesson
placements expose the character itself as a labeled replay action when available;
required state information remains native text.

## State mapping

| Context | Reaction |
| --- | --- |
| Preparation initially/incompletely checked | Idle; checking an item remains idle until all items are checked |
| Every preparation item checked | Happy |
| Any checklist item unchecked | Mild sad concern |
| New pronunciation result eligible for mastery | Excited; clears consecutive misses |
| First/second consecutive new model `combined_verdict=different` result | Encouraging |
| Third or later consecutive confirmed model miss | Mild sad concern |
| Uncertain/demo returned result | Idle; clears consecutive misses |
| Cold start | A single greeting wave while initialization runs |
| Recording, playing an example or replaying the learner's voice | Listening |
| Finishing a recording, submitting it or awaiting a model review | Thinking |
| Ready to record or awaiting input in review mode | Idle |
| Submission/service failure before a valid returned result | Idle |
| Historical recovered result | Happy if eligible for mastery, otherwise idle; visible guide keeps looping without incrementing misses or replaying reward notices |
| My streak with practice today | Celebration |
| My streak with a positive current streak and no practice today | Happy |
| My streak otherwise | Encouraging |
| Existing success/daily lesson/Takhti completion | Celebration |

`PracticeMascotFeedback` in
`lib/features/lessons/widgets/practice_mascot_feedback.dart` counts only unique
returned result IDs. Its miss count is presentation state, independent of the
existing attempt limits and assessment/reward rules. Uncertain and demo results
are not confirmed pronunciation misses. In focused practice, a local
`assessmentReturned` flag preserves a valid result reaction if a later rewards
refresh fails. Readiness/Continue gating, progression and rewards retain their
existing conditions. The lesson voice extension below supersedes the original
silent-only scope. No scoring, gamification or hosted-service change is included.

## Motion and runtime assets

The six feedback clips are 512 × 512 transparent, 90 frames at 30 fps, lasting
three seconds. The journey-only Butterfly visitor uses 300 frames at 30 fps,
lasting ten seconds. Its still/poster pose is frame 120, at 40% of the timeline.
The splash uses the one-second greeting with one-shot playback. A slower startup
holds its last pose, and reduced motion skips the greeting delay. Listening and
thinking use the same visible-only playback as idle blinking and head movement.
Ordinary rebuilds, checks and unchecks within the same mood preserve its phase.
Only a changed mood or explicit `replayKey` starts a fresh reaction.
Reduced-motion/static rendering uses the authored expression at 40% of each
clip: frame 36 for feedback and frame 120 for the journey scene.
Playback pauses when the app is backgrounded, its route is covered, TickerMode
is disabled or retained scroll content is outside its viewport.

My streak has a passive full-page `onTap` that advances the explicit replay key.
Interactive children keep their existing recognizers, and saved reward data is
unchanged. Its `replayOnReturn` restarts playback on page/tab activation through
TickerMode and current-route state (and after app reactivation). Viewport
visibility is separate: scrolling away only pauses, and scrolling back resumes
the retained phase. `AutomaticKeepAliveClientMixin` keeps the mascot state when
its list item leaves the viewport. The decorative player itself ignores taps.

The approved production dependency is `lottie` 3.6.1; `archive` and `posix` are
transitive lockfile additions. `pubspec.yaml` explicitly bundles eight JSON files
under `assets/animations/tumazir_mini/` and the matching transparent PNG expression posters
under `posters/`. Posters preserve the selected expression during loading or
decode failure. Editable `.rawr`, SVG, authoring JSON and preview/export tooling
are outside the runtime bundle. See the asset [README](../assets/animations/tumazir_mini/README.md)
for original-source regeneration and the Glaxnimate tooling limitation.

`tool/create_butterfly_visitor.py` authors only the journey scene from the same
original vector rig, preserving the six existing Glaxnimate exports. Its editable
source is `source/butterfly.authoring.json`; it has no new native `.rawr` export.
`flutter test tool/render_butterfly_visitor_test.dart` regenerates its transparent
poster and verifies 151 native-rendered timeline samples for motion and unclipped
edges. `tool/render_butterfly_preview.py` makes its GIF and timeline from those
renders. They are review artifacts and are excluded from the runtime bundle.

The butterfly refinement passed 61 targeted mascot, interaction, courtyard and
lesson-navigation tests with two expected development-only skips. Flutter
analysis reported no issues. Four native sample-data renders cover Home and
Learn at 390 and 1000 dp, and 151 timeline samples verify the visitor arrives and
leaves, the artwork stays within its transparent canvas, and the poster matches
the shared static pose. Evidence and the animated preview are under
`.impeccable/review/butterfly-visitor/`. No physical-device performance check or
new APK build was performed for this refinement.

## Earlier mascot validation and limits

The current [design review](../.impeccable/review/mascot-motion-refinement/design-review.md)
is awaiting reconciliation after the English fallback and obsolete playback
documentation fixes. Twelve native Flutter sample-data captures cover `parent`,
`preparation`, `lesson`, `practice`, `stars` and `completion` at 390 and 1000
logical-pixel widths. Checklist, match, repeated-miss, uncertain and unavailable
action captures are in `.impeccable/review/mascot-motion-refinement/`.

Core `test/qari_mascot_test.dart` covers native decoding, visible loops, phase
retention, deliberate replay, six asset seams, reduced-motion pose and
disabled-ticker and scroll pauses; source guards also pause backgrounded apps
and covered routes. Animation-enabled fake-clock checks verify
looping and retained phase. `test/mascot_interaction_test.dart` covers actual-page
streak page taps, cached-page returns and scroll resumption,
including unchanged saved star counts. Static layout tests supply reduced motion
through Flutter's test harness. In the app, the parent can enable **Reduce motion**
in **Settings → On this device**. Checklist and focused-practice
UI tests cover the displayed reactions, and three focused typography tests pass
for English fallback and actual Arabic phonemes. These local tests and
captures do not measure physical Android frame rate/GPU cost, OS insets or live
microphone/assessment accuracy. No web detector ran for this native review.
Dark theme, every live family state, hardware gestures and every individual
route are not certified by these fixtures.

The full Flutter suite passed 453 tests with three expected skips, including the
three English-fallback/Arabic-phoneme typography regressions. All 61 targeted
checks after the final recovered-result playback adjustment passed, and Flutter
analysis reported no issues. The reviewer scored both material fixes resolved.
The verified release is `output/apk/AI-QARI-Tumazir-Mini-looping-arm64-v8013.apk`.
It uses base build number 6013 (the split-ABI offset adds 2000 for ARM64). Version,
v2 signature, ZIP alignment/integrity and all twelve runtime mascot files were
verified in [the current APK record](evidence/mascot-motion-apk-verification.json).
The historical record below refers to the earlier artifact. No physical-device
installation or live assessment test was run.

## Historical integration validation, v8012

The earlier [integration review](../.impeccable/review/mascot-integration/design-review.md)
recorded SHIP for its supplied fixture scope. That integration's full Flutter
suite passed 447 tests with three
expected skips. After the last static guide-choice substitution, focused
settings, practice, checklist and mascot tests passed again; Flutter analysis
reported no issues. The ARM64 release is
`output/apk/AI-QARI-Tumazir-Mini-arm64-v8012.apk`, verified as package
`com.example.ai_qari_project`, version code 8012. Its v2 signature, ZIP alignment,
ZIP integrity and all twelve bundled mascot JSON/poster files were checked.
No authoring sources or `.env` file are bundled. Exact package/hash evidence is
in [the APK verification record](evidence/mascot-integration-apk-verification.json).
Flutter's split-ABI offset adds 2000 for ARM64, so that historical build uses
base build number 6012. It predates the current looping/placement refinement.

## Milestone confetti and grounded header stage

Newly saved session completion creates a CompletionCelebration event for the Takhti or daily milestone. MilestoneConfetti consumes it once, so route rebuilds and reused launches cannot replay. Historical launches default to no event; reopening a saved completed lesson has no current queue item and does not generate a fresh event. Only the larger Takhti burst plays when the final lesson also completes that Takhti. The effect ends in 1.8 or 1.4 seconds, ignores input and semantics, skips under reduced motion and ends when hidden/backgrounded. The existing completion mascot and per-letter feedback are retained.

Shared introduction headers use the original assets/icons/mascot-courtyard.svg and CourtyardMascotScene to align the full-body guide with the terrace. Plan now includes the same guide. The stage is static, while the existing mascot playback rules continue to apply. Existing narrow/large-text simplification is preserved. No production dependency, backend, reward or curriculum change is required.

Local validation covers one-shot replay prevention, reduced motion, interruption, usable Continue/footer controls, actual completion screens and phone/tablet sample-data captures. These widget renders do not measure physical Android frame rate, OS insets or live microphone assessment.

## Checklist and weekday interaction stability, 10 October 2026

Checklist label editors now own their text controllers until the dialog widget is unmounted, including the closing animation. Closing a dialog no longer disposes a controller that its TextField still uses. Checklist rows initialize their animation controllers during initState even in editable mode; disposing an unplayed row no longer creates a ticker against a deactivated context. Save validation, failed-save text retention and retry remain, and late callbacks after dismissal are ignored safely.

Weekly day/date/status feedback uses a native snackbar instead of a tap-triggered tooltip portal in the scrolling calendar. This avoids the reported overlay assertion path, retains the date/status message, supports semantic activation and leaves rewards unchanged. Regression coverage includes Back, Cancel, parent-page return, save failure/retry, dismissal during a pending save and all seven weekday taps. The independent cold-start tooltip test did not reproduce the screenshot's overlay assertion; the failing tooltip portal path was removed rather than claiming an independently reproduced framework cause.

## Current lesson speech and bush-peek extension

`LessonVoiceController` serializes playback, cancels pending asset loads and deduplicates result/instruction events. `LessonVoiceSession` retains consumed-event state; its internal mute flag remains available for injected test sessions, with no user-facing mute control. `LessonVoiceHost` stops speech and clears the last replayable line on route coverage/departure or app backgrounding. Overview automatically greets each child once per app run after lesson data becomes available. The child ID is deduplicated in the shared in-memory voice session across lessons and route returns; another child gets their own greeting, and a fresh app run resets this state. Focused instruction remains session-scoped. Recovered results do not generate speech.

Six supplied clips are bundled under `assets/audio/lesson_guide/`, with internal transcript metadata and 40 ms amplitude envelopes in `catalog.json`. `voiceForResult` selects `success` for every new mastery-eligible word match, including revision and final-word results. `success.mp3` is a derived copy ending at 2.95 seconds after “Subhan’Allah! Beautiful reading.”; the source is untouched and the old `successNext.mp3` runtime file is removed. Confirmed model `different` results with attempts remaining use retryKind/retryShort for the first two misses and tricky from the third. Uncertain/demo results and exhausted-attempt non-match feedback remain silent. Development review does not announce result feedback.

Mood changes retain the Lottie builder and its previous composition until the replacement asset loads. The animation controller still resets for a new reaction, but the drawing does not disappear while loading. The repeated-miss fixture verifies the guide remains beside the top instruction.

No captions or separate mute/replay buttons are displayed. `QariMascot` wraps the character in a labeled semantic button/InkWell only when the current page retains a replayable line and the scope permits replay. Tap, keyboard and screen-reader activation replay that line. Focused replay is disabled while recording, a recording press is active or the page is busy. Microphone capture, Hear example and learner-recording replay await `stopBeforeAudio`; a platform stop failure blocks the new audio operation. Mouth scale follows the amplitude envelope at playback position, closes in silence/on stop and is disabled under reduced motion. This is not phoneme lip synchronization. Other mascot surfaces have no character speech scope.

Focused practice keeps one guide at the top left beside the instruction, including returned-result states. `ModelComparisonCards` presents one compact card: target Word once, Muaalem and Zipformer recognized strings, and short semantic status icons. Unavailable results use generic text. Raw feedback/recommendation prose, model error details, processing times and decision-rule explanations are omitted. Skeletons retain visible contrast while loading messages are semantic-only. Flutter splash uses `ClipOval`; web startup uses `border-radius:50%`. The already-round native logo asset was inspected and left unchanged.

`JourneyBushNode` uses layered shrub foliage, leaves, flowers and a numbered state sign. Only the current stage has `QariMascotMood.peek` behind it: 240 frames at 30 fps, with a hidden pause, rise, two waves and hide. Static/reduced-motion playback uses the visible frame 96 pose. `_FoliageLineClipper` cuts the character at 80% node height within opaque foliage, preventing it from appearing beneath the bush. Other bushes remain static. Node semantics, labels and existing lesson actions remain authoritative.

Regenerate audio/catalog data with `python tool/prepare_lesson_voices.py`: it copies five sources unchanged and derives the trimmed success copy, then computes envelopes. Run `python tool/create_mascot_speech_and_peek.py` after the main mascot generator or any export replacing the six runtime mood files to restore speech layers and author `peek.json`/`source/peek.authoring.json`. Run `flutter test --no-pub tool/render_lesson_voice_journey_test.dart` to regenerate the peek poster and journey fixtures. Peek has editable Lottie source, not a new Glaxnimate `.rawr` export.

Current refinement evidence is under `.impeccable/review/lesson-refinements/`, with updated journey fixtures under `.impeccable/review/lesson-voices-journey/`. Across 61 sampled frames, pixels at and below y=96 in the 120 dp node remain unchanged. [The voice audit](lesson-voice-audit.md) records technical checks across all ten sources and local ASR, including the success trim boundary. Full human listening approval and physical-device verification remain pending; automated checks do not certify pronunciation quality, device timing, microphone isolation or hardware performance. Historical APK/test results above do not certify this refinement. No backend, reward, curriculum or token-system change is included.
