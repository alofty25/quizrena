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
| `test/widget/sync_status_banner_test.dart` | `Home shows waiting scores and retries on tap`, `Home shows it on a tablet in the dark theme`, `Results shows waiting scores and retries on tap`, `Results shows it on a tablet in the dark theme`, `Results starts a sync after saving the match` |
| `test/widget/rotation_timer_widget_test.dart` | `preserves remaining time, score, selected answer, and question index across portrait -> landscape rotation`, `GameLifecycleObserver pauses timer when backgrounded and resumes with exact remaining time` |

## 3. Unit Tests (`test/unit/`)

- `adaptive_difficulty_test.dart`: XGBoost difficulty model, rule transitions, repository, and game setup integration.
- `database/app_database_test.dart`, `database/database_lifecycle_test.dart`, `database/plain_database_test.dart`: Encrypted SQLite schema, DAOs, foreign keys, lifecycle locking.
- `score_calculator_test.dart`:
  - `awards 100 base + 50 max time bonus when answered at 0s elapsed`
  - `awards proportional rounded time bonus mid-timer`
  - `awards 0 time bonus at the deadline (remainingSeconds == 0)`
  - `clamps out-of-range remainingSeconds to [0, 50]`
  - `awards 0 total points for wrong answer regardless of time left`
  - `awards 0 total points on timeout (remainingSeconds == 0, wrong)`
  - `rejects invalid totalQuestionSeconds and negative streak`
  - `increments streak bonus by +20 per consecutive correct up to +100`
  - `matches worked examples documented in docs/scoring_rules.md`
  - `computes time bonus proportionally for custom question durations and returns 0 when wrong`
  - `calculateStreakBonus handles wrong answers, caps at 100, and rejects negative values`
  - `ScoreBreakdown supports value equality, hashCode, and toString`
  - `counts consecutive days ending today and deduplicates same-day matches`
  - `keeps streak alive when played yesterday but not yet today`
  - `returns 0 when history is empty or last play was two days ago`
- `game_engine_test.dart`:
  - `starts in setup and transitions setup -> playing -> finished`
  - `allows explicit playing -> finished via endGame()`
  - `rejects starting with empty questions or non-positive timer`
  - `rejects setup -> finished without mutating state`
  - `rejects playing -> setup and playing -> playing`
  - `rejects finished -> playing and finished -> setup`
  - `rejects gameplay actions while in setup or finished`
  - `GameState.canTransitionTo enforces strict one-way lifecycle matrix`
  - `transitionTo rejects setup -> playing and allows playing -> finished`
  - `rejects invalid playerCount and unknown chosenOption without mutating state`
  - `50/50 always leaves correct answer + 1 wrong option over 150 random runs and blocks reuse`
  - `per-player lifelines isolate 50/50 and Skip between players and map to DB flags`
  - `50/50 rejects boolean question without consuming lifeline`
  - `50/50 followed by remaining wrong answer or timeout preserves usedFiftyFifty and clears eliminated options`
  - `Skip advances question, records skipped, awards 0, resets streak, blocks reuse`
  - `Skip on the last question transitions to finished`
  - `timeout resets streak, records full elapsed time, awards 0`
  - `rotates turns round-robin across 3 players on answers, skips, and timeouts`
  - `preserves seat order on score ties in 4-player pass-and-play`
  - `validates playerNames uniqueness, non-blank entries, and playerCount consistency`
- `game_viewmodel_test.dart`:
  - `tracks score, streaks, lifelines, time, and records accurately`
  - `timeout auto-advances mid-game, resets streak, and finishes on last`
  - `pausing at t=4s, waiting 30s in background, and resuming keeps 11s left and expires after 11s active`
  - `preserves sub-second accuracy across multiple pause/resume cycles`
  - `resumeTimer immediately triggers timeout if already expired`
  - `pauseTimer and resumeTimer are idempotent and safe outside playing`
  - `preserves selectedOption until advance and validates against 50/50`
  - `50/50 clears selectedOption if the highlighted option was eliminated`
  - `reset cancels timers, clears selection/pause, and allows a new match`
  - `rejects invalid operations without mutating ViewModel state`
  - `endGame cancels active timer, clears selection, and keeps recorded score`
  - `advances activePlayerName and resets countdown between player turns`
  - `setActivePlayer updates active seat and notifies listeners`
- `match_repository_test.dart`:
  - `saves finished solo match, answers, and enqueues pending leaderboard score`
  - `returns history newest-first across multiple solo games`
  - `two matches finished at the same moment get different ids`
  - `saves the first attempt and queues its result`
  - `a second attempt does not change the recorded result`
  - `two attempts saved at the same time keep one`
  - `another player on this phone has their own first attempt`
  - `another challenge counts separately`
  - `rejects invalid question counts outside [5, 50]`
  - `isoWeekKey formats standard and year-boundary UTC dates accurately`
- `firestore_score_data_source_test.dart` (the real upload code against `fake_cloud_firestore`):
  - `uploading the same score twice leaves one entry`
  - `a retry does not change the saved score`
  - `forcing a queued score to upload again leaves one entry`
  - `never replaces a score of another player`
  - `a lower or equal score does not replace it`
  - `a higher score replaces it`
  - `every player and week has its own best score`
  - `a second attempt does not change the result`
  - `every player has their own result`
  - `challenge scores stay off the leaderboards`
  - `a saved challenge match is uploaded through the queue`
  - `saves what the leaderboards need`
  - `an unreachable server is a connection error`
  - `a refused write is not a connection error`
- `score_sync_repository_test.dart` (in-memory SQLite, fake Firestore):
  - `uploads the oldest score first and marks it submitted`
  - `keeps the best score of the week`
  - `guests and other accounts stay queued`
  - `a connection error stops the run and keeps the scores`
  - `a refused score does not block the next one`
  - `a failed score waits its turn unless told to ignore it`
  - `a failed score is due again after the wait`
  - `the wait doubles up to 15 minutes`
  - `never uploads the name stored with the match`
  - `nicknames keep to 3-15 characters`
  - `a score queued before the app was killed is still uploaded`
  - `a score is not counted twice if the app closes mid-upload`
- `sync_view_model_test.dart` (fake connectivity and Firestore):
  - `uploads on app start`
  - `offline scores wait, then upload when the connection returns`
  - `a reconnect does not wait for the backoff`
  - `retryNow does not wait for the backoff`
  - `uploads after login, and only that player's scores`
  - `signing out hides the waiting scores`
  - `uploads when the app is resumed`
  - `a locked database stops the sync without an error`
  - `a resume during a run that fails is not lost`
  - `a failed score is retried when its wait is over`
  - `calls during an upload share one run and miss no score`
- `score_upload_test.dart`, `connectivity_service_test.dart`, `uuid_test.dart`, `auth_session_viewmodel_test.dart`: weekly best rule, online check, id format, nickname never falls back to the email.
- `tts_service_test.dart`: `QuestionSpeechFormatter`, `SettingsViewModel`, `FlutterTtsService`.
- `voice_answer_parser_test.dart`, `speech_recognition_service_test.dart`: Voice answer parser phrasings/ambiguity/no-match, speech & microphone permission wrappers.

## 4. Integration Tests (`integration_test/`)

| File | Test Case Names |
|------|-----------------|
| `integration_test/solo_game_flow_test.dart` | `solo game with mocked API answers all questions, saves result in history, and queues score for leaderboard`, `solo game offline with cached questions completes and saves result in history and leaderboard queue` |
