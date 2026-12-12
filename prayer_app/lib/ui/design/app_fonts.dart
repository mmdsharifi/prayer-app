import 'package:flutter/widgets.dart';

/// Font families by script (spec 000 §7.3, TYPE-03/04).
///
/// - RTL scripts (fa, ar, ckb, ur): Estedad for everything.
/// - Latin: `AppSans` for UI, `AppSansRounded` for brand moments. Both are
///   bundled Latin subsets of Google Sans Flex (roundness 15 and 60). The
///   font's name is a Google trademark, so it never appears in the UI.
abstract final class AppFonts {
  static const persian = 'Estedad';
  static const latin = 'AppSans';
  static const latinBrand = 'AppSansRounded';
  static const quran = 'AmiriQuran';

  static const _rtl = {'fa', 'ar', 'ckb', 'ur'};

  static bool isRtl(Locale locale) => _rtl.contains(locale.languageCode);

  /// UI and body text.
  static String ui(Locale locale) => isRtl(locale) ? persian : latin;

  /// App name, hero lines, share cards.
  static String brand(Locale locale) => isRtl(locale) ? persian : latinBrand;

  /// The other script's face, then the Quran font for Arabic marks.
  static List<String> fallback(Locale locale) =>
      isRtl(locale) ? const [latin, quran] : const [persian, quran];
}
