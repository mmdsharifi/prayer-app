import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../../../core/prayer_schedule.dart' show jalaliToday, faDigits;
import '../../../core/quran/quran.dart' show AyahRef;
import '../../quran/quran_widgets.dart' show ayahHeroTag;
import '../../design/design_system.dart';
import '../../widgets/glass_card.dart';

class QuranJuzCard extends StatefulWidget {
  final dynamic data;
  final DateTime now;
  final bool isDark;

  /// Opens the reader at the shown ayah (HOME-02); its text flies there.
  final ValueChanged<AyahRef>? onOpenAyah;

  const QuranJuzCard({
    super.key,
    required this.data,
    required this.now,
    this.isDark = true,
    this.onOpenAyah,
  });

  @override
  State<QuranJuzCard> createState() => _QuranJuzCardState();
}

class _QuranJuzCardState extends State<QuranJuzCard> {
  int _ayahIndex = 0;
  bool _isForward = true;

  static AyahRef? _ref(dynamic ayah) {
    final r = ayah is Map ? ayah['ref'] : null;
    return r is List && r.length == 2 ? AyahRef(r[0] as int, r[1] as int) : null;
  }

  Widget _openable(dynamic ayah, Widget text) {
    final ref = _ref(ayah);
    final open = widget.onOpenAyah;
    if (ref == null || open == null) return text;
    return Semantics(
      button: true,
      label: 'باز کردن در قرآن',
      child: GestureDetector(
        key: const ValueKey('dailyAyah'),
        behavior: HitTestBehavior.opaque,
        onTap: () => open(ref),
        child: Hero(
          tag: ayahHeroTag(ref),
          child: Material(type: MaterialType.transparency, child: text),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final c = AppColors.of(isDark);
    final jt = jalaliToday(widget.now);
    // Follows the day of the month (e.g. Day 5 -> Juz 5)
    final juzNum = ((jt.day - 1) % 30) + 1;

    Map<String, dynamic>? currentJuz;
    final dynamic quranJuzList = widget.data.quranJuz;
    if (quranJuzList is List && quranJuzList.isNotEmpty) {
      final idx = (juzNum - 1).clamp(0, quranJuzList.length - 1);
      currentJuz = Map<String, dynamic>.from(quranJuzList[idx]);
    }

    final theme = currentJuz?['theme'] ?? '';
    final verses = (currentJuz?['verses'] as List?) ?? [];

    final totalVerses = verses.length;
    final safeIdx = totalVerses > 0 ? (_ayahIndex % totalVerses) : 0;
    final currentAyah = totalVerses > 0 ? verses[safeIdx] : null;

    return LiquidGlassCard(
      isDark: isDark,
      padding: Space.cardPadding,
      borderRadius: Radii.cardBr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(
            'آیاتی از قرآن',
            subtitle: theme.isNotEmpty ? 'جزء ${faDigits('$juzNum')} • $theme' : 'جزء ${faDigits('$juzNum')}',
            icon: CupertinoIcons.book_fill,
            iconColor: c.accent,
            isDark: isDark,
            trailing: totalVerses > 1
                ? _AyahStepper(
                    label: '${faDigits('${safeIdx + 1}')}/${faDigits('$totalVerses')}',
                    isDark: isDark,
                    onPrev: () => setState(() {
                      _isForward = false;
                      _ayahIndex = (_ayahIndex - 1 + totalVerses) % totalVerses;
                    }),
                    onNext: () => setState(() {
                      _isForward = true;
                      _ayahIndex = (_ayahIndex + 1) % totalVerses;
                    }),
                  )
                : null,
          ),
          CardDivider(isDark: isDark),

          // 2. Animated Ayah Area (No box-in-a-box)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: Offset(_isForward ? 0.06 : -0.06, 0.0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey<int>(safeIdx),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Arabic text; tapping it opens the reader (HOME-02).
                  _openable(
                    currentAyah,
                    SizedBox(
                      width: double.infinity,
                      child: Text(
                        currentAyah?['ar'] ?? 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                        style: AppText.arabicCompact.c(isDark ? Palette.amber50 : c.textPrimary),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),

                  // Divider line
                  CardDivider(isDark: isDark),

                  // Surah badge & Ayah title
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        currentAyah?['surah'] ?? '',
                        style: AppText.itemTitle.c(c.accent),
                      ),
                      if (totalVerses > 1)
                        Text(
                          'آیه انتخابی کلیدی ${faDigits('${safeIdx + 1}')}',
                          style: AppText.caption.copyWith(
                            color: c.textMuted,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Space.sm),

                  // Persian Translation
                  Text(
                    currentAyah?['fa'] ?? '',
                    style: AppText.body.copyWith(
                      color: isDark ? Palette.white.withValues(alpha: 0.92) : Palette.slate700,
                      height: 1.7,
                    ),
                  ),

                  // Tafsir Section with light line
                  if ((currentAyah?['tafsir'] ?? '').isNotEmpty) ...[
                    CardDivider(isDark: isDark),
                    Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      Icon(
                        CupertinoIcons.sparkles,
                        color: c.accent,
                        size: 13,
                      ),
                      const SizedBox(width: Space.xs + 2),
                      Text('نکته و تفسیر آیه', style: AppText.sectionLabel.c(c.accent)),
                    ]),
                    const SizedBox(height: Space.xs + 2),
                    Text(
                      currentAyah!['tafsir'],
                      style: AppText.label.copyWith(
                        color: c.textSecondary,
                        height: 1.6,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact prev / counter / next control with 32px hit targets.
class _AyahStepper extends StatelessWidget {
  final String label;
  final bool isDark;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _AyahStepper({required this.label, required this.isDark, required this.onPrev, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    Widget btn(IconData icon, String tip, VoidCallback onTap) => IconButton(
          tooltip: tip,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: Space.minTap, height: Space.minTap),
          icon: Icon(icon, color: c.textSecondary, size: 14),
          onPressed: onTap,
        );
    return Container(
      decoration: BoxDecoration(
        color: c.subtleFill,
        borderRadius: Radii.mdBr,
        border: Border.all(color: c.divider, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(CupertinoIcons.chevron_right, 'آیه قبلی', onPrev),
          Text(label, style: AppText.caption.copyWith(color: c.textPrimary, fontWeight: FontWeight.w800).tabular),
          btn(CupertinoIcons.chevron_left, 'آیه بعدی', onNext),
        ],
      ),
    );
  }
}
