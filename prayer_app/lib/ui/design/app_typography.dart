import 'package:flutter/painting.dart';

/// Type scale (Estedad, Persian-first). Sizes are the ones the app already
/// converged on, collapsed from 18 ad-hoc values to 8 steps.
///
/// Usage: `AppText.title.copyWith(color: c.textPrimary)`
/// or the helper: `AppText.title.c(c.textPrimary)`.
abstract final class AppText {
  /// Big numerals: live clock, counters.
  static const display = TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4, height: 1.1);

  /// Screen / sheet headings.
  static const headline = TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, letterSpacing: -0.3);

  /// Card hero line (greeting, prayer name).
  static const title = TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, letterSpacing: -0.2);

  /// Card titles.
  static const cardTitle = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, letterSpacing: -0.2);

  /// Body and list content.
  static const body = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.55);

  /// Secondary lines, subtitles.
  static const label = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600);

  /// Meta, units, timestamps.
  static const caption = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600);

  /// Tiny tags.
  static const micro = TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.2);
}

extension TextStyleColor on TextStyle {
  TextStyle c(Color color) => copyWith(color: color);
}
