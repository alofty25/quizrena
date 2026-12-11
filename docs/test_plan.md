# Quizrena Test Plan

## 1. Main Workflow Widget Tests (`test/widget/main_workflows_test.dart`)

| Area | Test Case Name |
|------|----------------|
| Home | `home switches between phone list and tablet grid at breakpoint` |
| Home | `home navigates to leaderboard, packs, settings, and setup` |
| Game Setup | `game setup shows empty and duplicate player validation errors` |
| Game Setup | `game setup switches to two-pane layout at tablet breakpoint` |
| Question | `question switches 1-column to 2x2 grid at tablet breakpoint` |
| Question | `question lifelines 50/50, Skip, and mocked Mic work` |
| Results | `results switches layout at tablet breakpoint and shows actions` |
| Auth | `login validates email/password, toggles obscure text, navigates` |
| Auth | `register and forgot password validate form inputs` |
| Theme | `toggling light/dark changes active theme and restores saved choice` |

## 2. Screen & Feature Widget Tests

| File | Test Case Names |
|------|-----------------|
| `test/widget/navigation_test.dart` | `splash moves to login after two seconds`, `empty login shows validation errors`, `continue as guest goes to home`, `home game mode cards open game setup`, `home opens question packs`, `question opens results once the answer is revealed` |
| `test/widget/question_screen_test.dart` | `uses one column on a phone in portrait`, `uses a 2x2 grid on ...`, `does not overflow on ...`, `builds in dark mode`, `select, reveal wrong, then reset`, `50/50 removes two wrong answers` |
| `test/widget/results_screen_test.dart` | `phone shows summary and review in one column`, `tablet shows summary and review side by side`, `scrolls to question 50 without errors`, `ranking ends up in score order`, `fireworks play once the winner is revealed`, `solo mode hides the ranking`, `dark theme builds without errors`, `each answer state shows its icon` |
| `test/widget/question_packs_screen_test.dart` | `phone shows the list, then the editor on tap`, `tablet shows list and editor side by side`, `shared tab lists packs from friends`, `adds a question once one answer is marked correct`, `unsaved text survives rotation`, `saving a new pack adds it to the list`, `deleting asks first, then removes the pack`, `dark theme builds without errors` |
| `test/widget/settings_screen_test.dart` | `toggling Auto-read questions updates viewmodel and persists`, `builds cleanly in dark theme`, `HomeScreen settings icon opens SettingsScreen`, `ProfileTab settings entry opens SettingsScreen` |
| `test/widget/question_tts_test.dart` | `reads question and A..D options in stable shuffled order when auto-read is on`, `does not speak when auto-read setting is off`, `stops speaking immediately when an answer is chosen`, `stops speaking immediately when player skips or leaves`, `does not re-read on rotation and reads when question updates` |
| `test/widget/question_voice_test.dart` | `saying "option B" selects the second option and stops TTS`, `saying the answer text selects the matching option in shuffled order`, `shows friendly retry prompt when spoken input is not understood`, `shows microphone explanation dialog before requesting denied permission`, `prompts to open settings when microphone permission is permanently denied`, `cancels active listening when leaving the screen` |
| `test/widget/rotation_timer_widget_test.dart` | `preserves remaining time, score, selected answer, and question index across portrait -> landscape rotation`, `GameLifecycleObserver pauses timer when backgrounded and resumes with exact remaining time` |

## 3. Unit Tests (`test/unit/`)

- `adaptive_difficulty_test.dart`: XGBoost difficulty model, rule transitions, repository, and game setup integration.
- `database/app_database_test.dart`, `database/database_lifecycle_test.dart`, `database/plain_database_test.dart`: Encrypted SQLite schema, DAOs, foreign keys, lifecycle locking.
- `game_engine_test.dart`, `game_viewmodel_test.dart`, `score_calculator_test.dart`: Game state machine, scoring, countdown timer, lifelines.
- `tts_service_test.dart`: `QuestionSpeechFormatter`, `SettingsViewModel`, `FlutterTtsService`.
- `voice_answer_parser_test.dart`, `speech_recognition_service_test.dart`: Voice answer parser phrasings/ambiguity/no-match, speech & microphone permission wrappers.
