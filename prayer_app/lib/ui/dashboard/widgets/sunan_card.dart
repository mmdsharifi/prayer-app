import 'package:flutter/cupertino.dart';
import '../../../core/prayer_schedule.dart' show SunnahBundle;
import '../../design/design_system.dart';
import '../../widgets/glass_card.dart';

class SunanCard extends StatelessWidget {
  final SunnahBundle sunan;
  final bool isDark;

  const SunanCard({
    super.key,
    required this.sunan,
    this.isDark = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final labelColor = isDark ? c.textMuted : c.textSecondary;

    return LiquidGlassCard(
      isDark: isDark,
      padding: Space.cardPadding,
      borderRadius: Radii.cardBr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle(
            sunan.headerTitle,
            icon: CupertinoIcons.sparkles,
            iconColor: Palette.amber500,
            isDark: isDark,
          ),
          CardDivider(isDark: isDark),

          // 1. Time-based sunnahs
          if (sunan.timeBased.isNotEmpty) ...[
            Text('سنت‌های دارای وقت و زمان‌دار', style: AppText.sectionLabel.c(labelColor)),
            const SizedBox(height: Space.sm),
            ..._spaced(sunan.timeBased.map((item) => _SunnahRow(
                  icon: item.icon,
                  iconColor: Palette.amber500,
                  title: item.title,
                  description: item.description,
                  tag: item.timeHint,
                  isDark: isDark,
                ))),
            CardDivider(isDark: isDark),
          ],

          // 2. Ongoing / Friday sunnahs
          Text(
            sunan.isFridaySpecial ? 'سنت‌ها و آداب مبارک جمعه' : 'سنت‌های مستمر و آداب نیکو',
            style: AppText.sectionLabel.c(labelColor),
          ),
          const SizedBox(height: Space.sm),
          ..._spaced(sunan.timeless.map((item) => _SunnahRow(
                icon: item.icon,
                iconColor: c.accent,
                title: item.title,
                description: item.description,
                isDark: isDark,
              ))),
        ],
      ),
    );
  }

  /// Gaps go *between* rows only, so the card's bottom padding stays equal to its top.
  static List<Widget> _spaced(Iterable<Widget> rows) {
    final out = <Widget>[];
    for (final r in rows) {
      if (out.isNotEmpty) out.add(const SizedBox(height: Space.itemGap));
      out.add(r);
    }
    return out;
  }
}

class _SunnahRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final String? tag;
  final bool isDark;

  const _SunnahRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.isDark,
    this.tag,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return Container(
      padding: Space.rowPadding,
      decoration: BoxDecoration(
        color: isDark ? Palette.white.withValues(alpha: 0.035) : Palette.white.withValues(alpha: 0.65),
        borderRadius: Radii.mdBr,
        border: Border.all(
          color: isDark ? Palette.white.withValues(alpha: 0.07) : Palette.slate200,
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          IconBadge(icon: icon, color: iconColor, isDark: isDark, size: 28),
          const SizedBox(width: Space.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AppText.itemTitle.c(c.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (tag != null) ...[
                      const SizedBox(width: Space.sm),
                      _Tag(tag!, isDark: isDark),
                    ],
                  ],
                ),
                const SizedBox(height: Space.xxs),
                Text(
                  description,
                  style: AppText.caption.copyWith(
                    color: isDark ? c.textMuted : c.textSecondary,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final bool isDark;
  const _Tag(this.text, {required this.isDark});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.sm - 1, vertical: Space.xxs),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: Radii.xsBr,
      ),
      child: Text(text, style: AppText.micro.c(c.accent)),
    );
  }
}
