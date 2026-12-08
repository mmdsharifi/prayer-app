import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/azkar_controller.dart';
import '../../../core/prayer_schedule.dart' show faDigits;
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
    return LiquidGlassCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: BorderRadius.circular(18),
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
                        ? Colors.white.withValues(alpha: 0.10)
                        : Colors.black.withValues(alpha: 0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      azkarInfo.isCompleted
                          ? const Color(0xFF10B981)
                          : (azkarInfo.percentage > 0
                              ? const Color(0xFF0284C7)
                              : (isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706))),
                    ),
                  ),
                ),
                if (azkarInfo.isCompleted)
                  const Icon(CupertinoIcons.checkmark_alt, color: Color(0xFF10B981), size: 20)
                else
                  Text(
                    '${faDigits('${(azkarInfo.percentage * 100).round()}')}٪',
                    style: TextStyle(
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                      fontSize: 10.5,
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
                                  ? (isDark ? const Color(0xFFFDE68A) : const Color(0xFFD97706))
                                  : (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7)),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                activeAzkarCategory == 'morning' ? 'اذکار صبح' : 'اذکار شام',
                                style: TextStyle(
                                  color: isDark ? const Color(0xFFFDE68A) : const Color(0xFFB45309),
                                  fontSize: 11.5,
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
                            style: TextStyle(
                              color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            CupertinoIcons.chevron_left,
                            size: 11,
                            color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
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
                          style: TextStyle(
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            height: 1.2,
                          ),
                        ),
                        if (azkarInfo.countSummary != null) ...[
                          const TextSpan(text: ' '),
                          TextSpan(
                            text: azkarInfo.countSummary,
                            style: TextStyle(
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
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
