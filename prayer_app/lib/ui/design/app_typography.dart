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

  /// Section labels inside a card ("سنت‌های ...").
  static const sectionLabel = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.1);

  /// Primary line of a list row or data column.
  static const itemTitle = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, height: 1.35);

  /// Emphasised numbers (countdown, times). Always tabular.
  static const metric = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
    height: 1.2,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Arabic scripture (Quran, hadith).
  static const scripture = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.9);

  /// Quran Arabic (Amiri Quran) at the user's size [scale], clamped 0.8–1.6
  /// (spec 000 §7.2).
  /// [family] is the chosen script (QRN-16); marks it lacks fall back to
  /// the bundled Amiri Quran.
  static TextStyle quran(double scale, {String family = 'AmiriQuran'}) => TextStyle(
    fontFamily: family,
    fontFamilyFallback: const ['AmiriQuran'],
    fontSize: 22 * scale.clamp(0.8, 1.6),
    fontWeight: FontWeight.w400,
    height: 2.1,
  );

  /// Dhikr and hadith Arabic outside the Quran.
  static const arabic = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.9);

  /// Persian (or other) translation under Arabic text.
  static const translation = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, height: 1.8);

  /// Tiny tags.
  static const micro = TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.2);
}

extension TextStyleColor on TextStyle {
  TextStyle c(Color color) => copyWith(color: color);

  /// Fixed-width digits so changing numbers don't jitter.
  TextStyle get tabular => copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
