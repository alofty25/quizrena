import 'package:flutter/material.dart';

/// Colors of the Qiri support chat, taken from Qiri's character sheet:
/// a night-purple page, lavender bubbles and glowing violet accents.
///
/// The page keeps this look in light and dark mode, like the artwork.
/// Read it with `Theme.of(context).extension<QiriChatColors>()!`.
@immutable
class QiriChatColors extends ThemeExtension<QiriChatColors> {
  const QiriChatColors({
    required this.backgroundTop,
    required this.backgroundBottom,
    required this.glow,
    required this.onBackground,
    required this.onBackgroundMuted,
    required this.qiriBubble,
    required this.onQiriBubble,
    required this.userBubble,
    required this.onUserBubble,
    required this.chip,
    required this.chipBorder,
    required this.onChip,
    required this.input,
    required this.onInput,
    required this.inputHint,
    required this.panel,
    required this.online,
    required this.offline,
  });

  /// The same night look is used for both theme modes.
  static const QiriChatColors night = QiriChatColors(
    backgroundTop: Color(0xFF2E2266),
    backgroundBottom: Color(0xFF16113A),
    glow: Color(0xFF9D7BFF),
    onBackground: Color(0xFFF4F0FF),
    onBackgroundMuted: Color(0xFFC9BEF5),
    qiriBubble: Color(0xFFEFEAFF),
    onQiriBubble: Color(0xFF2A2152),
    userBubble: Color(0xFF7458EA),
    onUserBubble: Color(0xFFFFFFFF),
    chip: Color(0xFF3B2D80),
    chipBorder: Color(0xFFA58FFA),
    onChip: Color(0xFFF1ECFF),
    input: Color(0xFFF1ECFF),
    onInput: Color(0xFF2A2152),
    inputHint: Color(0xFF63589C),
    panel: Color(0xFF3B2D80),
    online: Color(0xFF7EE8B0),
    offline: Color(0xFFA39CC4),
  );

  /// Page gradient, top to bottom.
  final Color backgroundTop;
  final Color backgroundBottom;

  /// Soft violet glow around Qiri, the send button and the input.
  final Color glow;

  /// Text and icons on the page background.
  final Color onBackground;
  final Color onBackgroundMuted;

  final Color qiriBubble;
  final Color onQiriBubble;
  final Color userBubble;
  final Color onUserBubble;

  /// Suggestion chips: outlined pills like in the artwork.
  final Color chip;
  final Color chipBorder;
  final Color onChip;

  /// The pill text field.
  final Color input;
  final Color onInput;
  final Color inputHint;

  /// Card behind "Qiri is sleeping at the moment".
  final Color panel;

  /// Status dot.
  final Color online;
  final Color offline;

  @override
  QiriChatColors copyWith({
    Color? backgroundTop,
    Color? backgroundBottom,
    Color? glow,
    Color? onBackground,
    Color? onBackgroundMuted,
    Color? qiriBubble,
    Color? onQiriBubble,
    Color? userBubble,
    Color? onUserBubble,
    Color? chip,
    Color? chipBorder,
    Color? onChip,
    Color? input,
    Color? onInput,
    Color? inputHint,
    Color? panel,
    Color? online,
    Color? offline,
  }) {
    return QiriChatColors(
      backgroundTop: backgroundTop ?? this.backgroundTop,
      backgroundBottom: backgroundBottom ?? this.backgroundBottom,
      glow: glow ?? this.glow,
      onBackground: onBackground ?? this.onBackground,
      onBackgroundMuted: onBackgroundMuted ?? this.onBackgroundMuted,
      qiriBubble: qiriBubble ?? this.qiriBubble,
      onQiriBubble: onQiriBubble ?? this.onQiriBubble,
      userBubble: userBubble ?? this.userBubble,
      onUserBubble: onUserBubble ?? this.onUserBubble,
      chip: chip ?? this.chip,
      chipBorder: chipBorder ?? this.chipBorder,
      onChip: onChip ?? this.onChip,
      input: input ?? this.input,
      onInput: onInput ?? this.onInput,
      inputHint: inputHint ?? this.inputHint,
      panel: panel ?? this.panel,
      online: online ?? this.online,
      offline: offline ?? this.offline,
    );
  }

  @override
  QiriChatColors lerp(QiriChatColors? other, double t) {
    if (other == null) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return QiriChatColors(
      backgroundTop: mix(backgroundTop, other.backgroundTop),
      backgroundBottom: mix(backgroundBottom, other.backgroundBottom),
      glow: mix(glow, other.glow),
      onBackground: mix(onBackground, other.onBackground),
      onBackgroundMuted: mix(onBackgroundMuted, other.onBackgroundMuted),
      qiriBubble: mix(qiriBubble, other.qiriBubble),
      onQiriBubble: mix(onQiriBubble, other.onQiriBubble),
      userBubble: mix(userBubble, other.userBubble),
      onUserBubble: mix(onUserBubble, other.onUserBubble),
      chip: mix(chip, other.chip),
      chipBorder: mix(chipBorder, other.chipBorder),
      onChip: mix(onChip, other.onChip),
      input: mix(input, other.input),
      onInput: mix(onInput, other.onInput),
      inputHint: mix(inputHint, other.inputHint),
      panel: mix(panel, other.panel),
      online: mix(online, other.online),
      offline: mix(offline, other.offline),
    );
  }
}
