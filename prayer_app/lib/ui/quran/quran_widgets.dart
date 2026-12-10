import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/prayer_schedule.dart' show faDigits;
import '../../core/quran/quran.dart';
import '../design/design_system.dart';
import '../widgets/glass_card.dart';

/// Shared by the Home ayah card and the reader so the text morphs (HOME-02).
String ayahHeroTag(AyahRef r) => 'ayah:${r.surah}:${r.ayah}';

/// Reader location for [r] (spec 000 §3.1).
String ayahLocation(AyahRef r) => '/quran/${r.surah}/${r.ayah}';

/// Arabic-Indic digits for ayah markers (QRN-06).
String arabicDigits(int n) => '$n'.replaceAllMapped(
  RegExp('[0-9]'),
  (m) => String.fromCharCode(0x0660 + int.parse(m.group(0)!)),
);

/// The ayah-end sign with its number (Amiri Quran encloses the digits).
String ayahMarker(int n) => '۝${arabicDigits(n)}';

/// Position among all 6,236 ayahs, 0..1.
double readingProgress(QuranMeta meta, AyahRef r) {
  var before = 0;
  for (var s = 1; s < r.surah; s++) {
    before += meta.surah(s).ayahCount;
  }
  return (before + r.ayah) / meta.ayahTotal;
}

/// *Continue reading* (QRN-04): last position with a progress ring.
class ContinueReadingCard extends StatelessWidget {
  final QuranMeta meta;
  final AyahRef position;
  final bool isDark;
  final VoidCallback onTap;

  const ContinueReadingCard({
    super.key,
    required this.meta,
    required this.position,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final s = meta.surah(position.surah);
    final progress = readingProgress(meta, position);
    return LiquidGlassCard(
      key: const ValueKey('continueReading'),
      isDark: isDark,
      onTap: onTap,
      padding: Space.cardPaddingCompact,
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 3,
                  color: c.accent,
                  backgroundColor: c.subtleFill,
                ),
                Text(
                  '${faDigits('${(progress * 100).floor()}')}٪',
                  style: AppText.micro.c(c.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ادامهٔ خواندن', style: AppText.caption.c(c.textMuted)),
                const SizedBox(height: Space.xxs),
                Text(
                  'سورهٔ ${s.persian} · آیهٔ ${faDigits('${position.ayah}')}',
                  style: AppText.cardTitle.c(c.textPrimary),
                ),
              ],
            ),
          ),
          Icon(CupertinoIcons.chevron_left, size: 16, color: c.textMuted),
        ],
      ),
    );
  }
}
