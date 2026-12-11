import 'package:flutter/material.dart';

import '../../../app/app_session.dart';
import '../../../core/quran/quran_fonts.dart';

/// A dhikr's Arabic (DHK-06): Quran passages, marked ﴿ ﴾ in the data, are
/// set in the Quran script the reader chose (the bundled one outside the
/// app); the rest keeps the dhikr style.
class DhikrArabicText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  const DhikrArabicText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign,
  });

  /// [s] cut into runs; `true` for a Quran run, brackets included.
  static List<(String, bool)> segments(String s) {
    final out = <(String, bool)>[];
    var at = 0;
    for (final m in RegExp('﴿[^﴾]*﴾').allMatches(s)) {
      if (m.start > at) out.add((s.substring(at, m.start), false));
      out.add((m.group(0)!, true));
      at = m.end;
    }
    if (at < s.length) out.add((s.substring(at), false));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final family =
        AppScope.maybeRead(context)?.quran.fontFamily ??
        QuranFont.standard.family;
    final quran = style.copyWith(
      fontFamily: family,
      fontFamilyFallback: [QuranFont.standard.family],
      fontWeight: FontWeight.w400,
      // The Quran scripts draw smaller than the UI face at one size.
      fontSize: (style.fontSize ?? 18) * 1.12,
    );
    return SelectableText.rich(
      TextSpan(
        style: style,
        children: [
          for (final (t, isQuran) in segments(text))
            TextSpan(text: t, style: isQuran ? quran : null),
        ],
      ),
      textAlign: textAlign,
    );
  }
}
