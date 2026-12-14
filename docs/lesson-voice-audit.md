# Lesson character voice audit, 13 October 2026

Source: `D:\Study\Tumazir-fyp\chatacter voices`. Originals are unchanged.

## Verification limits

All ten files decode fully with FFmpeg: MP3, mono, 44.1 kHz. Measured sample peaks range from -5.8 to -1.0 dBFS; none reaches digital clipping. Durations are 2.35–4.83 seconds. This does not establish freedom from distortion, noise, truncated syllables, or subjective clarity.

Local cached faster-whisper base transcribed all clips; base.en independently checked the greeting and farewell. Transcripts below are automated evidence, not certified listening transcripts. **No human listening audition or physical Android audio/lip-timing test has been completed.** The six integrated candidates are review assets, not a claim that their audible clarity has been approved. In particular, confirm the greeting's word after “alaikum” before release.

## Clip decisions

| Source filename begins | Duration | Automated content evidence | Integration decision |
|---|---:|---|---|
| Assalamu alaikum, dear! | 4.52 s | “Assalamualaikum, Geer” / “Assalamu alaikum gear”; rest matches the greeting | Bundled as `greeting`; once per child per app run after lesson data becomes available. “Dear” remains uncertain; catalog wording is not a verified listening transcript or a displayed caption. |
| ay! Masha'Allah! Perfect pronunciation | 4.83 s | “Masha'Allah! Perfect pronunciation! You earned a star!” | Excluded. A match does not establish perfection or a new star. |
| Hmm, thats a tricky one! | 4.52 s | “Hmm, that's a tricky one. Give it your best this time.” | `tricky`; third or later confirmed non-match only when another attempt is allowed. |
| Listen carefully | 4.60 s | “Listen carefully, then hold the mic to repeat after me.” | `instruction`; first focused lesson visit per session, after historical recovery; omitted for accessible-navigation mode and revision/model review. Arabic reference still uses Hear. |
| Oops! Let's listen again, you can do it! | 3.97 s | “Oops! Let's listen again. You can do it!” | `retryKind`; first confirmed non-match while retries remain. |
| Oops! Let's listen again.. | 2.35 s | “Oops, let's listen again.” | `retryShort`; second confirmed non-match while retries remain. |
| see you tomorrow. Allah Hafiz! | 3.08 s | Both models: “Our time is up for today. See you tomorrow.” | Excluded. Filename does not match recognized content; the app does not impose this time-up condition. |
| Try again, almost there! | 2.51 s | “Try again, almost there!” | Excluded. No supported closeness measurement. |
| Uh-oh, I didn't hear you! | 4.05 s | “Uh oh, I didn't hear you. Press the mic when you're ready.” | Excluded. Unusable speech is not necessarily silence, and press-only wording conflicts with hold-to-record. |
| Wow, Subhan'Allah! Beautiful reading | 4.83 s | “Subhanallah, beautiful reading. Let's move to the next one.” | `success`; bundled copy trimmed to 2.95 s after “Subhan’Allah! Beautiful reading.” Every new eligible word match, including revision and final word. No automatic navigation; original source untouched. |

Every new assessment result is considered once by result ID. Every new mastery-eligible word match uses the shortened success clip, including revision and final-word matches. Uncertain/demo results, service failures and exhausted-attempt non-match feedback have no suitable recording and remain silent. Recovered historical results never autoplay; duplicate callbacks never replay a result. There are no captions or separate mute/replay buttons. The character itself is the tap, keyboard and screen-reader replay action for the last line on the same page while not recording/busy. Route departure or backgrounding clears replay memory. Returning to lesson overview stays quiet after that child has been greeted in the current app run. Another child gets their own greeting; a fresh app run allows all children to be greeted again. Internal mute remains for injected test sessions, without a user-facing control.

## Success trim

`tool/prepare_lesson_voices.py` derives `success.mp3` at 2.95 seconds, in the pause after “Beautiful reading.” Local ASR placed the end of “reading” at 2.58 seconds and the start of “Let’s” at 3.22 seconds. The export applies a 150 ms fade from 2.80 seconds and rebuilds its amplitude envelope from the derived file. The original source remains untouched. The former `successNext.mp3` runtime copy is removed. These timestamps support the edit boundary, but do not replace human listening for a clean word ending or artifact-free fade.

## Replacement recording scripts

Keep the same voice, calm pace and clean recording level. Record each as a separate file without music. User-supplied replacements are pending; no synthesized replacements were generated. General success already uses the trimmed supplied clip above; its script below remains an optional replacement, not an unvoiced moment.

| Moment | Exact script |
|---|---|
| General success | Masha’Allah! Well done! |
| Retry | Good effort! Let’s practise that again. |
| Missing or unusable recording | I couldn’t check that recording. Let’s try again. |
| Uncertain assessment | I’m not sure about that one. Let’s try again together. |
| Attempt limit | Good effort. Let’s ask a parent or Qari for help. |
| Daily completion | Well done for practising today. Allah Hafiz! |

If the greeting audition confirms an unclear word, re-record: **Assalamu alaikum! Ready for today’s lesson? Let’s begin!**

## Reproduction and implementation

- `python tool/prepare_lesson_voices.py` copies five selected MP3s and derives the trimmed success copy under stable names, then computes 40 ms RMS envelopes. Source files are never edited. Catalog entries retain `listening_verified: false`.
- `python tool/create_mascot_speech_and_peek.py` adds named speaking-mouth layers to the existing runtime and authoring JSON files and builds `peek.json`. Run it after the original mascot generator if regenerating all character art. No raster image generation or new dependency is needed.
- `flutter test --no-pub tool/render_lesson_voice_journey_test.dart` renders the visible peek poster and layout/timeline evidence. On a fresh checkout the committed poster is already bundled.
- Mouth animation follows reported playback position, not elapsed wall time. Silence envelopes close the mouth; cancellation, completion and failure stop it. Reduced motion preserves a still expression.
- Reference playback and microphone start wait for character speech to stop. A failed native stop blocks capture rather than recording over speech. Asset/platform failures preserve native learning state and controls; no captions or mute buttons are shown.
- Journey uses the refined layered SVG shrub, leaves and flowers with a native numbered sign. Current-guide motion is clipped at 80% of node height inside opaque foliage. Other nodes are static. Across 61 sampled frames, pixels at and below y=96 remain unchanged for a 120 dp node. Locking, completion and navigation remain authoritative.

## Remaining acceptance

Audition all ten originals and the six bundled copies on headphones and an Android speaker. Confirm greeting diction, no cut-off syllables, consistent perceived volume, polite pacing, two distinct waves, audible starts/stops matching mouth movement, immediate interruption before microphone capture, character tap/keyboard/screen-reader replay, clearing replay memory on route changes/backgrounding and greeting suppression on route return, greeting for another child and reset on a fresh app run. Check the shortened success clip separately for a complete final syllable and a clean fade. Automated fixtures are not physical-device acceptance. Do not describe the outstanding replacement moments as voiced until replacement recordings are supplied and verified.

## Historical initial delivery evidence, before the current refinement

- Flutter analysis: no issues. Affected regression suite: 153 passed, two existing skips. Dedicated render fixture also passed, covering phone portrait, landscape, tablet and 2× text, visible mouth variants and fully hidden animation endpoints.
- Independent fixture review found no remaining visual change request after the stale Journey documentation was corrected; physical Android acceptance remains pending.
- Local ARM64 review APK: `output/apk/AI-QARI-voices-journey-arm64-v8018-2026-10-13.apk`. Signature v2, ZIP integrity/alignment and version 8018 verified. All 16 runtime mascot files and seven voice files (six MP3s plus catalog) match their workspace bytes. No authoring sources or `.env` file are packaged.
- Machine-readable package evidence: [APK verification](evidence/lesson-voices-journey-apk-verification.json). Flutter logs and rendered fixtures: `.impeccable/review/lesson-voices-journey/`.

## Current refinement evidence and limits

Current fixtures are under `.impeccable/review/lesson-refinements/`, with updated journey fixtures under `.impeccable/review/lesson-voices-journey/`. The guide remains top left beside the instruction in every focused state. One compact model card shows Word once, then Muaalem/Zipformer recognized strings and short status icons. Generic unavailable text replaces raw model errors; raw feedback/recommendations, processing times and decision rules are omitted. Skeleton contrast is visible and loading copy is semantic-only. Flutter/web startup emblems use circular clipping; the already-round native logo asset is unchanged.

The earlier test counts and APK above describe the first delivery. The current refinement passed the full Flutter suite: **494 tests, three skips**, with no analyzer issues. Both refinement rendering tests passed, including the 61-frame foliage-leak regression. The shortened success recording decodes as 2.95 seconds; an independent local ASR pass reads “SubhanAllah, beautiful reading.”

The fixture reviewer requested a correction for a blank guide during mood changes. The Lottie builder now retains its previous composition while the new mood loads instead of being replaced by an asset key; the repeated-miss recapture visibly retains the guide. The reviewer scored this correction resolved. This is fixture-scoped review, not hardware acceptance.

Current ARM64 APK: `output/apk/AI-QARI-lesson-refinements-arm64-v8019-2026-10-13.apk`. Version 8019, signature v2, ZIP integrity/alignment, all 16 mascot runtime files and seven voice files were verified; voice/mascot bytes match the workspace and no unexpected guide audio is bundled. See [current package verification](evidence/lesson-refinements-apk-verification.json). Original v8018 APK and evidence remain intact.

Full human speech audition and physical-device acceptance remain pending. Automated ASR, decode checks and rendered fixture pixels cannot certify audible clarity, physical-device synchronization or microphone isolation.

## Greeting frequency follow-up, 13 October 2026

Automatic overview greetings are now deduplicated by child ID in the shared in-memory voice session for each app run. Returning to a route, opening another lesson and switching back to an already-greeted child remain quiet; a different child and a fresh app run are eligible. Character-tap replay remains available for the current page visit.

Validation: 67 focused voice/lesson tests passed; Flutter analysis and diff checks passed. ARM64 release v8020 is at output/apk/AI-QARI-child-greeting-arm64-v8020-2026-10-13.apk. Signature, alignment, version and all seven voice asset bytes were verified. See [package verification](evidence/child-greeting-apk-verification.json). Physical-device testing remains pending. Earlier APK evidence is historical.
