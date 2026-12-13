# Quizrena — Game State Machine & Scoring Rules

This document specifies the pure game engine lifecycle, lifeline rules, and deterministic scoring formulas implemented in:

- `lib/core/game/game_state.dart`
- `lib/core/game/game_engine.dart`
- `lib/core/game/score_calculator.dart`
- `lib/core/errors/game_state_exception.dart`
- `lib/data/models/match_answer_record.dart`
- `lib/viewmodels/game_viewmodel.dart`
- `lib/views/widgets/game_lifecycle_observer.dart`

---

## 1. Game State Machine

Each match follows a strict one-way lifecycle aligned with the `matches.status` column in `docs/schema.sql`.

```mermaid
stateDiagram-v2
    [*] --> setup
    setup --> playing : start(questions, secondsPerQuestion)\n[questions.isNotEmpty && secondsPerQuestion > 0]
    playing --> playing : submitAnswer / skipQuestion / handleTimeout\n[more questions remain]
    playing --> finished : submitAnswer / skipQuestion / handleTimeout\n[last question completed]
    playing --> finished : endGame()
    finished --> [*]
```

### Transition Matrix

| Current State | Target State | Allowed? | Trigger / Behaviour |
| --- | --- | --- | --- |
| `setup` | `playing` | Yes | `GameEngine.start(...)` with non-empty `questions` and `secondsPerQuestion > 0`. |
| `playing` | `finished` | Yes | Completing the last question (answer, skip, or timeout) or calling `endGame()`. |
| `setup` | `finished` | **No** | Throws `GameStateException` (`StateError`) without mutating state. |
| `finished` | `playing` | **No** | Throws `GameStateException` (`StateError`) without mutating state. |
| `playing` | `setup` | **No** | Throws `GameStateException` (`StateError`) without mutating state. |
| `finished` | `setup` | **No** | Throws `GameStateException` (`StateError`) without mutating state. |
| Self-transitions (`X -> X`) | — | **No** | Throws `GameStateException` (`StateError`) without mutating state. |

> **Starting a new match:** `GameViewModel.reset()` cancels any active countdown timer and instantiates a brand-new `GameEngine` starting cleanly in `setup`, preserving the strict one-way lifecycle on every `GameEngine` instance.

### State-Guarded Actions

Actions `submitAnswer`, `handleTimeout`, `useFiftyFifty`, and `skipQuestion` are only valid in `GameState.playing`. Invoking any of them in `setup` or `finished` throws `GameStateException` without modifying score, streak, lifelines, or answer records.

---

## 2. Lifelines (Per Game Session, Per Player)

| Lifeline | Uses per Game per Player | Valid State | Effect |
| --- | --- | --- | --- |
| **50/50** (`useFiftyFifty`) | 1 | `playing` (current question has >= 2 wrong options) | Removes **2 wrong options**, keeping the correct answer and 1 wrong option in their original shuffled order. Records `usedFiftyFifty = true` on that question's `MatchAnswerRecord` and marks `used_fifty_fifty = 1` for the active player (`match_participants`). Submitting a removed option or using 50/50 a second time throws `GameStateException`. |
| **Skip** (`skipQuestion`) | 1 | `playing` | Records `MatchAnswerRecord` with `chosenAnswer = null`, `isCorrect = false`, `wasSkipped = true`, `pointsEarned = 0` (and `usedFiftyFifty = true` if 50/50 was also used on that question) and marks `used_skip = 1` for the active player (`match_participants`); resets `currentStreak` to `0`; advances to the next question (or `finished` on the last question). Using Skip a second time throws `GameStateException`. |

- **Per-player isolation:** In multi-player modes (`playerCount > 1`), each player seat tracks its own `isFiftyFiftyAvailable` and `isSkipAvailable` flags independently via `setActivePlayer(playerIndex)` and serializes to `match_participants.used_fifty_fifty` / `used_skip` via `participantLifelinesDbMap()`.
- **Rotation safety:** Both eliminated options and disabled lifeline buttons live in `GameViewModel` (`eliminatedOptions`, `isFiftyFiftyAvailable`, `isSkipAvailable`), so rotating the device preserves them.

---

## 3. Scoring System (`ScoreCalculator`)

### Constants

| Constant | Value | Description |
| --- | --- | --- |
| `baseCorrectPoints` | `100` | Base points for a correct answer |
| `incorrectPoints` | `0` | Points for a wrong answer, timeout, or skip |
| `maxTimeBonus` | `50` | Maximum speed bonus for an instant correct answer |
| `streakBonusStep` | `20` | Extra points per consecutive correct answer after the 1st |
| `maxStreakBonus` | `100` | Maximum per-question streak bonus (reached at streak `6+`) |

### Formulas

For each evaluated question with total duration $T = \text{totalQuestionSeconds} > 0$, remaining time $r = \text{remainingSeconds}$, and pre-question streak $s = \text{currentStreak}$:

1. **Base Points**
   $$\text{basePoints} = \begin{cases} 100 & \text{if correct} \\ 0 & \text{if wrong, timed out, or skipped} \end{cases}$$

2. **Time Bonus**
   $$\text{timeBonus} = \begin{cases} \operatorname{clamp}\!\left(\operatorname{round}\!\left(50 \times \dfrac{r}{T}\right),\ 0,\ 50\right) & \text{if correct} \\ 0 & \text{if wrong, timed out, or skipped} \end{cases}$$

3. **Streak Update & Streak Bonus**
   $$s_{\text{new}} = \begin{cases} s + 1 & \text{if correct} \\ 0 & \text{if wrong, timed out, or skipped} \end{cases}$$

   $$\text{streakBonus} = \begin{cases} \min\!\left(100,\ 20 \times (s_{\text{new}} - 1)\right) & \text{if correct and } s_{\text{new}} \ge 1 \\ 0 & \text{otherwise} \end{cases}$$

   - Streak `1` → `+0`
   - Streak `2` → `+20`
   - Streak `3` → `+40`
   - Streak `4` → `+60`
   - Streak `5` → `+80`
   - Streak `6+` → `+100` (capped)
   - `maxStreak` is updated via `max(maxStreak, newStreak)` and is never decremented on reset.

4. **Total Points Earned**
   $$\text{pointsEarned} = \text{basePoints} + \text{timeBonus} + \text{streakBonus}$$

   Maximum possible score on a single question: `100 + 50 + 100 = 250` points (instant answer at streak `6+`).

---

## 4. Worked Numerical Examples

All examples below use the default timer of **$T = 15$ seconds per question**.

### Example 1: Fast Streak (3 Consecutive Fast Correct Answers)

| Question | Elapsed / Remaining | Outcome | Base | Time Bonus | New Streak | Streak Bonus | Question Total | Cumulative Score |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Q1 | `0s` / `15s` | Correct | `100` | `round(50 × 15/15) = 50` | `1` | `20 × (1 − 1) = 0` | **`150`** | **`150`** |
| Q2 | `3s` / `12s` | Correct | `100` | `round(50 × 12/15) = 40` | `2` | `20 × (2 − 1) = 20` | **`160`** | **`310`** |
| Q3 | `2s` / `13s` | Correct | `100` | `round(50 × 13/15) = 43` | `3` | `20 × (3 − 1) = 40` | **`183`** | **`493`** |

- Final state after Q3: `score = 493`, `currentStreak = 3`, `maxStreak = 3`, `totalTimeTaken = 5s`.

### Example 2: Slow Correct Answers (Mid-Timer & Deadline Boundary)

Starting a fresh session (`score = 0`, `currentStreak = 0`, $T = 15\text{s}$):

| Question | Elapsed / Remaining | Outcome | Base | Time Bonus | New Streak | Streak Bonus | Question Total | Cumulative Score |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Q1 | `8s` / `7s` | Correct | `100` | `round(50 × 7/15) = 23` | `1` | `0` | **`123`** | **`123`** |
| Q2 | `15s` / `0s` | Correct (at deadline) | `100` | `round(50 × 0/15) = 0` | `2` | `20 × (2 − 1) = 20` | **`120`** | **`243`** |

- Even with `0s` remaining, a correct answer still earns the `100` base points plus any earned streak bonus, with `0` time bonus. (With `currentStreak = 0`, a deadline correct answer earns `100 + 0 + 0 = 100` points.)

### Example 3: Streak Reset on Wrong Answer, Skip, and Timeout

Continuing from Example 1 (`score = 493`, `currentStreak = 3`, `maxStreak = 3`, $T = 15\text{s}$):

| Question | Elapsed / Remaining | Outcome | Base | Time Bonus | New Streak (`maxStreak`) | Streak Bonus | Question Total | Cumulative Score |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Q4 | `4s` / `11s` | Wrong answer | `0` | `0` | `0` (`3`) | `0` | **`0`** | **`493`** |
| Q5 | `6s` / `9s` | Correct | `100` | `round(50 × 9/15) = 30` | `1` (`3`) | `0` | **`130`** | **`623`** |
| Q6 | `5s` / `10s` | Skipped (lifeline) | `0` | `0` | `0` (`3`) | `0` | **`0`** | **`623`** |
| Q7 | `15s` / `0s` | Timed out | `0` | `0` | `0` (`3`) | `0` | **`0`** | **`623`** |

- Key takeaways:
  - Q4 (wrong answer) awards `0` points (even with `11s` left) and resets `currentStreak` from `3` to `0`, while `maxStreak` stays `3`.
  - Q5 starts a new streak at `1` (`+0` streak bonus).
  - Q6 (Skip) records `chosenAnswer = null`, `wasSkipped = true`, `timeTakenSeconds = 5`, awards `0` points, consumes the Skip lifeline, and resets `currentStreak` back to `0`.
  - Q7 (Timeout) records `chosenAnswer = null`, `wasSkipped = false`, `wasTimedOut = true`, `timeTakenSeconds = 15`, awards `0` points, and ensures `currentStreak = 0`.

---

## 5. Countdown Timer & Lifecycle Policy

### Timestamp-Anchored Timing & Rotation Safety

- Rather than decrementing an integer counter on each tick (which drifts under frame jank or resets if a widget rebuilds), `GameViewModel` anchors every question to:
  - `_questionStartedAt` (from an injectable `DateTime Function() clock`, defaulting to `DateTime.now`), and
  - `_elapsedBeforePause` (active time accumulated before any pause).
- Active elapsed time is computed dynamically as:
  $$\text{elapsed} = \min\!\left(T,\ \text{elapsedBeforePause} + \max\!\left(0,\ \text{clock}() - \text{questionStartedAt}\right)\right)$$
  and remaining time is $\text{remaining} = \max(0,\ T - \text{elapsed})$, with `remainingSeconds = ceil(remainingMs / 1000)`.
- Because `GameViewModel` lives in `Provider` above the Question screen and owns both the timer anchor and transient selection state (`selectedOption`), **rotating the device (portrait ↔ landscape) rebuilds the UI without pausing, resetting, or drifting the countdown**, and preserves the active question index, remaining time, score, lifelines, pre-shuffled options, and highlighted selection.

### Background Pause / Resume Policy

- **Policy:** The countdown **pauses whenever the app leaves the foreground** (`AppLifecycleState.inactive`, `hidden`, or `paused`) so players are not unfairly penalized by incoming calls, system dialogs, or notifications, and **resumes from the exact remaining time** when the app returns (`AppLifecycleState.resumed`).
- **Mechanism:**
  - `pauseTimer()` freezes `_elapsedBeforePause` up to `clock()`, clears `_questionStartedAt`, cancels the periodic ticker, and sets `isPaused = true`.
  - `resumeTimer()` sets `_questionStartedAt = clock()`, clears `isPaused`, immediately checks if remaining time is already `<= 0` (triggering timeout if so), and restarts the periodic ticker.
  - `GameLifecycleObserver` (`WidgetsBindingObserver`) wires these lifecycle states to `GameViewModel` without reacting to `didChangeMetrics`, ensuring screen rotation never pauses or resets the timer.

### Timeout Auto-Advance

- Whenever remaining duration reaches `0` (on a periodic tick or immediately upon resume), `GameViewModel`:
  1. Cancels the active ticker immediately to prevent double-firing.
  2. Clears any transient `selectedOption`.
  3. Records the question via `GameEngine.handleTimeout()` as unanswered/timed out (`chosenAnswer = null`, `isCorrect = false`, `wasTimedOut = true`, `pointsEarned = 0`, `timeTakenSeconds = secondsPerQuestion`, `currentStreak = 0`).
  4. Resets `_questionStartedAt` and `_elapsedBeforePause` for the next question (or transitions to `GameState.finished` on the final question) and notifies listeners.
