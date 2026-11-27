import 'package:flutter/material.dart';

/// Hand-tuned Material 3 color schemes and domain-specific semantic colors
/// for Quizrena.
///
/// Seed palette:
/// - **Primary**: vibrant indigo/violet — primary actions, active states,
///   selected categories.
/// - **Secondary**: amber/gold — streaks, leaderboards, rewards.
/// - **Tertiary**: teal — custom packs, informational accents.
///
/// Every foreground/background pairing below is checked to meet WCAG AA
/// (4.5:1 for text, 3:1 for large text and icons) in both modes.
class AppColors {
  AppColors._();

  /// Light [ColorScheme].
  static const ColorScheme lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF6C4EE0),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE6DEFF),
    onPrimaryContainer: Color(0xFF22005D),
    secondary: Color(0xFF7A5900),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFFFE08D),
    onSecondaryContainer: Color(0xFF241A00),
    tertiary: Color(0xFF00695C),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFA7F0DF),
    onTertiaryContainer: Color(0xFF00201A),
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF410002),
    surface: Color(0xFFFDF8FF),
    onSurface: Color(0xFF1B1B21),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF7F2FA),
    surfaceContainer: Color(0xFFF1ECF6),
    surfaceContainerHigh: Color(0xFFECE6F1),
    surfaceContainerHighest: Color(0xFFE6E0EB),
    onSurfaceVariant: Color(0xFF47464F),
    outline: Color(0xFF777680),
    outlineVariant: Color(0xFFC8C5D0),
    inverseSurface: Color(0xFF303036),
    onInverseSurface: Color(0xFFF2EFF4),
    inversePrimary: Color(0xFFC7BDFF),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
  );

  /// Dark [ColorScheme].
  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFC7BDFF),
    onPrimary: Color(0xFF321BA0),
    primaryContainer: Color(0xFF4B34B4),
    onPrimaryContainer: Color(0xFFE6DEFF),
    secondary: Color(0xFFE0C36A),
    onSecondary: Color(0xFF3E2E00),
    secondaryContainer: Color(0xFF5A4300),
    onSecondaryContainer: Color(0xFFFFDF9E),
    tertiary: Color(0xFF82D5C5),
    onTertiary: Color(0xFF00382F),
    tertiaryContainer: Color(0xFF005044),
    onTertiaryContainer: Color(0xFFA2F0E0),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF131318),
    onSurface: Color(0xFFE5E1E9),
    surfaceContainerLowest: Color(0xFF0E0E13),
    surfaceContainerLow: Color(0xFF1B1B20),
    surfaceContainer: Color(0xFF201F25),
    surfaceContainerHigh: Color(0xFF2A292F),
    surfaceContainerHighest: Color(0xFF35343A),
    onSurfaceVariant: Color(0xFFC8C5D0),
    outline: Color(0xFF928F9A),
    outlineVariant: Color(0xFF47464F),
    inverseSurface: Color(0xFFE5E1E9),
    onInverseSurface: Color(0xFF303036),
    inversePrimary: Color(0xFF6C4EE0),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
  );

  /// Domain-specific semantic colors, light mode.
  static const QuizSemanticColors lightSemantic = QuizSemanticColors(
    correctAnswer: Color(0xFF188038),
    onCorrectAnswer: Color(0xFFFFFFFF),
    wrongAnswer: Color(0xFFBA1A1A),
    onWrongAnswer: Color(0xFFFFFFFF),
    streakHighlight: Color(0xFFFFB300),
    timerWarning: Color(0xFFB45309),
  );

  /// Domain-specific semantic colors, dark mode.
  static const QuizSemanticColors darkSemantic = QuizSemanticColors(
    correctAnswer: Color(0xFF89D991),
    onCorrectAnswer: Color(0xFF003914),
    wrongAnswer: Color(0xFFFFB4AB),
    onWrongAnswer: Color(0xFF690005),
    streakHighlight: Color(0xFF5A4300),
    timerWarning: Color(0xFFFFB59B),
  );
}

/// [ThemeExtension] carrying trivia-domain colors that have no home in the
/// standard [ColorScheme]: answer feedback, streak highlights and timer
/// warnings.
///
/// Registered for both light and dark themes in `AppTheme`; access it with:
/// ```dart
/// final QuizSemanticColors semantic =
///     Theme.of(context).extension<QuizSemanticColors>()!;
/// ```
@immutable
class QuizSemanticColors extends ThemeExtension<QuizSemanticColors> {
  /// Creates a semantic color set. All pairings must keep WCAG AA contrast.
  const QuizSemanticColors({
    required this.correctAnswer,
    required this.onCorrectAnswer,
    required this.wrongAnswer,
    required this.onWrongAnswer,
    required this.streakHighlight,
    required this.timerWarning,
  });

  /// Fill color for correct-answer feedback (badge, tile highlight).
  final Color correctAnswer;

  /// Text/icon color on top of [correctAnswer].
  final Color onCorrectAnswer;

  /// Fill color for wrong-answer feedback (badge, tile highlight).
  final Color wrongAnswer;

  /// Text/icon color on top of [wrongAnswer].
  final Color onWrongAnswer;

  /// Streak/leaderboard highlight. Container-style gold: pair it with
  /// `colorScheme.onSecondaryContainer` for AA contrast in both modes.
  final Color streakHighlight;

  /// Timer text/icon color when the countdown is nearly out.
  final Color timerWarning;

  @override
  QuizSemanticColors copyWith({
    Color? correctAnswer,
    Color? onCorrectAnswer,
    Color? wrongAnswer,
    Color? onWrongAnswer,
    Color? streakHighlight,
    Color? timerWarning,
  }) {
    return QuizSemanticColors(
      correctAnswer: correctAnswer ?? this.correctAnswer,
      onCorrectAnswer: onCorrectAnswer ?? this.onCorrectAnswer,
      wrongAnswer: wrongAnswer ?? this.wrongAnswer,
      onWrongAnswer: onWrongAnswer ?? this.onWrongAnswer,
      streakHighlight: streakHighlight ?? this.streakHighlight,
      timerWarning: timerWarning ?? this.timerWarning,
    );
  }

  @override
  QuizSemanticColors lerp(QuizSemanticColors? other, double t) {
    if (other == null) {
      return this;
    }
    return QuizSemanticColors(
      correctAnswer: Color.lerp(correctAnswer, other.correctAnswer, t)!,
      onCorrectAnswer: Color.lerp(onCorrectAnswer, other.onCorrectAnswer, t)!,
      wrongAnswer: Color.lerp(wrongAnswer, other.wrongAnswer, t)!,
      onWrongAnswer: Color.lerp(onWrongAnswer, other.onWrongAnswer, t)!,
      streakHighlight: Color.lerp(streakHighlight, other.streakHighlight, t)!,
      timerWarning: Color.lerp(timerWarning, other.timerWarning, t)!,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is QuizSemanticColors &&
        other.correctAnswer == correctAnswer &&
        other.onCorrectAnswer == onCorrectAnswer &&
        other.wrongAnswer == wrongAnswer &&
        other.onWrongAnswer == onWrongAnswer &&
        other.streakHighlight == streakHighlight &&
        other.timerWarning == timerWarning;
  }

  @override
  int get hashCode => Object.hash(
        correctAnswer,
        onCorrectAnswer,
        wrongAnswer,
        onWrongAnswer,
        streakHighlight,
        timerWarning,
      );
}
