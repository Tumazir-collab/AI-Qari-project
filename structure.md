# AI.QARI - Useful Code Structure for FYP Assessment

Checked against the local source on 9 December 2026. This guide maps the files most useful for FYP assessment. It omits build output, platform boilerplate, and individual media files.

The Flutter app and the separate Next.js management console use a shared Supabase backend. The normal pronunciation flow calls a Supabase Edge Function, which invokes the separately hosted Python inference service on Modal.

Start with `services/pronunciation/evaluator.py` and `services/pronunciation/zipformer.py` for the pretrained speech recognizers. Dart `models/` folders contain application data classes. `supabase/functions/_shared/openai_decision.ts` scores phonetic text when the recognition evidence needs a scored decision.

## Useful source tree

Paths are relative to this repository. Descriptions identify the responsibility of each selected file.

```text
AI.QARI-project/
|-- lib/                                               # Flutter application source.
|   |-- main.dart                                      # Starts Flutter/Riverpod, initializes Supabase, and shows startup loading/errors.
|   |-- app/
|   |   |-- ai_qari_app.dart                           # Configures the root MaterialApp and application entry behavior.
|   |   |-- auth_gate.dart                             # Routes users according to authentication and password-recovery state.
|   |   |-- main_shell_screen.dart                     # Hosts the main destinations and switches between app sections.
|   |   |-- app_navigation.dart                        # Manages destination/learner selection, parent confirmation, and saved Takhti pages.
|   |   |-- app_routes.dart                            # Defines named routes and constructs their screens.
|   |   |-- app_theme.dart                             # Builds the application theme from shared design tokens.
|   |   |-- branded_splash_screen.dart                 # Displays the branded screen while startup completes.
|   |   `-- motion_preferences.dart                    # Persists the app-specific reduced-motion preference and applies it in the widget tree.
|   |-- core/
|   |   |-- config/
|   |   |   `-- app_config.dart                        # Reads compile-time application and Supabase configuration.
|   |   |-- localization/
|   |   |   `-- app_language.dart                      # Provides English app strings and parameterized text lookup.
|   |   |-- learning_date.dart                         # Provides consistent calendar-date handling for learning records.
|   |   `-- local_notifications.dart                   # Shares local notification initialization across reminder features.
|   |-- features/
|   |   |-- auth/
|   |   |   |-- screens/
|   |   |   |   |-- login_screen.dart                  # Presents email/password login and recovery entry.
|   |   |   |   |-- signup_screen.dart                 # Presents account registration and its form state.
|   |   |   |   `-- reset_password_screen.dart         # Presents the password-reset flow.
|   |   |   |-- services/
|   |   |   |   |-- auth_service.dart                  # Calls Supabase sign-in, sign-up, sign-out, and password APIs.
|   |   |   |   `-- account_access_service.dart        # Loads account capabilities from the backend.
|   |   |   |-- view_models/
|   |   |   |   `-- auth_view_models.dart              # Coordinates Riverpod authentication state and form actions.
|   |   |   |-- models/
|   |   |   |   `-- account_access.dart                # Represents account permissions and access state.
|   |   |   `-- utils/
|   |   |       `-- auth_validators.dart               # Validates authentication form input.
|   |   |-- family/
|   |   |   |-- screens/
|   |   |   |   |-- family_dashboard_screen.dart       # Displays learners and their learning summaries.
|   |   |   |   |-- child_profile_form_screen.dart     # Creates or edits a learner profile.
|   |   |   |   |-- family_settings_screen.dart        # Presents parent, family, and learner settings.
|   |   |   |   |-- study_planner_screen.dart          # Presents study routines, scheduled lessons, and plan actions.
|   |   |   |   |-- learning_history_screen.dart       # Displays learning history and progress information.
|   |   |   |   `-- audio_privacy_screen.dart          # Presents learner recording-consent settings.
|   |   |   |-- services/
|   |   |   |   |-- family_service.dart                # Reads/writes family settings and learners, loads summaries, and requests learner deletion.
|   |   |   |   |-- study_planner_service.dart         # Saves routines/plans and updates lesson status, dates, and forecasts.
|   |   |   |   |-- study_reminder_service.dart        # Manages local study-reminder preferences and notification scheduling.
|   |   |   |   |-- learning_history_service.dart      # Fetches paginated lesson sessions, attempts, and progress/reward summaries.
|   |   |   |   `-- audio_consent_service.dart         # Loads and saves recording-matching and training-consent choices.
|   |   |   |-- view_models/
|   |   |   |   |-- family_view_models.dart            # Manages selected learner, dashboard loading, profile changes, and settings state.
|   |   |   |   `-- study_planner_view_models.dart     # Coordinates planner loading, routine saving, and plan-item updates.
|   |   |   |-- models/
|   |   |   |   |-- child_profile.dart                 # Defines learner details, learning pace, and mastery preferences.
|   |   |   |   |-- family_settings.dart               # Represents saved family preferences.
|   |   |   |   |-- family_dashboard_state.dart        # Holds dashboard learners, settings, and learning summaries.
|   |   |   |   |-- study_routine.dart                 # Defines routine inputs and study scheduling preferences.
|   |   |   |   |-- study_plan_item.dart               # Represents a scheduled lesson and its status.
|   |   |   |   |-- study_planner_state.dart           # Holds the planner's routine and scheduled items.
|   |   |   |   `-- learner_rewards_summary.dart       # Represents stars, streaks, badges, and study-day reward information.
|   |   |   `-- widgets/
|   |   |       `-- learner_rewards_card.dart          # Displays the learner's reward summary.
|   |   |-- lessons/
|   |   |   |-- screens/
|   |   |   |   |-- learner_landing_screens.dart       # Implements learner Home, Learn, and Practice landing experiences.
|   |   |   |   |-- lesson_preparation_screen.dart     # Presents the pre-lesson checklist and lesson setup.
|   |   |   |   |-- lesson_content_screen.dart         # Builds Takhti lesson pages and coordinates item practice, skipping, and completion.
|   |   |   |   |-- focused_practice_screen.dart       # Handles hold-to-record, reference playback, feedback, retry/recovery, and word progression.
|   |   |   |   |-- pronunciation_check_screen.dart    # Provides the dedicated pronunciation/model review screen.
|   |   |   |   |-- module6_assessment_screen.dart     # Presents a saved assessment's details and mastery context.
|   |   |   |   |-- takhti_preview_screen.dart         # Previews a Takhti before opening its learning flow.
|   |   |   |   |-- takhti_completion_screen.dart      # Displays Takhti completion and assessment metrics.
|   |   |   |   `-- today_lesson_completed_screen.dart # Displays the completed daily-lesson celebration.
|   |   |   |-- services/
|   |   |   |   |-- audio_recording_service.dart       # Handles microphone permission, WAV recording, recording limits, and replay.
|   |   |   |   |-- lesson_assessment_service.dart     # Uploads WAV recordings, submits attempts, polls status when the response is lost, and recovers saved results.
|   |   |   |   |-- lesson_assessment_detail_service.dart # Loads saved results, letter details, and effective review outcomes.
|   |   |   |   |-- local_pronunciation_service.dart   # Calls hosted model-pronunciation or an explicitly configured local model server.
|   |   |   |   |-- pronunciation_transport_io.dart    # Implements native-platform HTTP transport for the local model service.
|   |   |   |   |-- pronunciation_transport_web.dart   # Implements browser HTTP transport for the local model service.
|   |   |   |   |-- lesson_session_service.dart        # Starts lesson sessions and persists completed or skipped practice items.
|   |   |   |   |-- learner_curriculum_service.dart    # Loads learner curriculum, revision items, and lesson/practice launch information.
|   |   |   |   |-- published_catalog_service.dart     # Loads a published curriculum release and downloads its teacher reference audio.
|   |   |   |   |-- lesson_service.dart                # Loads lesson preparation, learners, Takhti items, and saved checklist choices.
|   |   |   |   |-- takhti_completion_service.dart     # Fetches Takhti completion and assessment metrics.
|   |   |   |   |-- lesson_voice_controller.dart       # Queues Qari voice prompts and coordinates playback with recording/listening.
|   |   |   |   |-- lesson_guide_service.dart          # Builds lesson guidance text from the learner's pace, guide, and current item.
|   |   |   |   `-- playback_audio_format.dart         # Selects the reference audio MIME type for FLAC and WAV playback.
|   |   |   |-- view_models/
|   |   |   |   `-- lesson_view_models.dart            # Provides Riverpod lesson preparation, assessment detail, and service state.
|   |   |   |-- models/
|   |   |   |   |-- qaida_lesson_item.dart             # Defines lesson content and item types used by Takhti pages and practice.
|   |   |   |   |-- qaida_reading_reference.dart       # Converts printed Arabic into the intended spoken reading or letter-name sequence.
|   |   |   |   |-- qaida_roman_reading.dart           # Produces supplementary Roman reading hints from Arabic.
|   |   |   |   |-- qari_guide.dart                    # Defines Qari guide choices and reference-audio asset selection.
|   |   |   |   |-- pronunciation_result.dart          # Parses assessment results and derives retry, mastery, score-label, and review state.
|   |   |   |   |-- sound_match_decision.dart          # Represents the experimental sound-match decision and its scoring evidence.
|   |   |   |   |-- recitation_attempt.dart            # Represents a recorded recitation attempt and its processing state.
|   |   |   |   |-- lesson_session.dart                # Represents session progress, item statuses, and practice-attempt limits.
|   |   |   |   |-- learner_curriculum.dart            # Represents curriculum availability and learner progression.
|   |   |   |   |-- focused_practice_launch.dart       # Defines practice items, purpose, and launch/outcome information.
|   |   |   |   |-- lesson_launch.dart                 # Carries learner and lesson context into the lesson flow.
|   |   |   |   |-- lesson_assessment_launch.dart      # Carries context into the assessment-detail screen.
|   |   |   |   |-- lesson_assessment_detail.dart      # Combines saved assessment results with learner and letter details.
|   |   |   |   |-- lesson_preparation_state.dart      # Holds lesson setup, learner, and checklist state.
|   |   |   |   |-- takhti_page.dart                   # Defines Takhti page rows, cells, positions, and display metadata.
|   |   |   |   |-- completion_celebration.dart        # Carries completion information into celebration screens.
|   |   |   |   `-- qaida_curriculum.dart              # Defines the supported Takhti limit of 16.
|   |   |   |-- data/
|   |   |   |   |-- practice_catalog.dart              # Registers the bundled Takhti pages and practice items across Takhtis 1 through 16.
|   |   |   |   |-- takhti_one_items.dart              # Defines Takhti 1 letters, labels, and lesson items.
|   |   |   |   |-- takhti_2/
|   |   |   |   |   `-- takhti_2_content.dart          # Defines Takhti 2 content and page layout.
|   |   |   |   |-- takhti_3/
|   |   |   |   |   `-- takhti_3_content.dart          # Defines Takhti 3 content and page layout.
|   |   |   |   |-- takhti_4/
|   |   |   |   |   `-- takhti_4_content.dart          # Defines Takhti 4 content and page layout.
|   |   |   |   |-- takhti_5/
|   |   |   |   |   `-- takhti_5_content.dart          # Defines Takhti 5 content and page layout.
|   |   |   |   |-- takhti_6/
|   |   |   |   |   `-- takhti_6_content.dart          # Defines Takhti 6 content and page layout.
|   |   |   |   |-- takhti_7/
|   |   |   |   |   `-- takhti_7_content.dart          # Defines Takhti 7 content and page layout.
|   |   |   |   |-- takhti_8/
|   |   |   |   |   |-- takhti_8_content.dart          # Combines both parts of Takhti 8.
|   |   |   |   |   |-- takhti_8_part_one_content.dart # Defines the first part of Takhti 8.
|   |   |   |   |   `-- takhti_8_part_two_content.dart # Defines the second part of Takhti 8.
|   |   |   |   |-- takhti_9/
|   |   |   |   |   `-- takhti_9_content.dart          # Defines Takhti 9 content and page layout.
|   |   |   |   |-- takhti_10/
|   |   |   |   |   `-- takhti_10_content.dart         # Defines Takhti 10 content and page layout.
|   |   |   |   `-- extended_takhti_content.dart       # Defines the bundled items and pages for Takhtis 11 through 16.
|   |   |   `-- widgets/
|   |   |       |-- practice_feedback_card.dart        # Displays assessment feedback, scores, and retry/pass information.
|   |   |       |-- model_comparison_cards.dart        # Displays separate Muaalem and Zipformer recognition evidence.
|   |   |       |-- makharij_guidance.dart             # Displays the articulation guidance returned with an assessment.
|   |   |       |-- hold_to_skip_button.dart           # Requires a sustained press before skipping a word.
|   |   |       `-- lesson_voice_scope.dart            # Makes lesson voice playback available to descendant widgets.
|   |   `-- explore/                                   # Quran reading, worship tools, personal library, and games.
|   |       |-- screens/
|   |       |   |-- explore_screen.dart                # Shows the Explore hub and its feature entry points.
|   |       |   |-- explore_navigation.dart            # Opens Explore destinations and connects their routes.
|   |       |   |-- quran_screen.dart                  # Shows Quran browsing, reading, and verse playback controls.
|   |       |   |-- devotions_screen.dart              # Shows dua and adhkar flows and the tasbih counter.
|   |       |   |-- tasbih_tree.dart                   # Draws the tasbih tree used in the counter.
|   |       |   |-- salah_screen.dart                  # Presents the guided Salah steps and posture illustrations.
|   |       |   |-- prayer_screens.dart                # Presents prayer times, month view, settings, and the Qibla compass.
|   |       |   |-- explore_library_screen.dart        # Shows saved content and manages audio downloads from the UI.
|   |       |   `-- games_screen.dart                  # Launches Masjid Runner and Picture Puzzle.
|   |       |-- games/
|   |       |   |-- runner_game_screen.dart            # Runs the Masjid Runner screen and game controls.
|   |       |   |-- runner_game_model.dart             # Updates runner state, movement, obstacles, and scoring.
|   |       |   `-- picture_puzzle_screen.dart         # Implements the picture puzzle interaction.
|   |       `-- services/
|   |           |-- explore_catalog.dart               # Loads and parses bundled Quran and devotional content.
|   |           |-- explore_audio.dart                 # Handles playback queues, seek controls, and download caching.
|   |           |-- explore_store.dart                 # Persists personal Explore state locally and synchronizes supported records with Supabase.
|   |           |-- prayer_service.dart                # Computes prayer times, Qibla bearing, and reminder schedules.
|   |           `-- qibla_heading.dart                 # Filters device headings and describes compass accuracy.
|   `-- shared/
|       `-- widgets/
|           |-- navigation/
|           |   |-- app_main_navigation.dart           # Defines main destinations and the shared navigation bar.
|           |   `-- parent_access_button.dart          # Implements parent-access confirmation before leaving learner mode.
|           `-- misc/
|               `-- qari_mascot.dart                   # Implements the animated Qari mascot and its interactions.
|-- services/
|   `-- pronunciation/                                 # Python speech-model service used by the backend.
|       |-- evaluator.py                               # Loads pretrained Muaalem, validates WAV audio, decodes phonemes, and compares expected/observed sounds.
|       |-- zipformer.py                               # Loads pretrained Zipformer ONNX, extracts audio features, decodes CTC tokens, and compares sounds.
|       |-- takhti_1_10_references.json                # Stores exercise IDs and reading references used to build model comparison targets.
|       |-- server.py                                  # Serves health/assessment/review routes, coordinates models/noise checks, and handles cached attempts.
|       |-- catalog.py                                 # Validates supplied catalog releases and assessment-policy metadata.
|       |-- noise.py                                   # Calls Gemini through OpenRouter for advisory background-noise analysis, separate from pronunciation grading.
|       |-- modal_app.py                               # Defines the hosted Modal runtime, model cache, GPU/CPU loading, and private service endpoint.
|       |-- shadow_compare.py                          # Compares saved model outputs for offline analysis.
|       |-- review_report.py                           # Summarizes saved human-review verdicts for offline evaluation.
|       `-- takhti_11_16_references.json               # Supplies expected reading references for the extended Takhti catalog.
|-- supabase/
|   |-- functions/
|   |   |-- assess-recitation/
|   |   |   |-- index.ts                               # Exposes the authenticated recording-assessment endpoint.
|   |   |   |-- runner.ts                              # Claims attempts, hashes private audio, invokes model inference and scoring, and finalizes the result.
|   |   |   `-- assessment.ts                          # Validates model evidence, derives pass/retry outcomes, and maps differences to Makharij hints.
|   |   |-- model-pronunciation/
|   |   |   |-- index.ts                               # Wires authentication, hosted-model credentials, and scoring into the model-review endpoint.
|   |   |   `-- handler.ts                             # Validates/proxies model-review requests and scopes attempt IDs to the authenticated parent.
|   |   |-- _shared/
|   |   |   |-- openai_decision.ts                     # Scores expected versus recognized phonetic text with OpenAI and checks for an exact match before requesting a score.
|   |   |   `-- recording_integrity.ts                 # Computes the recording SHA-256 digest and checks it when an expected digest is supplied.
|   |   |-- delete-learner/
|   |   |   |-- index.ts                               # Wires the learner-deletion endpoint.
|   |   |   |-- handler.ts                             # Validates learner deletion and coordinates removal.
|   |   |   `-- storage_cleanup.ts                     # Removes the deleted learner's stored recordings.
|   |   |-- audio-cleanup/
|   |   |   |-- index.ts                               # Wires the recording-cleanup endpoint.
|   |   |   `-- handler.ts                             # Processes recording-retention cleanup requests.
|   |   `-- admin-operation/
|   |       |-- index.ts                               # Wires privileged management-console operations.
|   |       |-- handler.ts                             # Handles authorized administration workflows and actions.
|   |       `-- exports.ts                             # Builds management-console data exports.
|   |-- migrations/                                    # SQL history defining tables, RLS, RPCs, progress, rewards, catalogs, and admin workflows.
|   |-- tests/                                         # SQL checks for learning integrity, rewards, access control, catalogs, and admin behavior.
|   `-- operations/
|       `-- schedule_audio_cleanup.sql                 # Configures recurring recording-retention cleanup.
|-- scripts/
|   |-- start_pronunciation_service.ps1                # Starts the local Python pronunciation service.
|   `-- setup_pronunciation_phone.ps1                  # Sets up phone access to the local pronunciation service.
|-- test/                                              # Flutter tests covering recording, assessment, learning, navigation, planning, and UI regressions.
|-- pubspec.yaml                                       # Declares Flutter dependencies and bundled audio/image/font assets.
|-- .env.example                                       # Documents client configuration variables without real credentials.
|-- android/
|   `-- app/
|       `-- src/
|           `-- main/
|               `-- kotlin/
|                   `-- com/
|                       `-- example/
|                           `-- ai_qari_project/
|                               |-- MainActivity.kt    # Registers the Android Qibla sensor channel.
|                               `-- QiblaCompassStream.kt # Streams Android compass readings to Flutter.
`-- tool/                                              # Asset preparation, regression probes, and migration checks.
    |-- prepare_lossless_reference_audio.py            # Prepares bundled lossless reference audio and verifies the converted files.
    |-- test_explore_sql.mjs                           # Exercises Explore persistence against a local database fixture.
    `-- test_recording_integrity.mjs                   # Exercises the recording integrity database rules.
```

## Find a functionality quickly

| Functionality an assessor asks about | Open these files first |
| --- | --- |
| AI model loading and inference | `services/pronunciation/evaluator.py` -> `Evaluator`; `services/pronunciation/zipformer.py` -> `Zipformer` |
| Audio validation and phoneme differences | `services/pronunciation/evaluator.py` -> `read_wav`, `edit_operations`, `judge` |
| Final pass/retry decision and scoring rules | `supabase/functions/assess-recitation/assessment.ts` -> `parseModalAssessment`; `supabase/functions/_shared/openai_decision.ts` |
| Microphone and hold-to-speak behavior | `lib/features/lessons/services/audio_recording_service.dart`; `lib/features/lessons/screens/focused_practice_screen.dart` -> `HoldToSpeakButton` |
| Recording upload, retry, and result recovery | `lib/features/lessons/services/lesson_assessment_service.dart` -> `submitRecording`, `recoverLatest`; `supabase/functions/assess-recitation/runner.ts` |
| Teacher/reference pronunciation playback | `lib/features/lessons/screens/focused_practice_screen.dart` -> `_listenToReference`; `lib/features/lessons/models/qari_guide.dart`; `lib/features/lessons/services/published_catalog_service.dart` |
| Makharij hints | `supabase/functions/assess-recitation/assessment.ts`; `lib/features/lessons/widgets/makharij_guidance.dart` |
| Background-noise advice | `services/pronunciation/noise.py` -> `analyze_noise` |
| Takhti content and intended spoken reading | `lib/features/lessons/data/practice_catalog.dart`; the relevant Takhti content file; `lib/features/lessons/models/qaida_reading_reference.dart` |
| Study-plan generation | `lib/features/family/services/study_planner_service.dart` calls `save_study_routine`, defined in `supabase/migrations/20260905075244_learning_forecast_and_history.sql`. |
| Word completion, skipping, and revision | `lib/features/lessons/services/lesson_session_service.dart`; `lib/features/lessons/services/learner_curriculum_service.dart`; `lib/features/lessons/screens/lesson_content_screen.dart` |
| Stars, streaks, and progress | `lib/features/family/services/family_service.dart`; `lib/features/family/services/learning_history_service.dart`; reward/progress SQL migrations below |
| Login and parent access | `lib/features/auth/services/auth_service.dart`; `lib/app/auth_gate.dart`; `lib/shared/widgets/navigation/parent_access_button.dart` |
| Learner deletion and recording privacy | `lib/features/family/services/family_service.dart`; `supabase/functions/delete-learner/`; `lib/features/family/services/audio_consent_service.dart` |
| Takhtis 11 through 16 | `lib/features/lessons/data/extended_takhti_content.dart`; `lib/features/lessons/models/qaida_curriculum.dart`; `services/pronunciation/takhti_11_16_references.json` |
| Quran, dua, adhkar, and Salah guide | `lib/features/explore/screens/explore_screen.dart`; `lib/features/explore/services/explore_catalog.dart` |
| Prayer times and Qibla | `lib/features/explore/screens/prayer_screens.dart`; `lib/features/explore/services/prayer_service.dart`; `lib/features/explore/services/qibla_heading.dart` |
| Explore saved items, offline audio, and synchronization | `lib/features/explore/screens/explore_library_screen.dart`; `lib/features/explore/services/explore_audio.dart`; `lib/features/explore/services/explore_store.dart` |
| Games and reduced motion | `lib/features/explore/screens/games_screen.dart`; `lib/app/motion_preferences.dart` |

## Main assessment flow

```text
focused_practice_screen.dart                 Learner records a practice item.
  -> audio_recording_service.dart            Captures the WAV recording.
  -> lesson_assessment_service.dart          Saves the attempt/audio and invokes assess-recitation.
  -> assess-recitation/runner.ts             Claims the attempt, hashes and seals the private audio, and calls Modal.
  -> services/pronunciation/server.py        Coordinates Muaalem, Zipformer, and noise advice.
     -> evaluator.py                        Produces Muaalem phonemes and comparison evidence.
     -> zipformer.py                        Produces independent Zipformer comparison evidence.
     -> noise.py                            Produces advisory background-noise feedback.
  -> _shared/openai_decision.ts              Checks exact matches, then scores phonetic text when required.
  -> assess-recitation/assessment.ts         Converts evidence into the assessment and Makharij hints.
  -> database finalize_recitation RPC        Persists results and applies database learning/reward rules.
  -> pronunciation_result.dart               Interprets the saved result and any effective review outcome.
  -> practice_feedback_card.dart             Presents feedback to the learner.
```

If the assessment response is lost, the Flutter service can poll the attempt status and recover the saved result. The processing lease and token are used to coordinate concurrent requests and safe retries.

The dedicated pronunciation review screen uses `local_pronunciation_service.dart`, then `supabase/functions/model-pronunciation/handler.ts` and the Python service. Explicitly configured local mode calls the Python service directly.

## Database logic worth locating

These migrations are starting points for tracing database business rules. Check later migrations for the effective definition of a table, policy, or RPC.

| Migration file under `supabase/migrations/` | What to locate there |
| --- | --- |
| `20260430000000_create_family_learning_foundation.sql` | Initial family/learner persistence and access rules. |
| `20260430010000_create_study_planner.sql` | Initial routine and study-plan database structures. |
| `20260701000000_create_recitation_assessment.sql` | Initial recitation assessment persistence. |
| `20260905074831_reliable_learning_foundation.sql` | Learning reliability, practice progress, and assessment/session database foundations. |
| `20260905090341_module8_rewards.sql` | Reward ledger, daily-effort/mastery awards, streaks, and reward summaries. |
| `20260905094833_learn_revision_navigation.sql` | Learning/revision progression and related navigation data. |
| `20261007093148_remove_azure_use_modal_assessments.sql` | Switch from the earlier Azure assessment path to Modal model assessments. |
| `20261013152830_learning_reliability_and_guidance.sql` | Assessment finalization, learning summaries, completion metrics, and guidance changes. |
| `20261013163234_openai_decision_scoring.sql` | Experimental decision-score validation and score-aware result finalization. |
| `20261013184426_pronunciation_exceptions.sql` | Historical scoring exceptions retired by the 9 December migration. |
| `20261014120433_account_access_and_word_skip.sql` | Account capability checks and word-skipping database behavior. |
| `20261017091122_management_console_learning_integration.sql` | Parent-session checks and learning summaries integrated with console-managed outcomes. |
| `20261022125742_explore_personal_state.sql` | Explore personal state, bookmark and preference storage, and synchronization RPCs. |
| `20261029120440_model_inference_limits.sql` | Server-side model inference budgets and rate limits. |
| `20261029120524_recording_integrity.sql` | Sealing recordings by digest and checking the digest during finalization. |
| `20261029124842_session_checklist_safety.sql` | Lesson session and checklist consistency rules. |
| `20261029124926_tasbih_batch_deltas.sql` | Retry-safe, batched updates for the tasbih counter. |
| `20261129103618_filter_admin_operations_by_date.sql` | Date filtering for management-console operations. |
| `20261204114704_extend_takhti_curriculum.sql` | Database and catalog updates for Takhtis 11 through 16. |
| `20261205133714_align_takhti_eleven_display.sql` | Aligns stored Takhti 11 display text with the printed exercise. |
| `20261205164802_correct_takhti_eleven_and_thirteen.sql` | Updates stored targets for Takhti 11 and Takhti 13 exercises. |
| `20261209111401_simplify_console_paging_and_retire_scoring_exceptions.sql` | Adds server-side admin paging, removes temporary scoring exceptions, and hides retired exercises from revision. |

Search examples from the repository root

```powershell
rg -n 'finalize_recitation|claim_recitation' supabase/migrations
rg -n 'learner_rewards_summary|award_daily_effort|award_takhti_mastery' supabase/migrations
rg -n 'learner_curriculum|revision_items|skip_lesson_item' supabase/migrations
```

## Assessment notes

- Muaalem and Zipformer produce speech-recognition evidence. A valid exact match can pass directly. When scoring is needed, the OpenAI phonetic-similarity score uses a fixed 70 out of 100 cutoff. The learner’s configurable mastery target is a separate progress rule.
- Makharij hints map recognition differences to predefined articulation guidance. Gemini background-noise advice is advisory and separate from grading.
- The Python service supplies expected reading references for all 16 Takhtis. Flutter uses the bundled catalog and reference audio, with published curriculum and teacher audio supported through the published catalog service.
- Explore includes Quran, dua, adhkar, tasbih, Salah guidance, prayer times, Qibla, saved items, downloads, and games. The Explore catalog is bundled with the app. Supported personal records synchronize through the Explore store.
- The Next.js management console is in the sibling `../ai-qari-admin-panel/` repository. This guide covers the Flutter app, SQL, Edge Functions, and Python inference code in this repository.
- The guide describes the checked-in implementation. The currently deployed database and model-service revisions require separate verification.
