import 'package:flutter/widgets.dart';

import 'app_fonts.dart';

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

  // No letterSpacing on these: Arabic and Persian are joined scripts.
  // Reading text: one Arabic and one Persian/Kurdish style for every page
  // where the text is read (hadith, dhikr, moment, Quran translation), so
  // the same kind of text always looks the same.

  /// Arabic outside the Quran (dhikr, hadith, moments) on reading pages.
  static const arabic = TextStyle(fontSize: 18, fontWeight: FontWeight.w500, height: 2.1);

  /// Arabic previews on Home cards (a few lines, clamped).
  static const arabicCompact = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.9);

  /// Persian and Kurdish reading text: translations, explanation, benefits,
  /// virtue, tafsir. Regular weight and airy lines for long paragraphs.
  static const reading = TextStyle(fontSize: 15, fontWeight: FontWeight.w400, height: 1.9);

  // Brand moments (TYPE-04): apply with `.brand(context)` so Latin gets the
  // rounded face and RTL scripts keep Estedad. Only w600/w700 are bundled
  // for the rounded face.

  /// App name and hero lines (store shots, onboarding, share cards).
  static const brandHero = TextStyle(fontSize: 40, fontWeight: FontWeight.w700, height: 1.05, letterSpacing: -1.2);

  /// Brand headings inside cards.
  static const brandTitle = TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -0.4);

  /// A quoted line on a share card (verse or hadith translation).
  static const brandLine = TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.35);

  /// Tiny tags.
  static const micro = TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.2);
}

extension TextStyleColor on TextStyle {
  TextStyle c(Color color) => copyWith(color: color);

  /// Fixed-width digits so changing numbers don't jitter.
  /// The locale's brand face (TYPE-04): rounded Latin, Estedad for RTL.
  TextStyle brand(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context) ?? const Locale('fa');
    return copyWith(
      fontFamily: AppFonts.brand(locale),
      fontFamilyFallback: AppFonts.fallback(locale),
    );
  }

  TextStyle get tabular => copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
