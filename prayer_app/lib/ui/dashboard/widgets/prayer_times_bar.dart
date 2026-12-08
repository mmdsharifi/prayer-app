import 'package:flutter/cupertino.dart';
import '../../../core/prayer_schedule.dart';
import '../../design/design_system.dart';
import '../../widgets/glass_card.dart';

/// Next-prayer countdown card + compact prayer times strip (one row when wide).
class PrayerTimesBar extends StatelessWidget {
  final PrayerSchedule schedule;
  final bool isDark;

  const PrayerTimesBar({
    super.key,
    required this.schedule,
    required this.isDark,
  });

  Widget _nextPrayerCard() {
    final c = AppColors.of(isDark);
    final np = schedule.nextPrayer;
    return LiquidGlassCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      borderRadius: Radii.cardBr,
      child: Center(
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Palette.emerald500.withValues(alpha: isDark ? 0.22 : 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                CupertinoIcons.clock_solid,
                color: Palette.emerald500,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    np != null ? 'تا ${np.label}' : 'اذان',
                    style: AppText.label.copyWith(
                      color: isDark ? c.textMuted : c.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    np != null
                        ? '${faDigits(fmt(np.delta))} (ساعت ${faDigits(np.time)})'
                        : '--:--',
                    style: AppText.label.copyWith(
                      color: c.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

  Widget _compactPrayerTimesStrip() {
    return LiquidGlassCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      borderRadius: Radii.cardBr,
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: prayerLabels.entries
              .map(
                (e) => Expanded(
                  child: Center(
                    child: PrayerCell(
                      e: e,
                      schedule: schedule,
                      isDark: isDark,
                      compact: true,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 640;
        if (isWide) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 7, child: _nextPrayerCard()),
                const SizedBox(width: 12),
                Expanded(flex: 12, child: _compactPrayerTimesStrip()),
              ],
            ),
          );
        } else {
          return Column(
            children: [
              _nextPrayerCard(),
              const SizedBox(height: 10),
              _compactPrayerTimesStrip(),
            ],
          );
        }
      },
    );
  }
}

class PrayerCell extends StatelessWidget {
  final MapEntry<String, String> e;
  final PrayerSchedule schedule;
  final bool isDark;
  final bool compact;

  const PrayerCell({
    super.key,
    required this.e,
    required this.schedule,
    required this.isDark,
    this.compact = false,
  });

  static const _pIcons = {
    'fajr': CupertinoIcons.sunrise_fill,
    'sunrise': CupertinoIcons.sun_max_fill,
    'dhuhr': CupertinoIcons.sun_max,
    'asr': CupertinoIcons.cloud_sun_fill,
    'maghrib': CupertinoIcons.sunset_fill,
    'isha': CupertinoIcons.moon_stars_fill,
  };

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final active = schedule.activePrayerKey == e.key;
    return AnimatedScale(
      scale: active ? 1.025 : 1.0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 10,
          vertical: compact ? 5 : 7,
        ),
        decoration: active
            ? BoxDecoration(
                gradient: isDark
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Palette.emerald500.withValues(alpha: 0.32),
                          Palette.emerald600.withValues(alpha: 0.22),
                        ],
                      )
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Palette.emerald500.withValues(alpha: 0.20),
                          Palette.emerald600.withValues(alpha: 0.12),
                        ],
                      ),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isDark
                      ? Palette.emerald400.withValues(alpha: 0.65)
                      : Palette.emerald600.withValues(alpha: 0.45),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Palette.emerald500.withValues(alpha: isDark ? 0.25 : 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              )
            : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _pIcons[e.key] ?? CupertinoIcons.clock,
              size: compact ? 14 : 16,
              color: active
                  ? (c.active)
                  : (c.textMuted),
            ),
            const SizedBox(height: 3),
            Text(
              e.value.replaceAll('اذان ', ''),
              style: AppText.label.copyWith(
                color: active
                    ? (c.active)
                    : (c.textMuted),
                fontSize: compact ? 10.0 : 11.0,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              faDigits(schedule.prayerTimes[e.key] ?? '--:--'),
              style: AppText.label.copyWith(
                color: c.textPrimary,
                fontSize: compact ? 11.5 : 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
