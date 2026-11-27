# Quizrena — Theming & Design Token Style Guide

Every color, text style, radius and spacing value in the app comes from the
theme. This guide shows what to use and what reviewers reject. Token
definitions live in `lib/core/theme/` and `lib/core/constants/`.

## 1. Golden rule (PR blocker)

> **Zero hard-coded colors or text styles inside widgets.** Any `Color(0x…)`,
> `Colors.*` or raw `TextStyle(...)` in `lib/views/**`, `lib/viewmodels/**`
> or `lib/main.dart` is an automatic request-changes. The only files allowed
> to define raw colors/styles are the token files under `lib/core/theme/`.

Allowed sources, in this order:

| Need | Use |
|------|-----|
| Any color | `Theme.of(context).colorScheme.<role>` |
| Any text style | `Theme.of(context).textTheme.<style>` (`.copyWith(color: …)` if needed) |
| Answer / streak / timer colors | `Theme.of(context).extension<QuizSemanticColors>()!` |
| Padding / gaps | `AppSpacing.*` |
| Corner radii | `AppSpacing.radius*` |

### Before (rejected)

```dart
Container(
  padding: EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: Colors.green,
    borderRadius: BorderRadius.circular(24),
  ),
  child: Text(
    'Correct!',
    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
  ),
)
```

### After (approved)

```dart
final QuizSemanticColors semantic = Theme.of(context).extension<QuizSemanticColors>()!;
Container(
  padding: AppSpacing.cardPadding,
  decoration: BoxDecoration(
    color: semantic.correctAnswer,
    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
  ),
  child: Text(
    'Correct!',
    style: Theme.of(context)
        .textTheme
        .labelLarge
        ?.copyWith(color: semantic.onCorrectAnswer),
  ),
)
```

## 2. Color roles (`ColorScheme`)

| Role | Meaning in Quizrena |
|------|---------------------|
| `primary` / `onPrimary` | Vibrant indigo-violet: primary buttons, active states, selected category |
| `primaryContainer` / `onPrimaryContainer` | Selected chips, banners, tonal highlights |
| `secondary` / `secondaryContainer` | Amber/gold: streaks, leaderboards, rewards |
| `tertiary` / `tertiaryContainer` | Teal: custom packs, informational accents |
| `error` / `errorContainer` | Validation and failure states |
| `surface`, `surfaceContainerLow/…/Highest` | Backgrounds, cards, inputs (never plain white/black) |
| `onSurface`, `onSurfaceVariant` | Primary and muted text |
| `outline`, `outlineVariant` | Borders, dividers |
| `inverseSurface`, `onInverseSurface` | Snackbars |

```dart
final ColorScheme scheme = Theme.of(context).colorScheme;
```

## 3. `QuizSemanticColors` (trivia domain)

Never use raw green/red/amber for answer feedback — these roles flip with
the theme and keep WCAG AA contrast in both modes:

```dart
final QuizSemanticColors semantic = Theme.of(context).extension<QuizSemanticColors>()!;
```

| Field | Use |
|-------|-----|
| `correctAnswer` / `onCorrectAnswer` | Correct-answer badge/tile background + its label/icon |
| `wrongAnswer` / `onWrongAnswer` | Wrong-answer badge/tile background + its label/icon |
| `streakHighlight` | Streak/leaderboard badge background — pair the foreground with `colorScheme.onSecondaryContainer` (AA-verified in both modes) |
| `timerWarning` | Timer text/icon color when the countdown is nearly out |

## 4. Typography (`TextTheme`)

```dart
final TextTheme textTheme = Theme.of(context).textTheme;
Text('…', style: textTheme.titleMedium);
```

| Style | Typical Quizrena use |
|-------|----------------------|
| `displayLarge/Medium/Small` | Score celebrations, big numbers on the results screen |
| `headlineMedium/Small` | Screen titles |
| `titleLarge` | AppBar titles |
| `titleMedium/Small` | Section headers, card titles |
| `bodyLarge/Medium` | Questions, answers, default text (`bodyMedium` is the default) |
| `bodySmall` | Captions, helper text |
| `labelLarge` | Buttons, chips, badges |
| `labelMedium/Small` | Small labels, metadata |

Adjust with `.copyWith(color: …, fontWeight: …)` only — never replace a
style with a raw `TextStyle`.

## 5. Spacing & radii (`AppSpacing`)

| Token | Value | Use |
|-------|-------|-----|
| `AppSpacing.xs / sm / md / lg / xl / xxl` | 4 / 8 / 16 / 24 / 32 / 48 | All gaps and paddings |
| `AppSpacing.pagePadding` | 16 all around | Screen/body padding |
| `AppSpacing.cardPadding` | 16 all around | Card/list item interiors |
| `AppSpacing.buttonPadding` | 24 h × 12 v | Full-width buttons |
| `AppSpacing.badgePadding` | 16 h × 4 v | Pills and badges |
| `AppSpacing.radiusSm / Md / Lg` | 8 / 12 / 16 | Inputs & tags / buttons & snackbars / cards & dialogs |
| `AppSpacing.radiusFull` | 999 | Pill chips & badges |

No literal `EdgeInsets.all(16)` or `BorderRadius.circular(12)`.

## 6. Adding a new token

1. Domain color → add a field to `QuizSemanticColors` (`lib/core/theme/app_colors.dart`),
   including `copyWith` + `lerp`, and pick values for **both** light and dark
   palettes (verify AA contrast).
2. Component default (e.g. a dialog look) → add the component theme in
   `lib/core/theme/app_theme.dart`.
3. New spacing value → extend `AppSpacing`, then use it everywhere.

Both themes must stay in sync — every token has a light **and** a dark value.
