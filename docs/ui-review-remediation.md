# Screenshot review remediation

Scope: the 21 findings from the 29 October 2026 review of the 40 Android screenshot captures. Preserve existing curriculum text, Arabic colors, saved progress, assessment rules, and the approved courtyard identity.

Status: complete for the local UI remediation scope. All 21 findings have been implemented and checked against source, regression tests and the native visual review. Earlier checkpoints below are historical.

- [x] 1. Readable transliteration caption contrast without changing Arabic glyph colors.
- [x] 2. Bottom navigation supports requested text scaling.
- [x] 3. Visible parent-area label and two-second hold instruction; accessible alternative retained.
- [x] 4. Qibla readiness guidance precedes the compass.
- [x] 5. Stable global navigation within Explore and clear local tool selection.
- [x] 6. Reading-position save action accurately named.
- [x] 7. Compact phone introductions, including keyboard presentation.
- [x] 8. Learner selection visible before the large learner card.
- [x] 9. Compact library rows and readily accessible search/filter controls.
- [x] 10. Lesson position and completion accurately distinguished; states explained.
- [x] 11. Quran reader action hierarchy and playback modes clarified.
- [x] 12. Consistent dua bookmark actions.
- [x] 13. Visually distinct learner deletion with existing confirmation retained.
- [x] 14. Upcoming prayer indicates tomorrow/date when appropriate.
- [x] 15. Puzzle reset/replacement protects an unfinished round.
- [x] 16. Empty Saved and Downloads states provide direct browse actions.
- [x] 17. Discrete starting-Takhti selector, retaining progress-managed restrictions.
- [x] 18. Password requirements visible before submission.
- [x] 19. Duplicate dua detail heading removed.
- [x] 20. Readable input boundaries and focus states.
- [x] 21. Consistent terminology, date/time presentation and next/save icons.

## Verification gates

- Scoped Flutter analysis and affected widget/service tests.
- Small phone, normal phone, large text, landscape and tablet layout checks for changed shared components.
- A batched visual review using existing native capture fixtures, followed by at most one confirmation pass for corrections.
- Confirm existing dirty work remains intact; no production deployment or account data mutation is part of this task.

## Existing capture routes

- `test/playful_scene_review_test.dart`: opt in with `QARI_CAPTURE_DESIGN=1`; optionally restrict `QARI_CAPTURE_SCREENS`.
- `test/explore_v10038_visual_test.dart`: phone/tablet/large-text/landscape Explore fixtures.
- `test/button_remaining_screens_test.dart`: additional auth, account and privacy fixtures.

Runtime sensor accuracy and real-account delivery are outside a screenshot-driven UI fix; report any remaining device-only validation explicitly.

## Integration evidence so far

- First shared-screen capture pass: `flutter test --no-pub test/playful_scene_review_test.dart` with 12 requested screens at 390 and 1000 logical pixels passed 24/24; log `output/ui-review-capture.log`, images `output/ui-review-remediation/`.
- Parent visually inspected phone Home, Learn, focused practice and sign-up from that batch. Selector placement, parent hold wording, form outlines and password guidance are visible. Remaining batch images still require inspection.
- Initial whole-project analysis found one formatting lint in the changed learner form; family agent is addressing it. Final whole-project analysis remains required.
- Keyboard-specific auth testing revealed that Scaffold removes child viewInsets; family agent is correcting propagation from above Scaffold. Initial no-keyboard captures do not validate this case.
- Explore library density/search and reader clarity are still in progress. No item is marked complete solely from these preliminary checks.

### Second integration checkpoint

- Explore implementation now includes persistent search-return shortcuts, compact library rows, inline playback captions, and all previously delegated Explore fixes. Agent reports 46 relevant tests and the updated 14-test Explore screen suite pass.
- Family keyboard propagation is corrected and its regression passes. Agent reports 48 family/auth tests pass; learner-name wording follow-up is pending.
- Accessibility agent reports all 24 contrast, parent-hold, navigation and puzzle tests pass. Full-size navigation labels scroll horizontally at enlarged system text sizes.
- Root inspected all 12 phone captures and four tablet captures (Home, focused practice, Plan, learner editor). No additional blocking rendering defect identified in those captures.
- Root broader integration/capture run: 153 passed, 19 failed (`output/ui-review-integration.log`). Eighteen auth test lookups and one Quran footer lookup require reconciliation with intentionally changed labels; respective owners are fixing and rerunning without removing layout assertions. Completion remains unproven until these checks are green and remaining visual evidence is inspected.

### Full-suite checkpoint

- Whole-project Flutter analysis passed with no issues (output/ui-review-final-analysis.log).
- Full Flutter suite: 913 passed, 13 failed (output/ui-review-full-tests.log). Failures assigned by ownership: five learner-deck expectations, five navigation-overlap cases plus one Tasbih landscape case, and two Explore player/game cases.
- Navigation diagnosis found an actual inset mismatch: the flat enlarged-text navigation still inherited the raised dock's 24dp subtraction. Correction is in progress; large-text navigation is not yet accepted.
- Root inspected compact Quran/dua indexes, reader action labels on phone/tablet/large-text/landscape, and Qibla readiness order from native captures. Eight tablet shared-screen captures have now been inspected; auth/default tablet captures remain.


### Completion audit follow-up

- All 24 initial shared-screen capture images have been visually inspected, including the remaining tablet auth/default views. Native reader/library captures show clearer labels and compact rows; existing search-return regression passes.
- Learner dropdown retains the learningStarted restriction; the deletion area uses error styling and explicit consequences. Existing deletion cancel/failure/retry tests and all 12 deck tests pass.
- Remaining corrections before final verification: selected tab initially offscreen in enlarged navigation; Qibla needs readiness-sensitive visual emphasis and expandable technical details; prayer display formatting needs locale/device consistency. Owners are addressing these as part of the confirmation pass.
- Complete suite and analysis must rerun after these corrections. Do not infer completion from earlier successful subsets.


### Final confirmation checkpoint

- Final Explore confirmation capture suite passed 41/41 (output/ui-review-confirmation.log). Parent inspected large-text selected Explore, short-landscape toolbar/reading space, and subdued Qibla with guidance above the Phone top label/dial. Whole-project analysis remains clean.
- Final whole-suite attempt passed927 and failed2 (output/ui-review-final-tests.log): selected-tab auto-reveal called ensureVisible on an offstage/unlaid-out navigation underneath pushed settings pages. This specific callback bug is assigned for correction; item2 and final test gate remain open.
- Prayer display now uses MaterialLocalizations and TimeOfDay, with device24-hour preference regression. Qibla sensor details are expandable, and unready readings visually deemphasized. These complete the originally recommended sub-fixes, not only the shortened checklist descriptions.


## Final acceptance evidence

- `flutter test --no-pub --reporter expanded`: **930 passed, zero failed**, exit 0. Log: `output/ui-review-final-tests.log`.
- `flutter analyze --no-pub`: **No issues found**, exit 0. Log: `output/ui-review-final-analysis.log`.
- `git diff --check`: clean.
- Initial shared native render pass: 24 phone/tablet captures passed and inspected. Explore confirmation: 41 tests passed with phone, tablet, large-text and landscape capture coverage. Parent inspected representative revised indexes, reader controls and Qibla; corrected landscape toolbar and selected large-text navigation confirmed visually.
- Final navigation callback correction is nonvisual: retained/offstage routes are guarded, and the added covered-route/pop regression verifies selected-tab restoration without layout errors.

| Review items | Owning implementation | Evidence |
|---|---|---|
| 1, 20 | `qaida_huruf_colors.dart`, `app_theme.dart` | `ui_contrast_test.dart`; native lesson/auth captures; Arabic color tokens unchanged |
| 2, 3 | `app_main_navigation.dart`, `parent_access_button.dart`, shell/Explore insets | navigation overlap/notched/parent lifecycle suites; 320dp 2x selected-tab and covered-route regressions; native captures |
| 4, 14, 21 prayer | `prayer_screens.dart` | Qibla readiness/expand tests, prayer 12/24-hour preference test, native confirmation captures |
| 5 | `explore_navigation.dart`, `explore_widgets.dart` | shared navigation and Explore suites; phone/tablet/landscape captures |
| 6, 9, 11 | `quran_screen.dart`, `devotions_screen.dart`, `explore_visuals.dart` | search return/focus regression, reading-position persistence/footer assertions, native compact index and reader captures |
| 7 | `flowing_scene_header.dart`, `app_scaffold.dart` | auth keyboard regression; shared phone/tablet captures; button layout suites |
| 8 | `family_dashboard_screen.dart` | 12 learner-deck tests including selector-above-card geometry; native Home captures |
| 10 | `lesson_content_screen.dart` | current-item wording and explicit state explanation inspected in source and native captures; lesson/courtyard suites |
| 12, 19 | `devotions_screen.dart`, library bookmark presentation | same saved-item action retained; one detail title and consistent bookmarks; Explore suites |
| 13, 17 | `child_profile_form_screen.dart` | destructive section/consequences and progress-managed dropdown inspected; deletion cancel/failure/retry and family layout suites |
| 15 | `picture_puzzle_screen.dart` | unfinished-round confirmation/cancellation regression and complete puzzle suite |
| 16 | `explore_library_screen.dart` | browse actions load catalog and open correct Quran/dua routes; Explore secondary-screen suites |
| 18, 21 family/auth | auth screens, `app_text_field.dart`, `app_language.dart`, `learning_history_screen.dart` | actual six-character requirement helper, Next/save icons and localized dates inspected; auth/button/family suites |

All changes remain local. Existing unrelated working-tree edits were preserved; no hosted backend, live-account mutation, deployment or purchase was performed for this remediation. Physical-device TalkBack, sensor accuracy and live provider behavior remain outside this screenshot-driven validation; these limits are not represented as passing tests.
