---
name: AI.QARI learning courtyard
description: A warm native learning courtyard for children and parents.
colors:
  primary: "#126B5B"
  primary-dark: "#0B4E42"
  primary-container: "#EDF7F8"
  gold: "#D9A441"
  gold-container: "#EDF7F8"
  coral: "#FF7A6B"
  background: "#EDF7F8"
  surface: "#FFFFFF"
  surface-container: "#EDF7F8"
  ink: "#203B35"
  border: "#CADFE1"
typography:
  interface:
    fontFamily: Roboto
  arabic:
    fontFamily: NotoNaskhArabic
  button:
    fontFamily: Roboto
    fontSize: "16px"
    fontWeight: 700
rounded:
  card: "16px"
  button: "16px"
  input: "16px"
  chip: "8px"
spacing:
  sm: "8px"
  std: "16px"
  xxl: "24px"
  card-padding: "14px"
components:
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.surface}"
    rounded: "{rounded.button}"
    typography: "{typography.button}"
  input:
    backgroundColor: "{colors.surface}"
    rounded: "{rounded.input}"
    padding: "16px"
  card:
    backgroundColor: "{colors.surface}"
    rounded: "{rounded.card}"
    padding: "{spacing.card-padding}"
---

# AI.QARI learning courtyard

## Overview

**Creative North Star: "Warm learning courtyard"**

Islamic learning courtyard: light mint green #EDF7F8 surfaces, deep teal controls, restrained gold rewards, subtle geometric borders and arches, friendly illustration. Calm reading areas and legible Arabic lead the experience. Parent screens use the same identity with less illustration and greater information density.

All three original mockups are user approved. The 3 October refinement reduced interface copy and improved scrolling; its SHIP disposition is historical evidence for that reviewed fixture scope in `.impeccable/review/concise/design-review.md`. The earlier 7 October reference-led refinement extended the same world with a parent lantern greeting, winding Takhti journey, flame streak and readiness banner. Its evidence is under `.impeccable/review/2026-10-07-request/`; the independent reviewer scored both requested corrections resolved. That SHIP disposition covers those two fixes, not a new full-surface review. The later 7 October Takhti journey request supersedes Learn's earlier presentation with the full scrolling path documented below; its evidence and separate review are under `.impeccable/review/2026-10-07-takhti-journey/`. Real parent/child usability remains unmeasured. `Fyp-scope.md` remains authoritative for product scope.

**Key Characteristics:**

- Native Material 3 controls and adaptive scrolling.
- One clear next action in the child learning space.
- Quiet reading panels with preserved instructional Arabic colours.
- Shared parent and child identity with separate navigation.

## Colors

Teal anchors controls and current progress; gold supports rewards; coral is a small supporting accent. Light mint #EDF7F8 replaces beige around white reading surfaces, with darker mint for disabled states and green borders. Ink and pale borders keep information legible without heavy framing. Frontmatter primitives match `lib/shared/theme/app_colors.dart`.

**The Curriculum Colour Rule.** Keep existing Arabic instructional colour groups separate from branding. Never recolour curriculum to match generated mockup glyphs.

## Typography

Use bundled Roboto for the interface and bundled NotoNaskhArabic for Arabic. Preserve RTL rendering, harakat and the existing curriculum renderer. Reuse `AppTextStyles` and Material text roles rather than imposing a fixed screen-wide type scale. Button labels are bold and wrap as text grows.

Frontmatter pixel dimensions represent Flutter logical pixels (dp); typography scales with the platform text setting. Arabic reading sizes remain renderer- and context-specific.

## Layout

Parent navigation: Home, Plan, Progress, Explore, Settings. Settings groups Parent account, Learning and Your learners; detailed editors open separately. Child navigation: Learn, Practice, My stars; the header identifies the learner and provides For parents. Bottom navigation becomes a native navigation rail at 840 dp, or from 600 dp wide when the viewport is under 500 dp tall; the rail extends at 1180 dp. Preparation, lessons, recording and completion remain focused full-screen flows.

Parent Explore is a parent-only library with persistent Home, Quran, Qibla and Tools destinations; feature-specific child tabs stay within their sections. Its hub uses a centred responsive layout, original transparent 3D Quran, prayer-beads and mosque illustrations, visible outlined Saved and Downloads actions, and softly tinted feature tiles. Quran browsing leads into white reading rows with topic chips and numbered eight-ayah seals. Each ayah has inline play, bookmark and continuous-play controls; the reader keeps its manual position while playback advances. Continue and Download sit at opposite ends of the reader footer. The full player pairs Quran artwork with seek, repeat, previous and next controls. Daily Remembrance presents focused Morning, Evening and After Salah adhkar sessions with bilingual meaning, optional audio and visible prescribed-repeat progress. Tasbih begins with a bare growing tree and a numeric trunk, with count undo and saved sessions. Its canopy adds leaves through 1,000 slots, then enlarges individual leaves on later counts while the number stays exact. Salah is a numbered learning journey with three learning tabs; prayer times use an actual period timeline and a vertical month agenda of day cards with six times, weekday/date, today status and a reduced-motion-aware jump to today; Qibla uses a live compass dial. Keep all feature screens responsive, readable with large text, and within the existing global palette, type, spacing and component tokens. Explore's local artwork and feature-specific 22–24 dp card radii do not redefine global design tokens. Quran single and continuous playback are mutually exclusive native controls; the playing action uses green with a white icon while audio is in progress; completion and pause clear the highlight, and resume restores it. Related action groups use equal width and height, with wrapped labels determining the shared height. Daily Dua list, detail and Saved rows use topic-matched, transparent 3D illustrations; keep them decorative and preserve the established courtyard palette, text hierarchy and surface shapes. Unmapped entries retain their icon. Games is a linked Explore section with an offline 2D side-view runner and a 4×4 sliding picture puzzle. The runner uses a friendly fictional devil, four-pose gait atlas plus duck pose, jump and duck actions, a parallax storybook garden, three chances, a pinned HUD, and a finite world ending at a walk-through arch. The puzzle uses fifteen numbered tiles and one gap over five original full-scene images; only legal orthogonal moves are accepted, with a visible Preview, move count, Reshuffle and New picture. Keep controls and progress legible at large text and preserve the established mint, emerald and gold identity. These are feature behaviors, not new global tokens.

Short Explore layouts use a 56 dp toolbar and compact 68 dp player. The opaque player remains above the content boundary; without it, scrolling reaches the emerald dock surface beneath smooth cubic shoulders. Tree height stays fixed when settings and history expand below it. Labels, goals and Vibration retain stable styling during count saves; overlapping changes remain guarded. Prayer offsets use tonal steppers bounded to ±30 minutes. Month cards use three time columns at ordinary widths and two at narrow or large-text sizes; the list scrolls vertically to keep every date and time readable. The side-view runner keeps its HUD and controls visible around the game field, adapts to compact landscape, and pauses when covered, unfocused or backgrounded; winning requires reaching and entering the world gate, never merely waiting for a timer. Qibla retains essential sensor status with the verbose information section removed.

Learn uses one Your Takhti Journey heading above a winding emerald road with gold edging and a dashed centre. All ten Takhti nodes form the main scrolling content, with no expansion gate, greeting, journey summary card, mastery total/progress bar, old Continue lesson card or per-level action buttons. Each Takhti action is a foreground shrub with a readable numbered emerald/gold sign. One Tumazir Mini peeks from behind the current stage’s bush and sign; all other bushes remain static. Saved mastery and current position determine the stage labels: Mastered, Current, Revisit and Locked. Earlier unassessed stages are available through the existing preview and reference-audio screen; only unmastered future stages are locked. Selecting a later starting Takhti does not award mastery or create assessment history. The bush-and-sign nodes are the lesson actions; the redundant pinned Continue button is removed. Initial entry positions the path near that stage; returning preserves each learner's independent scroll position while their current stage is unchanged. Practice supports revision. My stars groups the friendly flame, saved planned-day streak and best count, a dated seven-day activity strip, existing stars and milestones, and a return-to-Learn action. Weekly activity loads on demand in My stars.

Parent Home uses a dark emerald personalized greeting with a lantern illustration above compact learner cards; every learner remains reachable by scrolling. Cards show the next session, completed lessons, with Start learning, View progress and an overflow menu for editing. Parent Progress distinguishes completion, effort, scores and missing assessments. Parent Plan defaults to the week agenda with routine editing separate from scheduled sessions. Preparation groups an emerald/gold heading and Takhti details with large native checkbox tiles above a pinned I’m ready action. The parent's saved checklist determines its labels and readiness; parent editing remains separate.

Scene headers scroll with body content beneath an opaque fixed app bar; keep their artwork, copy and guide together where that scene remains in use. Parent Home's lantern banner replaces its previous architectural masthead. The parent overview remains bounded to 1040 dp, with learner cards in two columns when their available width reaches 760 dp. Learn, My stars and child preparation align at the top of a centred maximum 760 dp column; preparation's pinned footer follows the same measure. Learn retains the learner/For parents app bar in portrait. In compact landscape below 500 dp in height, its single journey heading moves into the app bar and smaller bush-and-sign nodes use inline Takhti/state labels to keep the current stage readable above navigation. Its navigation bar/rail retains the existing shell behavior. Large-text and narrow layouts simplify decoration to preserve copy and controls, including omitting the parent lantern and wrapping the streak composition. Courtyard layouts commonly use 24 dp gutters and compact 16 dp fallbacks; shared legacy spacing also includes 18 dp screen and 14 dp card padding. Reuse the relevant existing component rather than treating one gutter as universal. Compact screens scroll; controls grow with text scale.

## Elevation & Depth

Tonal surfaces, outlines and illustration provide most depth. `AppCard` and Material cards default to zero elevation; interactive surfaces use native Material ink and state feedback. Avoid decorative motion during reading or recording. Short purposeful transitions respect reduced motion.

## Shapes

Shared cards, buttons and inputs use softly rounded 16 dp corners; chips use 8 dp corners. The generic Material theme card retains its 8 dp default, while `AppCard` uses the card token. Courtyard arches and geometric details stay outside reading panels.

## Components

- **Buttons:** teal filled primary, tonal, outlined and text variants reuse `AppButton` and native Material states. Primary child controls are at least 56 dp; other targets are at least 48 dp. Labels wrap and height grows, with native focus, disabled and loading feedback. `AppButtonGroup` gives related controls equal width and height on both axes; intrinsic label height sets the group height, and narrow layouts stack controls at full width. Auth footer switches and prompt, plus pinned profile, learner, privacy, settings and completion actions, retain the same dimensions within their group.
- **Action footers:** profile, settings and completion primary actions use shared pinned footers above the keyboard. Auth uses the scaffold keyboard inset without duplicate padding. Refreshable empty lists remain scrollable, and learner-specific page keys retain separate scroll positions. Reward badges grow with large text.
- **Inputs:** white filled surface, pale outline, 16 dp padding and rounded corners. Focus uses a 1.5 dp teal border; error uses the existing semantic error colour.
- **Cards:** white surface, pale border, zero default elevation and 14 dp shared padding; larger courtyard compositions set their own padding. Tappable cards retain native ink feedback.
- **Navigation:** native bottom navigation/rail with five parent destinations and three child destinations and stable learner context. For parents uses a two-second hold timer and an accessible keyboard/screen-reader confirmation alternative. Named management routes receive the same accidental-switch guard; it is not an authentication boundary.
- **Explore:** persistent Home/Quran/Qibla/Tools navigation keeps core parent destinations reachable from feature pages, with local child tabs for section choices. Quran single and continuous actions are mutually exclusive and use a true green/white selected state; playback highlights follow the actual playing state, clearing on completion or pause and returning on resume. Original Quran and prayer-beads art supports the illustrated hub; Daily Duas uses cupped-hands artwork and Qibla uses an emerald-and-gold compass with a Kaaba mark, while the prayer-times card retains its mosque. The Salah journey card uses a pale mint surface and prayer-mat artwork. These local image and card treatments leave the shared courtyard tokens and card geometry unchanged; outlined Saved/Downloads actions and tinted tiles expose utility and feature entry points. Quran browsing uses topic chips, white ayah rows and numbered seals; each ayah offers inline play, bookmark and continuous-from-here controls, with active outline and stable manual reader position. Continue and Download sit at opposite ends of the footer. The full player exposes seek, repeat and manual previous/next. Daily Remembrance uses focused Morning, Evening and After Salah adhkar sessions with bilingual meaning, audio and prescribed-repeat progress; Tasbih grows a bare tree with one leaf per count, a numeric trunk, undo and saved sessions; Salah uses a numbered journey and three learning tabs; prayer times use a period timeline; Qibla shows the live fused compass. Preserve Arabic/Urdu direction and explicit loading, error and empty states. Sources UI and translation credits are removed from the visible flow; source records and implementation credits remain available in the bundle. Local state persists immediately and eligible cloud writes coalesce; counter operations remain individual for deployed API compatibility. Explore artwork and 22–24 dp local card radii are feature-specific, not global token changes. Review evidence and limits are listed in [the handoff](docs/explore-implementation.md).
- **Parent greeting:** a rounded dark emerald panel pairs native personalized text with `welcome-lantern.png`; the illustration is decorative and hides at enlarged text sizes. Compact white learner cards retain practical status rows and native menu/action controls.
- **Takhti journey:** native painting forms the gold-edged dashed emerald road between all ten circular nodes. Native check, book and lock icons identify Mastered, Current and Locked stages respectively. The whole mastered node opens that exact Takhti in the existing preview; the whole unmastered current node opens/resumes the canonical lesson flow. Locked nodes have neither a tap handler nor a semantic tap action. Current/mastered nodes retain the busy guard and retryable failure feedback, including revisiting the final mastered Takhti. No pinned Continue button duplicates these node actions. Nodes and row spacing grow with text scale, while compact landscape uses smaller nodes and inline labels. There are no per-level buttons.
- **Streak:** `streak-flame.png` sits beside a white streak headline on emerald. Saved planned-day count/best, dated activity states, stars and existing milestones remain distinct. The seven-day strip wraps at enlarged text sizes; days off preserve the existing streak rules.
- **Readiness:** the emerald/gold banner contains only the heading, selected Takhti and short description. It has no progress bar, connected step circles, fallback indicator or ready-count text. Native checkbox rows share one compact white card with subtle separators, 48 dp minimum touch targets, selected gold row backgrounds and wrapping labels. The pinned I’m ready action is enabled only after the existing checklist and lesson requirements are met. Parent checklist editing and the bounded child content/footer remain intact. Takhti 1 replaces its map heading and explanatory subtitle with a centered Arabic Bismillah in bundled Noto Naskh Arabic.
- **Focused practice:** Large canonical Arabic occupies the reading panel; the guide and speech bubble sit outside it, and the microphone is the primary action. Hear example and Hear mine appear only when their underlying behaviour is available. Development review stays clearly labelled.
- **Illustrations:** layered courtyard masthead, practice frame, lesson art, family welcome and three guide identities coordinate primary and secondary pages. The cream Hamza portrait replaces the green portrait asset without changing its guide ID. Current added assets are `courtyard-masthead.png`, `courtyard-practice-frame.png`, `qari-hamza-cream.png` and `courtyard-lesson-art.png` under `assets/images/`. Exact follow-up prompts are in `.impeccable/fidelity-asset-prompts.json` and embedded in generated assets; initial provenance remains in `.impeccable/asset-prompts.json`. Approved reference PNGs and prompt sidecars remain under `.impeccable/mocks/`.

The 7 October addition uses `welcome-lantern.png` and `streak-flame.png` under `assets/images/`; each PNG embeds its exact generation prompt. These extend the established illustration family without changing its tokens or guide identities.

Parent Home hero (2 November 2026) supersedes the earlier raster-lantern greeting on this surface only: the hero owns its brand row, with native greeting/name hierarchy overlapping a large existing Tumazir Mini stage near the brand and gold curve. Restrained emerald gradients, upright SVG foliage, a plain foreground shrub and a broad mint ground plane provide the approved layered courtyard depth. Home retains the emerald status-bar/safe-area treatment; navigation and the learner deck remain incumbent. Decoration yields to wrapping text and setup controls below 360 dp width, below 500 dp viewport height, above 1.2x text scale or when the first name cannot fit the composition. Shared palette, typography, tokens and mascot lifecycle/reduced-motion rules are unchanged. See [the scoped implementation handoff](docs/parent-home-hero.md) for evidence and validation limits.

## Do's and Don'ts

- **Do** preserve the courtyard identity and the separation between parent and child spaces.
- **Do** render core text and controls as native widgets.
- **Do** preserve curriculum text, order, harakat, instructional colours and existing data semantics.
- **Do** label fixture-based review separately from live use.
- **Don't** use sacred text as decoration or generated Arabic glyphs as curriculum assets.
- **Don't** imply unavailable audio, assessment or other capabilities work.
- **Don't** introduce reward currencies or competitive rankings.

The local `tool/courtyard_preview.dart` harness contains labelled fictional data and is not used by `lib/main.dart`. Existing schedule, assessment, recording and reward services remain authoritative. Learner creation saves before routine setup; unfinished setup remains reachable. Parent checklist editing uses its own loading path without starting a lesson session.


## 7 October playful scene refresh (current)

This later request supersedes the plain emerald greeting, flame streak banner and emerald readiness banner described above. The user selected a more playful treatment. Home and readiness now use full-bleed original sunlit courtyard artwork; My streak uses a dimensional indigo rooftop garden with golden crescent and stars. Native text remains above a directional contrast scrim. Soft offset shadows give scene panels depth; checklist tiles transition to warm gold when selected. Other screen backgrounds are subdued to 22 percent opacity so they support reading instead of competing with the new scene cards. Secondary unillustrated headers share the daylight treatment; guide conversations retain their portraits.

Parent navigation is now Home, Plan, Progress, Explore, Settings in an inset white dock with native selection feedback, or a rail at 840 dp. Account reuses the existing settings screen and exposes learner profile editing. Child navigation remains Learn, Practice, My stars with the parent access guard. A 320 ms ease-out destination translation preserves mounted page state and is disabled for reduced motion. Streak days expose date/status tooltips on tap without changing streak rules.

Assets: `assets/images/courtyard-daylight.png` and `assets/images/streak-night-garden.png`. No generated lettering is used. Visual fixtures are under `.impeccable/review/playful-scenes/`; these are sample-data widget renders, not real-device or live-service validation. Scene cards grow with text; phone, landscape and tablet layout tests cover 1x and 2x scaling.


## Settings, Plan and identity follow-up (current)

The latest request replaces Account with Settings and a gear icon. The top-right profile shortcut and global learner dropdown are removed. Settings is a grouped hub: Parent account opens the signed-in profile and sign-out; Learning opens a dedicated defaults editor or Plan; Your learners opens grouped profile/checklist/Qari settings or adds a learner. Sliders in Settings and Plan are replaced by bounded plus/minus controls with 48 dp targets. Existing ranges, save services and retry behaviour remain intact.

The 13 October Settings follow-up gives each settings group and learner-management panel the shared AppCard treatment: elevation 2, a soft emerald-tinted offset shadow, transparent surface tint and 16 dp corners, with no extra outer outline. Parent profile uses the existing name field and validation, a read-only email row, a pinned Save name action and the existing sign-out action. Save is enabled only after a change; saving disables editing and sign-out. Failure retains the draft and offers a concise retry message; success refreshes the shared parent name. Phone, compact landscape, tablet and 2x-text fixture evidence is under `.impeccable/review/parent-profile/`.

A contextual learner card appears only on parent Plan and Progress. It opens a scrollable visual chooser with avatars and selection checks; Settings has no selected-learner dependency. Cached tabs keep their state as this card appears or disappears. Compact landscape uses a shorter header and learner card.

The shared UI logo is now the ivory-and-gold calligraphic qaf mark described in the current branding section below. The same emblem appears in main tabs, secondary lesson headers, authentication and the tablet rail. Child headers retain the learner name. Parent access is a compact shield button with a tooltip, 48 dp target, two-second hold progress and the existing accessible confirmation. It remains an accidental-switch guard.

Plan shows a saved routine summary above the weekly agenda. The expandable editor uses weekday chips, a native time picker, session-length and reminder-lead-time steppers, an explicit save/update action and success/error feedback. Dates are human-readable; a Back to this week action restores the current week. The reminder preference is labelled as saved configuration because notification delivery is not enabled.

Streaks retain the existing planned-day rules. The How your streak works explanation explicitly says an unpracticed scheduled day resets the streak after midnight, while unscheduled rest days do not count. Milestones always show First Step, Consistent Learner and ten Takhti mastery goals, with earned versus pending states sourced from saved rewards. Earned badges remain earned after a current-streak reset.

Evidence: `.impeccable/review/settings-plan/`. These are local fixture renders and interaction tests, not live-family or physical-device validation.


## Compact readiness and Plan restoration repair

The readiness scene now has a 112 dp minimum and 16 dp padding; its Takhti title and description sit beneath the existing page title. Checklist rows use a 56 dp minimum, 8 dp gaps and zero elevation. Three to five ordinary entries fit without scrolling on standard phone layouts. Larger text, long labels and smaller viewports retain overflow scrolling so no requirement becomes unreachable. Checking a row triggers a 320 ms, 2.5 percent scale pop and a small decorative sparkle; reduced motion disables the pop. Checklist gating and parent editing remain unchanged.

Plan scroll offsets and its routine/overview expansion states use separate PageStorage keys. The previous shared ancestor identifier allowed scroll doubles to overwrite expansion booleans, producing an ErrorWidget after scrolling away and back. The regression reproduces this failure before the fix. Review evidence is in `.impeccable/review/checklist-fix/`.


The latest checklist follow-up uses spare portrait space for the selected Qari portrait and a readiness message. The message changes from preparation guidance to All set when every checklist item is checked. The illustration stays out of compact and enlarged-text layouts; it does not replace a checklist item, add a requirement, or imply an earned reward.


## Raised active navigation dock (current)

The reference-led navigation follow-up replaces the inset white bottom bar with a deep teal shaped dock. A gold circular active button floats inside a curved cutout; button and cutout share one 380 ms horizontal transition. Labels stay visible, targets occupy each full destination slot and semantics expose the selected tab. Parent and child destination groups remain unchanged. Reduced motion makes selection immediate. Above 1.3x system text, native navigation supplies a roomy accessible variant with the same palette; tablets retain the navigation rail. Evidence is under `.impeccable/review/notched-nav/`.


## End-of-scroll feedback

All application scroll views share AppScrollBehavior. Attempting to drag or wheel past the bottom of a vertically scrollable area produces a subtle primary-teal gradient in the bottom 28 dp of that viewport, rising and fading over 520 ms. It does not cover pinned navigation or actions, consume notifications, trigger at the top, or animate when content already fits. Reduced motion suppresses the decorative pulse. The implementation handles clamping and bouncing physics while preserving existing scroll physics and pull-to-refresh.


## Flowing introductory headers (current)

The reference-led follow-up replaces passive rectangular introductory cards with a warm illustrated scene and an organic lower edge. Home is full-width below the fixed brand bar: native greeting on the left, the selected Qari portrait layered into existing courtyard art on the right. Set up a learner remains for first-family setup; each learner card owns its Start learning action. Plan keeps routine editing in the existing Edit study routine expansion. Practice uses the same flowing scene with its selected guide; standalone Progress offers refresh. Data-bearing Streak and compact readiness panels retain their purpose-specific layouts.

Existing original courtyard and Qari assets are reused; no generated lettering or new external assets are required. Text and actions size naturally. Large text and narrow columns simplify imagery while keeping the action. Evidence is under `.impeccable/review/flowing-headers/`.


## Curved readiness and reward banners

The latest visual follow-up extends the shared flowing lower edge to readiness and Streak image banners. IllustratedScene reuses FlowingEdgeClipper at a compact 24 dp depth, reserves padding below native content, and removes the previous rounded-card shadow. The taller landing composition retains its 48 dp curve. Compact five-item fit, ready-button gating, tap animation and reduced-motion behaviour remain verified. Evidence: `.impeccable/review/curved-banners/`.


## Calligraphic brand and launch identity (current)

The later user request replaces the Q/sound emblem with an original Imagegen calligraphic Arabic qaf (ق): ivory strokes, exactly two gold dots and a gold sweep on emerald. This is a branding initial, not sacred text. AI.QARI uses the bundled Merienda brush wordmark in headers and splash; interface text retains Roboto and curriculum retains Noto Naskh Arabic. At enlarged system text above 1.5x, compact bars show the emblem with the AI.QARI semantic label instead of crowding the wordmark. The font's original OFL license is included at `fonts/Merienda-OFL.txt`; upstream: https://github.com/google/fonts/tree/main/ofl/merienda.

Startup has a deep emerald surface, calligraphic mark and wordmark, short learning tagline, subdued original courtyard art and native progress indication. The Flutter shell is shown while real initialization runs, with no artificial minimum delay. Initialization failure still opens the existing actionable startup state. The same identity is exported to Android launcher/adaptive resources, Android pre-31/31+ launch surfaces (including dark mode), iOS icons/launch images, macOS icons, Windows ICO, web favicon/PWA icons and initial web loading surface. Export sizes/hashes are recorded in `docs/evidence/calligraphy-brand-assets.json`; regenerate with `python tool/export_brand_assets.py` using the retained original master.

The source image is `assets/images/qari-calligraphy-master.png`; the runtime mark is `qari-calligraphy-mark.png`. Evidence is under `.impeccable/review/calligraphy-brand/`. Native iOS/macOS compilation remains unavailable on this Windows host; their referenced PNG assets and storyboard XML are inspected locally.

## Modal-only learning feedback

Normal lessons use paired Muaalem and Zipformer feedback. Supported exact matches retain immediate completion without an OpenAI call. The 13 October deployed Decisions trial adds one optional Sound match row to the existing comparison card, showing green at 70% or higher, yellow from 50% to below 70%, and red below 50%. A valid score of 70% or higher allows completion. Unavailable scoring uses a neutral state with retry and no fabricated percentage. The estimate is separate from recognizer confidence and calibrated pronunciation accuracy. Existing history and review boundaries remain intact; backend deployment and read-only hosted checks passed. Android app version 8024 contains this presentation. See [rollout details](docs/modal-assessment-migration.md). The 14 October scorer evaluates each usable recognizer separately in one Decisions request and uses the higher percentage. Both scores are retained server-side for inspection; the app keeps one Sound match row. The 14 October temporary acceptance rules assign 70% when isolated Takhti 1 Thaa is recognized as Seen, or when the complete phonetic strings differ only by the requested Yeh forms. The app omits the Makharij explanatory sentence, the two model-completion explanations and the female-recordings subtitle.

Takhti mastery uses equal-width badges that fill each row, with a consistent icon circle, title and Earned/Not yet state. Gold and emerald distinguish earned badges from warm ivory pending badges. The layout adapts from two columns on ordinary phones to wider tablet rows, reducing columns for large text. The streak explanation stores its expansion state separately from the page scroll position.

Bottom-tab navigation slides each entire destination frame, including its toolbar and learner selector, across the full viewport. There is no crossfade or separately moving content. The 380 ms ease-out cubic motion follows tab order and reading direction; the dock remains fixed. Cached destinations retain form and scroll state; hidden pages stop their tickers, outgoing pages cannot receive taps or accessibility focus, and enabling Reduce motion in parent Settings makes tab switches immediate. Login, Signup and password recovery share a flowing courtyard header with Qari artwork and warm white form surfaces. First-time loading uses calm layout placeholders with a preparation label; weekly activity reserves seven day markers while it loads. Existing saved content remains visible during supported refreshes.


## Runtime asset and navigation refinement, 7 October 2026

Parent Home keeps Start learning on each learner card and omits the duplicate Open learning scene action. First-family setup remains. The parent hold owns its touch gesture; desktop hover and accessible confirmation remain, and authorization dismisses hints before entering the cached parent pages. Active artwork ships as pixel-identical lossless WebP exports with explicit bundle entries; original PNGs remain as source/provenance assets. See `docs/app-optimization-audit.md` for measurements, checks and limitations.

## Journey garden, 8 October 2026

The Takhti road runs through a quiet garden of original flat SVG palms, cypress trees, flowering shrubs and grass. Planting alternates in the open outer margins, with small grass patches below each stage. Emerald and sage foliage, warm gold details and pale mint ground patches extend the courtyard palette. The road, native labels and unlock states retain their authority; bush-and-sign nodes now replace lesson circles. Decorative SVGs scroll with the path, ignore pointer input and are excluded from accessibility semantics. Landscape uses smaller plants; larger text adds row space without enlarging scenery. The decorative planting stays static. Only the current stage’s guide uses the eight-second hidden/rise/two-waves/hide loop; reduced motion keeps a visible still pose. No network assets or new dependency is introduced.

## Mint palette, Qaria Tumazir and supplied logo

This request supersedes the earlier beige palette, male guide portraits and ivory/gold logo treatment. All active courtyard, frame, welcome, readiness and night-garden artwork uses mint architecture and backgrounds, retaining natural skin, dark wood, foliage and metallic gold. The welcome banner shows a female teacher and girl learners; the readiness banner includes a girl learner. Qaria Tumazir is the sole selectable guide, with one emerald-hijab portrait and the current supplied female recording catalog. Legacy saved guide IDs resolve to her. The existing `qari_guide_green` storage ID remains stable for database and older-client compatibility; a future male guide must receive a distinct recording catalog.

The user-supplied circular qaf emblem has white calligraphy, two mint diamond dots and a mint sweep on emerald. Emblem-only renditions are used in UI, favicon and platform app icons, with an Android adaptive safe area. Splash presents the emblem and a separate AI.QARI wordmark on #EDF7F8. Original assets remain as unbundled provenance. `tool/export_brand_assets.py` exports platform icons; `tool/optimize_image_assets.py` exports and checks pixel-identical runtime WebPs. Current generation prompts and evidence are in `docs/evidence/mint-brand-image-prompts.json` and `docs/evidence/mint-brand-assets.json`.

## Cool palette and readiness refinement, 9 October 2026

The pale surface palette is now #EDF7F8, including the active illustration backgrounds, architecture, light fabrics and platform launch backgrounds. The readiness backdrop contains no baked-in character: its native portrait uses the same Qaria Tumazir asset as the lower guide card, keeping identity identical. Checklist rows have no outer vertical gap, and completion fills the entire card with the selected surface colour. Shared cards use restrained Material elevation 2 with transparent surface tint; default borders are omitted when shadow provides separation. Filled buttons use elevation 2 at rest, 4 on hover/focus, 1 while pressed and 0 while disabled. Text and outlined actions remain quiet. Original SVG leaf branches and sprigs appear at low opacity behind patterned secondary pages, with no pointer or semantic actions. The former courtyard frame is quieter so the leaves do not crowd the content. Image edits and final saved paths are recorded in `docs/evidence/cool-palette-image-prompts.json`.

## Tumazir Mini integration, refined 10 October 2026

The current guide placements supersede the static portrait treatment above with the shared native `QariMascot`: an original flat vector miniature of Qaria Tumazir with an emerald hijab, pale tunic, warm cheeks and an unlettered Qaida booklet. Portrait crops keep the face readable in compact greetings; full-body placements support preparation, streak and completion. Lesson guide/checklist, parent Home, focused pronunciation, authentication and Practice landing headers share this character. Existing success, daily-lesson and Takhti completion surfaces use the same pack. Native copy, controls and Arabic reading targets retain their hierarchy and semantics.

**The Single Guide Rule.** Use one guide per relevant visible surface. Checklist banners contain lesson context only; the lower guide remains on compact and large-text layouts with flexible height. Guide-choice chips omit the duplicate avatar. Focused practice keeps one mascot at the top left beside the instruction in every state; no duplicate guide appears below the reading panel. The ten dormant Takhti overview header placements are removed. Success/completion layouts omit redundant stars or trophy icons and unused blank spacers.

The six moods are idle, happy, excited, celebration, sad and encouraging. Sad is brief, mild concern without tears or punitive anger. Fully checked preparation is happy; an uncheck shows concern. Confirmed pronunciation matches are excited, the first two consecutive confirmed misses are encouraging, and the third shows concern. Uncertain/demo feedback and service failures remain neutral. The streak banner replaces the former night-scene image with a native mint/teal field: celebration for practice today, happy for a positive current streak, otherwise encouraging. Saved counts, dates and planned-day rules still determine the content.

**The Retained Motion Rule.** The selected three-second mood loops while visible; idle keeps blinking and moving its head. Ordinary rebuilds and checklist checks or unchecks within the same mood retain the animation phase. Only a mood change or deliberate replay resets it. My streak uses passive page taps for explicit replay and replays on page/tab activation; its child controls retain their own gestures. Scrolling away pauses the retained guide and scrolling back resumes its phase. Reduced motion or a static placement shows the authored expression at frame 36 of 90. Playback pauses in the background, on a covered route, under disabled TickerMode and when retained scroll content leaves its viewport. Transparent expression PNGs provide the same mood while Lottie loads or fails. Decorative placements ignore input and accessibility semantics. On lesson pages, the character itself becomes the labeled, keyboard-accessible replay action while a current-page line exists and recording/busy state permits it; native text communicates every meaningful state.

Empty phonetic feedback uses ordinary body typography and inherited reading direction for the English message “No clear sounds recognized.” Actual phonemes retain 26sp RTL Noto Naskh Arabic in both model comparison and local review.

Palette, type, spacing and shape tokens in the frontmatter remain unchanged. Runtime uses `lottie` 3.6.1, six feedback JSON entries plus the retained butterfly and current peek scenes, with matching PNG posters; `.rawr`, SVG and authoring sources stay outside the APK. The extension metadata is recorded under `mascotIntegration` in `.impeccable/design.json`. [Integration details](docs/mascot-integration.md) describe state boundaries, regeneration and validation. Current phone/tablet fixture and action evidence is in `.impeccable/review/mascot-motion-refinement/`; its [independent review](.impeccable/review/mascot-motion-refinement/design-review.md) is awaiting reconciliation after the English fallback and playback documentation fixes. The earlier SHIP review in `.impeccable/review/mascot-integration/` and verified v8012 APK are historical integration evidence. Final v8013 package verification remains separate. No web detector ran; physical Android frame rate, GPU cost and live assessment accuracy were not measured by these captures.

## Grounded courtyard guide and milestone confetti, 10 October 2026

Shared scene introductions use assets/icons/mascot-courtyard.svg, an original flat mint arch with a small gold pendant, plants and a terrace. CourtyardMascotScene places the existing full-body Tumazir Mini on the terrace, with a stable aspect ratio; Plan now includes the guide. Home, authentication and Practice use the same composition. Narrow or large-text headers retain their existing simplified layout. Other reading and preparation artwork remains as implemented.

Completion confetti uses a bounded native painter in emerald, gold, coral and sage, with 44 pieces over 1.8 seconds for Takhti and 24 pieces over 1.4 seconds for daily completion. It is silent, decorative, ignores pointer input and leaves the footer usable. Only newly saved completion creates an ephemeral single-use event. Historical/reopened completions, ordinary rebuilds, reduced motion and return after interruption cannot replay it. The stronger burst replaces the smaller one when both milestones coincide. No confetti is added to individual letters, rewards or streaks.

## Compact parent cards and readable controls, 10 October 2026

Plan uses its existing Edit study routine expansion without a second introductory action. Parent learner cards show next session and completed lessons without the latest-pronunciation row. Shared icon buttons wrap at the icon/label boundary instead of squeezing words beside an icon. On phones and with enlarged text, Takhti navigation separates the page indicator from the Previous/Next actions; native overflow handles layouts that cannot fit both buttons. Labels retain their existing type size, minimum touch targets and page-boundary states.

## Lesson character speech and bush journey, 13 October 2026

This ordinary extension retains the vector courtyard palette, typography, spacing and shape tokens. Bush-and-sign Takhti actions use layered foliage, leaves and flowers. The current Takhti’s single guide is occluded by that bush and sign, replacing the adjacent butterfly visitor placement. Its eight-second loop pauses hidden, rises, waves twice and hides. The character is clipped at 80% of node height inside opaque foliage so it cannot leak below the bush. Other bushes stay still. Reduced motion displays the authored visible pose at frame 96 of 240; route, background and viewport pause rules still apply. Native labels and sign icons communicate current, mastered, revisit and locked states without relying on animation.

Lesson overview and focused practice play six supplied character clips without captions or separate mute/replay buttons. Tap the character, activate it with the keyboard or use its screen-reader action to replay the last line while remaining on that page and while recording/busy state permits it. Leaving the route or backgrounding clears replay memory. Overview automatically greets each child once per app run after lesson data becomes available. Route return and other lessons for that child stay quiet; another child gets their own greeting, and a fresh app run resets eligibility. A 40 ms audio-amplitude envelope sampled at playback position opens the guide’s mouth; silence and playback stop close it. This is amplitude synchronization, not phoneme lip synchronization. Reduced motion disables speaking-mouth movement while preserving the still guide. Other mascot surfaces remain silent.

Every new mastery-eligible word match, including revision and the final word, plays the trimmed success line once. The bundled `success` clip ends after “Subhan’Allah! Beautiful reading.” and contains no next-word instruction. Uncertain/demo feedback and exhausted-attempt non-match feedback stay silent pending suitable recordings. Result deduplication prevents rebuild or recovered-result announcements. Character speech stops before microphone capture, example playback, learner-recording replay, route transitions and backgrounding. No curriculum, backend, assessment or reward rules change.

Focused practice retains one guide at the top left beside its instruction for all states. One compact comparison card shows the target once as Word, followed by Muaalem and Zipformer recognized strings and short semantic status icons. Generic unavailable text replaces raw model errors; processing times, model decision rules and raw feedback/recommendation prose are omitted. Loading skeletons have visible contrast; their loading message is semantic-only. The Flutter splash clips the emblem with ClipOval, and the web startup image uses a 50% border radius; the already-round native logo asset is unchanged.

See [voice audit](docs/lesson-voice-audit.md) and [integration details](docs/mascot-integration.md). Current refinement evidence is in `.impeccable/review/lesson-refinements/`, with journey fixtures also under `.impeccable/review/lesson-voices-journey/`. Sixty-one sampled journey frames preserve the region at and below y=96 in a 120 dp node. Technical decode/clipping checks, local ASR and native fixture pixels do not establish human listening approval or physical-device audio/motion verification; those remain pending.


## Account assessment visibility and skip control, 14 October 2026

Standard assessment cards show Word and Sound match; developer cards add the two recognized readings. The developer grant is account-specific and cannot be enabled with a build flag. Percentages retain green/yellow/red score bands, with no percentage for unavailable evidence.

Focused saved lessons place a visible Skip label and skip icon beside the protected parent control. The hold runs for two seconds with the same progress affordance and cancellation behavior as Parent, plus lifecycle/disposal cancellation. Keyboard/screen-reader activation opens a clear confirmation. Skipped Takhti tiles and Practice rows use errorContainer/error with a skip icon and explicit retry wording, so color is not the only cue. A passing retry restores the normal completed appearance. Daily completion distinguishes cleared and skipped words.


## Explore practice refinement — v10038

Explore shares the app's emerald-and-gold raised active destination dock. Its circular cutout stays shallow and smooth, with inset ends that avoid clipping; tablet navigation keeps the shared rail and extended-rail width. The adhkar session uses a clear emerald header, actual repeat progress, authentic Arabic with bilingual meaning and optional audio, prescribed-repeat pill, count panel, and Undo/Next/Previous actions. Per-prayer After Salah entries remain grouped with compact collapsed guidance.

Tasbih opens on a bare tree. Each count animates one leaf in or out over 280 ms, while the trunk displays the accurate number. Canopy detail is bounded at 160 leaves; larger counts retain the exact number and use a bud pulse. Goal choices 33, 100 and Custom share equal width and a strong emerald selected state; custom values remain visible when selected. Undo and New session, adhkar Undo/Next, Saved/Downloads, sync-conflict actions and player Repeat/Stop share peer sizing where they form an action group. Takhti Previous/Next and Focused practice Back/Finish use the same app-wide grouping. Peer actions stack at equal width or sit side by side at equal width and height when the layout allows; large text grows controls naturally. Chips, standalone links and native confirmation actions keep their established forms.

At 390×844, the closed-settings and closed-history counter first viewport fits without scrolling. Expanded history, short screens and large text may scroll to retain accessible sizing. See the v10038 implementation handoff and scoped review for evidence and limits.

## Earned courtyard details and recording light — 29 October 2026

The Achievements tab contains a saved-mastery courtyard vista above the existing
streak, stars and milestones; Learn retains its road and bush actions. Crisp native
arches, planters, flowers, lanterns and a fountain use the existing mint, emerald
and gold palette. The vista stays quiet at idle; only a new saved growth stage
reveals over 480 ms. The Achievements scene keeps its natural aspect ratio and
large text wraps its native progress sentence. Learner-specific scroll and current-node
access remain intact.

The numbered emerald/gold bush sign is reused in the preparation title, overview
progress header and focused-practice header. Shared-element flight follows the
learner and Takhti across 360 ms child routes, with 280 ms returns. Reduced motion
keeps the sign still and routes instant. Arabic glyphs remain outside the flight.

The voice lantern uses an emerald metal frame, gold glass/core and a recognizable
microphone symbol. Its bounded light follows real input volume only while recording;
checking uses a spinner or static reduced-motion hourglass. The focused control
fits a 112 dp primary control with a visible keyboard focus ring and native Hold to speak /
Release to send text. Input updates rebuild only the artwork. Artwork is decorative;
the surrounding button supplies its action and accessible label once.

## Approved screen refinement — 16 November 2026

The approved image concepts inform native Flutter layouts; their generated Arabic
and sample numbers are not app assets or curriculum. Parent Home and the existing
bottom navigation retain their approved presentation.

Normal page app bars share the existing qaf mark, left-aligned title typography,
spacing and text-scaled height. Explore tools remains available from its labelled
toolbar icon instead of a second header row. Parent Home retains its own hero.

Progress shows actual completed sessions for the current Karachi week, traversing
all history pages. Filtered session/attempt counts are labelled separately from
all-time mastery. Practice suggestions retain their existing non-diagnostic
wording and open the saved practice collection. Plan adds actual selected dates,
session indicators and visible rescheduling while retaining routine/full-plan
controls and existing status actions.

Focused practice emphasizes the existing PCM-driven lantern, places its real
recording timer beside it and keeps secondary playback controls smaller. The
child result leads with the outcome and puts recording diagnostics in an
expansion. Assessment, recording limits, accessibility activation and curriculum
rendering remain authoritative.

Salah and Wudu use the original ordered instructions in a guided mode with pinned
Back/Next controls and a full-guide option. Existing Salah posture art and Wudu
icons accompany the appropriate steps; recitations and supplementary guidance
remain accessible. Quran uses a compact surah context and connected reading sheet;
Arabic, translations, preferences, notes, playback, bookmarks, downloads and
reading-position behavior are retained.

Achievements keeps saved-mastery courtyard growth and existing reward rules, with
a compact streak, next courtyard goal and badge explanations. Learn adds only
scalable courtyard scenery and a small cloud-shaped “Tap me” cue to the existing
peeking/waving bush guide. Its existing tap target, locks and routes remain; no
Continue button is added to the journey.

Rendered evidence is under `output/ui-redesign-2026-11-16/`, including phone,
tablet, enlarged-text and landscape views. Regression and analysis logs use the
`output/ui-redesign-*-2026-11-16.log` names. These local fixtures do not establish
physical-device microphone behavior or live-account delivery.

Final local validation: 959 Flutter tests passed. Thirty initial render checks
passed, followed by 18 confirmation captures for the changed layouts. Analysis
of `lib`, `test` and `tool` is clean and `git diff --check` passes. Unscoped
analysis also visits older copied Dart files under `build/home-hero-*-baseline`;
those archival copies have broken relative imports and are outside app sources.
