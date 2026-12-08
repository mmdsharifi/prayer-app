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
    return LiquidGlassCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderRadius: Radii.cardBr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          CardTitle(
            sunan.headerTitle,
            icon: CupertinoIcons.sparkles,
            iconColor: Palette.amber500,
            isDark: isDark,
          ),
          Container(
            margin: const EdgeInsets.only(top: 8, bottom: 10),
            height: 1,
            color: c.divider,
          ),

          // 1. Top Part: Time-based Sunnats
          if (sunan.timeBased.isNotEmpty) ...[
            Text(
              'سنت‌های دارای وقت و زمان‌دار:',
              style: AppText.label.copyWith(
                color: isDark ? c.textMuted : c.textSecondary,
                fontSize: 11.0,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            ...sunan.timeBased.map((item) {
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark
                      ? Palette.white.withValues(alpha: 0.04)
                      : Palette.white.withValues(alpha: 0.70),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark ? Palette.white.withValues(alpha: 0.08) : Palette.slate200,
                    width: 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Palette.amber500.withValues(alpha: isDark ? 0.20 : 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(item.icon, color: Palette.amber500, size: 14),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  item.title,
                                  style: AppText.label.copyWith(
                                    color: c.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (item.timeHint != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Palette.sky600.withValues(alpha: isDark ? 0.22 : 0.12),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: isDark
                                          ? Palette.sky400.withValues(alpha: 0.40)
                                          : Palette.sky600.withValues(alpha: 0.30),
                                      width: 0.7,
                                    ),
                                  ),
                                  child: Text(
                                    item.timeHint!,
                                    style: AppText.caption.copyWith(
                                      color: c.accent,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.description,
                            style: AppText.label.copyWith(
                              color: isDark ? c.textMuted : c.textSecondary,
                              fontSize: 11.0,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              height: 1,
              color: c.divider,
            ),
          ],

          // 2. Bottom Part: Timeless / Friday Sunnats
          Text(
            sunan.isFridaySpecial ? 'سنت‌ها و آداب مبارک جمعه:' : 'سنت‌های مستمر و آداب نیکو:',
            style: AppText.label.copyWith(
              color: isDark ? c.textMuted : c.textSecondary,
              fontSize: 11.0,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Column(
            children: sunan.timeless.map((item) {
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: isDark
                      ? Palette.white.withValues(alpha: 0.03)
                      : Palette.white.withValues(alpha: 0.60),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: isDark ? Palette.white.withValues(alpha: 0.06) : Palette.slate200,
                    width: 0.8,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Palette.sky600.withValues(alpha: isDark ? 0.20 : 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.icon,
                        color: c.accent,
                        size: 11,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: AppText.label.copyWith(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            item.description,
                            style: AppText.caption.copyWith(
                              color: isDark ? c.textMuted : c.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
