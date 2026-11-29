import 'package:flutter/material.dart';

/// Design-token spacing and border-radius constants.
///
/// Screens must use these values instead of magic numbers so the layout
/// stays visually consistent. Prefer the preset [EdgeInsets] values below;
/// use the static helpers only for one-off paddings no preset covers.
class AppSpacing {
  AppSpacing._();

  // ---- Spacing scale ----
  /// Extra-small: tight gaps inside a component (icon-to-label).
  static const double xs = 4.0;

  /// Small: related elements (label under a title).
  static const double sm = 8.0;

  /// Medium: default gap between widgets and screen padding.
  static const double md = 16.0;

  /// Large: gaps between sections.
  static const double lg = 24.0;

  /// Extra-large: top-level section separation.
  static const double xl = 32.0;

  /// Double-extra-large: page bottom breathing room.
  static const double xxl = 48.0;

  // ---- Border radii ----
  /// Small radius: inputs, tags.
  static const double radiusSm = 8.0;

  /// Medium radius: buttons, text fields, snackbars.
  static const double radiusMd = 12.0;

  /// Large radius: cards, dialogs, bottom sheets.
  static const double radiusLg = 16.0;

  /// Fully rounded pill shape: chips, badges.
  static const double radiusFull = 999.0;

  // ---- Preset paddings ----
  /// Standard outer padding for screens and pages.
  static const EdgeInsets pagePadding = EdgeInsets.all(md);

  /// Inner padding for cards and list items.
  static const EdgeInsets cardPadding = EdgeInsets.all(md);

  /// Padding for full-width buttons.
  static const EdgeInsets buttonPadding = EdgeInsets.symmetric(
    horizontal: lg,
    vertical: sm + xs,
  );

  /// Padding for pill badges and chips.
  static const EdgeInsets badgePadding = EdgeInsets.symmetric(
    horizontal: md,
    vertical: xs,
  );

  // ---- One-off helpers (non-const) ----
  static EdgeInsets all(double value) => EdgeInsets.all(value);

  static EdgeInsets horizontal(double value) =>
      EdgeInsets.symmetric(horizontal: value);

  static EdgeInsets vertical(double value) =>
      EdgeInsets.symmetric(vertical: value);
}
