import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/azkar_controller.dart';
import '../../../core/prayer_schedule.dart' show faDigits;
import '../../design/design_system.dart';
import '../../widgets/glass_card.dart';

class ZikrProgressCard extends StatelessWidget {
  final bool isDark;
  final String activeAzkarCategory;
  final AzkarProgressInfo azkarInfo;
  final VoidCallback onTap;

  const ZikrProgressCard({
    super.key,
    required this.isDark,
    required this.activeAzkarCategory,
    required this.azkarInfo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return LiquidGlassCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: Radii.cardBr,
      onTap: onTap,
      child: Center(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Circular Progress Ring
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 42,
                  height: 42,
                  child: CircularProgressIndicator(
                    value: azkarInfo.percentage,
                    strokeWidth: 4.0,
                    strokeCap: StrokeCap.round,
                    backgroundColor: isDark
                        ? Palette.white.withValues(alpha: 0.10)
                        : Palette.black.withValues(alpha: 0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      azkarInfo.isCompleted
                          ? Palette.emerald500
                          : (azkarInfo.percentage > 0
                              ? Palette.sky600
                              : (isDark ? Palette.amber500 : c.highlightStrong)),
                    ),
                  ),
                ),
                if (azkarInfo.isCompleted)
                  const Icon(CupertinoIcons.checkmark_alt, color: Palette.emerald500, size: 20)
                else
                  Text(
                    '${faDigits('${(azkarInfo.percentage * 100).round()}')}٪',
                    style: AppText.caption.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              activeAzkarCategory == 'morning'
                                  ? CupertinoIcons.sun_max_fill
                                  : CupertinoIcons.moon_stars_fill,
                              size: 13,
                              color: activeAzkarCategory == 'morning'
                                  ? (isDark ? c.highlight : c.highlightStrong)
                                  : (c.accent),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                activeAzkarCategory == 'morning' ? 'اذکار صبح' : 'اذکار شام',
                                style: AppText.label.copyWith(
                                  color: c.highlight,
                                  fontWeight: FontWeight.w700,
                                  height: 1.1,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'قرائت و تسبیح',
                            style: AppText.caption.copyWith(
                              color: c.accent,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            CupertinoIcons.chevron_left,
                            size: 11,
                            color: c.accent,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: azkarInfo.statusTitle,
                          style: AppText.cardTitle.copyWith(
                            color: c.textPrimary,
                            height: 1.2,
                          ),
                        ),
                        if (azkarInfo.countSummary != null) ...[
                          const TextSpan(text: ' '),
                          TextSpan(
                            text: azkarInfo.countSummary,
                            style: AppText.label.copyWith(
                              color: c.textMuted,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ],
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
