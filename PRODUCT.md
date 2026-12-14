# AI.QARI product context

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users

Children aged 5–12 learn Noorani Qaida under parent supervision. Parents manage multiple learners, routines, and progress in the same signed-in account. Android phones are primary; tablet and web layouts also need to adapt.

## Product Purpose

Support a reliable home learning routine with authentic Qaida presentation, guided pronunciation practice, kind feedback, and parent oversight. The app is a supervised learning assistant, not a replacement for a qualified Qari.

## Capabilities and Constraints

The existing Flutter/Material app uses Riverpod and existing account, curriculum, recording, assessment, scheduling, and reward services. Curriculum ends at Takhti 10. Preserve Arabic text, order, harakat, colour groups, assessment eligibility, reward rules, and historical data during normal learning and presentation changes. Explicitly confirmed permanent learner deletion removes that learner's records and recordings; other learners and the parent account remain intact. Preview, revision, and development review must remain distinct from assessed lesson progression.

The approved courtyard redesign changes presentation and navigation without database schema changes. The 7 October request also introduces an authenticated, ownership-checked `delete-learner` Edge Function for permanent deletion, replacing soft hiding; it is deployed and verified with an approved isolated temporary-family test. Future destructive tests still require authorization; cleanup and concurrency limits are documented in `docs/learner-deletion.md`. Existing learning APIs and reward calculations remain authoritative. Retain bundled Roboto and Noto Naskh Arabic. English interface copy and a light theme are the first release defaults. Offline learning, new translations, push notification delivery, and additional gamification are outside this redesign.

## Operating Context

Fresh launch opens parent Home or first-family setup. Parents enter a selected learner's child space. Children return through a two-second parent hold gesture, with an accessible confirmation alternative. This prevents accidental switching and is not an authentication boundary. Mode, destination, and learner context remain stable during the running session.

## Product Principles

- A parent can select a learner and enter learning in two taps.
- Every child screen offers one clear next action.
- Completion, effort, and pronunciation results are distinct.
- Unavailable assessment and uncertain feedback are never presented as learner failure.
- Existing tasks remain reachable without changing their data semantics.

## Evidence and Authority

`Fyp-scope.md` remains the authority for product scope. The user-approved redesign plan in this conversation defines the new navigation and visual direction. Current screen implementations, models, and tests establish existing behaviour. Mockups use explicitly fictional sample names and values.

## Accessibility and Inclusion

Minimum 48 dp interaction targets, 56 dp primary child buttons, readable text scaling, RTL Arabic, semantic labels, native Back behaviour, keyboard support, and reduced motion. Real children and parents have not yet validated the new design.


## Current navigation and settings presentation

Parent navigation is Home, Plan, Progress, Explore, Settings. Settings groups account, learning defaults and learner management; the learner chooser appears only where Plan and Progress require learner context. Child navigation remains Learn, Practice, My stars with a compact protected return to the parent area. Sliders in Settings and Plan are replaced with explicit bounded values. The latest user request favours clear sections and concise controls over a single long account page.

Explore is a parent library reachable without choosing a learner. Each Quran ayah has one inline row for play, bookmark and continuous playback from that verse; it has no popup action menu or three-dot overflow. The reading footer places Continue on the left and Download on the right. Playback keeps the reader at its manually chosen position while audio advances. The full player supports replay and repeat, with reliable source restart for forty audited chapter intros; original audio files are unchanged and some publisher guidance remains inside those files. The illustrated hub, saved library, daily duas, focused adhkar, growing tasbih, Salah journey, prayer timeline and Qibla compass retain the approved parent-only courtyard library. The Prayer Times month view presents each date and its six calculated times in responsive vertical cards, with a today marker and a reduced-motion-aware jump to today. Games adds an offline 2D side-view runner and a 4×4 sliding picture puzzle with fifteen numbered tiles and one gap, without changing child tabs, Qaida assessment or rewards. Eligible Explore state remains locally available offline and synchronized through the existing cloud store; presentation and navigation do not change assessed Qaida learning or rewards.

Explore's current behavior, review scope and validation limits are documented in [the implementation handoff](docs/explore-implementation.md); v10039 evidence is under `.impeccable/review/explore-v10039/`. The v10042 hub uses cupped-hands Daily Duas art, a Kaaba-marked emerald-and-gold Qibla compass, and a pale Salah card with prayer-mat art; the Prayer Times mosque remains. In v10043, all 30 Daily Dua entries receive a relevant illustration in their list, detail and Saved views; decorative art carries no meaning outside the existing native title and text. The v10044 Explore extension added responsive prayer month cards and Games; v10045 replaces the game mechanics and art while retaining the same parent-only entry point. Current mechanics, visual evidence and validation limits are recorded in the handoff.

Parent account now lets the signed-in parent edit their name and save it from a pinned action. Email remains read-only, as requested. A successful save updates the existing Auth display-name metadata and the shared family dashboard; validation and retry states retain entered text. Settings groups and learner-management sections use the app's shared softly elevated cards.


The current brand uses an original calligraphic qaf emblem and bundled Merienda wordmark. Merienda is limited to the brand; Roboto interface text and Noto Naskh Arabic curriculum remain. Startup shows branded UI during actual initialization without an artificial delay. Assessment-error investigation is diagnostic only; no hosted service, schema or reward changes are included in the branding task.

## Modal-only learning feedback

Normal lessons use paired Muaalem and Zipformer feedback. The 13 October deployed OpenAI Decisions trial preserves immediate completion for supported exact matches and adds a separate sound-match estimate for usable non-matches. A score of 70% or higher passes and shows green; 50% to below 70% shows yellow; below 50% shows red. Service failures remain retryable. This estimate is not calibrated pronunciation accuracy. The trial preserves existing history, recording, attempt limits, rewards and review boundaries; backend deployment and read-only hosted checks passed. Android app version 8024 contains the score display. The earlier explicitly approved development reset remains a historical exception to normal history preservation. See [rollout details](docs/modal-assessment-migration.md). The 14 October scorer evaluates each usable recognizer separately in one Decisions request and uses the higher percentage. Both scores are retained server-side for inspection; the app keeps one Sound match row. The 14 October temporary acceptance rules assign 70% when isolated Takhti 1 Thaa is recognized as Seen, or when the complete phonetic strings differ only by the requested Yeh forms. The app omits the Makharij explanatory sentence, the two model-completion explanations and the female-recordings subtitle.

## Current guide and brand

Qaria Tumazir is the only available guide. Hear example uses the existing supplied female pronunciation recordings. Lesson character speech separately uses six supplied recordings, as described below; no synthesized character voice is introduced. Saved preferences for the earlier three guides resolve to Tumazir while retaining the existing database-compatible default ID. A future male guide requires separately supplied recordings. The visual palette replaces beige with light mint #EDF7F8, including current illustrations; girl learners and a female teacher replace male characters. The supplied circular qaf emblem is used without text in app icons and favicon, with AI.QARI text on the splash screen.

## Tumazir Mini companion, refined 10 October 2026

The approved mascot integration presents Qaria Tumazir as Tumazir Mini, an original miniature emerald-hijab character, in lesson greetings, lower preparation/checklist guidance, parent Home, focused pronunciation, My streak and existing completion/feedback surfaces. Shared authentication and Practice landing headers use the same companion. Each relevant visible surface uses one guide: the checklist banner and guide-choice chips omit duplicate avatars, focused practice keeps its single guide at the top left beside the instruction in all states, and dormant Takhti overview header mascots are removed. Completion layouts omit redundant celebration icons and empty spacers. The guide remains Qaria Tumazir with the existing female recording catalog and persisted `qari_guide_green` ID.

Reactions support existing learning state: completing the checklist produces a happy response and unchecking an item produces mild concern; a new eligible pronunciation match produces excitement. The first two consecutive confirmed model `different` results receive encouragement, and the third receives gentle concern. Uncertain/demo results and submission/service failures remain neutral; uncertainty is not learner failure. My streak uses saved practice/streak state, with no penalty expression for missed study days. The current mood loops while visible, including idle blinking and head movement. Ordinary rebuilds and checklist changes within the same mood preserve its phase; changing mood or deliberately replaying starts it again. My streak supports replay from passive page taps and returning to the page, while scrolling only pauses and resumes the retained phase. Reduced motion and static placements keep a still expression. The lower checklist guide adapts its height for compact screens and large text. The mascot is decorative, with accessible feedback retained as native text. Lesson surfaces now support the supplied character speech described below; other surfaces remain silent. Assessment eligibility, attempt limits, readiness gating, rewards, progression and audio services remain authoritative. No new gamification is introduced; the lesson-only supplied voice extension below supersedes the earlier silent-only scope. See [integration details](docs/mascot-integration.md) for playback, state mapping and the limits of local validation.

## Milestone celebration and scene refinement, 10 October 2026

Takhti and daily lesson completion use brief, silent confetti only for a newly saved session transition. Single-use launch events prevent replay on rebuilds or reopening. Reduced motion skips the burst; the existing mascot pose, completion text and usable navigation remain. Simultaneous daily/Takhti completion uses the larger Takhti burst once. Individual matches and reward/streak views keep their existing feedback. Plan gains the same guide as Home; shared introduction headers now compose the guide on a flat vector courtyard terrace rather than directly over raster architecture. Large-text layouts continue to omit decoration.

## Lesson character speech and bush journey, 13 October 2026

Lesson overview automatically greets each child once per app run after its data is available. Revisiting or changing lessons for the same child stays quiet; another child gets their own greeting, and a fresh app run resets this in-memory state. Focused practice offers its instruction and new-result character feedback using six supplied clips: greeting, instruction, success, retryShort, retryKind and tricky. Each new mastery-eligible word match speaks once, including revision and the final word. The success recording is trimmed to “Subhan’Allah! Beautiful reading.”, without implying another word follows. Uncertain/demo results and exhausted-attempt non-match feedback remain silent pending suitable recordings. Historical results and ordinary rebuilds do not replay result announcements.

There are no captions or separate mute/replay buttons. The character itself replays its last line through tap, keyboard or screen-reader activation while on the same page and not recording or busy. Leaving the route or backgrounding clears that replay memory. Voice playback stops before the microphone, example audio or recording replay starts, and on route/background transitions. The guide’s mouth follows audio amplitude and closes during silence; reduced motion retains a still expression without mouth movement. Existing example recordings, assessment, progression and rewards remain authoritative.

Focused practice keeps one Qari at the top left beside the instruction. The comparison card shows Word once, then the two models’ recognized strings and short status icons, with generic unavailable messages. Raw feedback/recommendation prose, model errors, processing times and model rules are absent from this child-facing comparison. Loading uses visible skeletons and a semantic-only message. Flutter and web startup emblems appear circular; the already-round native logo asset is unchanged.

Takhti actions use static layered bushes with leaves, flowers and readable numbered signs in the existing courtyard style. Only the current Takhti has a guide behind its bush/sign, with an eight-second hidden/rise/two-waves/hide loop. A foliage-line clip prevents downward leakage; reduced motion shows a visible still pose. Existing unlock rules and lesson actions remain unchanged. See [voice audit](docs/lesson-voice-audit.md): technical decode/clipping checks and local ASR support the six selected clips, but full human listening approval and physical-device verification remain pending. Current evidence is under `.impeccable/review/lesson-refinements/`.


## Account access and deliberate word skipping, 14 October 2026

Developer access belongs to `tzay9002@gmail.com` through server-owned account metadata. It unlocks all ten Takhtis for review and shows recognizer comparisons plus the sound-match percentage. All other accounts default to standard progression and word/percentage-only assessment cards. Build flags cannot grant developer access. Loading, failed role reads and account switching grant no developer capabilities.

Saved lessons offer a two-second Skip control beside Parent. A saved skip defers the current word, keeps it red and available from Takhti/Practice, and moves the session onward. Only a passing recording clears it. Skips remain separate from mastery and rewards; session summaries distinguish passed and skipped counts. New-word queues precede skipped-word retries. See Fyp-scope.md for persistence, access and review boundaries.


## Explore practice refinement — v10038

Explore remains an extension of the approved mint, emerald and gold learning courtyard. Its shared bottom dock uses the same emerald/gold raised active destination as the parent and child shells, with a smooth circular cutout, shallow dock depth and inset edges that keep the ends clear of the screen. On tablets, Explore uses the same navigation rail and extended-rail width as the rest of the app.

Daily Remembrance presents Morning, Evening and After Salah adhkar as focused sessions with Arabic, bilingual meaning, optional audio, prescribed repetition and visible per-item progress. Tasbih starts as a bare growing tree: each count grows a leaf and appears numerically on the trunk; undo, saved sessions, custom goals and haptics remain available. The ordinary phone first viewport keeps the goal choices, tree, count and primary actions together with settings and saved sessions closed. Goals 33, 100 and Custom are equal-width controls; related action groups use equal-width peers, stacked or side by side as space allows, and grow with large text.

Custom goals remain bounded to 1–10,000, and edited session labels, local history, counter durability and sync retry behavior remain intact. Reduced motion, accessibility semantics, and existing curriculum and account data semantics remain in force. The tree preserves its original device-density raster across cache redraws and resize. Quran single/continuous playback controls and the active ayah card are green only while audio is playing; completion or pause clears the highlight and resume restores it. Grouped actions keep equal dimensions with wrapping labels.

## Voice lantern and personal courtyard — 29 October 2026

Focused practice uses an emerald-and-gold lantern recording control. Its light
responds to actual PCM input energy, sampled at most 20 times per second; this is
input volume, not pronunciation correctness. Touch hold, keyboard and screen-reader
start/send actions retain their existing behavior. Reduced motion keeps a still
recording state, and recording cleanup resets the light.

One numbered Takhti sign carries through Learn, preparation, the lesson overview
and focused practice using child-specific shared-element identities. Child lesson
routes retain native Back and readiness gates; reduced motion makes them instant.

The child navigation's Achievements tab (formerly My stars) includes an evolving courtyard above the existing streak, stars and milestones. Learn keeps its road and Takhti actions. Saved
mastered items grow seedlings; mastered Takhtis add flowers and lit lanterns, a
fountain at five, and a completed central arch at ten. Starting at a later Takhti,
developer access, previews and unsaved attempts do not earn decoration. Missed
days do not make it decay. The scene reconstructs from existing persisted mastery
and briefly reveals newly earned details; it adds no points, assessment rules or
backend schema. Native text communicates the saved progress independently of art.
