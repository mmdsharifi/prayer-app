import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/prayer_schedule.dart' show faDigits;
import '../../../core/weather_codes.dart';
import '../../design/design_system.dart';
import '../../widgets/glass_card.dart';

class WeatherCard extends StatelessWidget {
  final bool isDark;
  final Map<String, dynamic>? weather;
  final String weatherError;
  final bool isLoadingWeather;
  final bool isRefreshing;
  final Future<void> Function() onRefresh;

  const WeatherCard({
    super.key,
    required this.isDark,
    required this.weather,
    required this.weatherError,
    required this.isLoadingWeather,
    required this.isRefreshing,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return LiquidGlassCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: Radii.cardBr,
      onTap: isLoadingWeather ? null : () => onRefresh(),
      child: Center(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: Palette.sky600.withValues(alpha: isDark ? 0.22 : 0.15),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                weather != null ? weatherSfIcon(weather!['code'] as int) : CupertinoIcons.cloud_sun_fill,
                color: c.accent,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Icon(
                        CupertinoIcons.location_solid,
                        color: c.accent,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'هوای بوکان',
                        style: AppText.label.copyWith(
                          color: isDark ? c.textMuted : c.textSecondary,
                          fontSize: 11.0,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    weather != null
                        ? '${faDigits('${weather!['temp'].round()}')}° سانتی‌گراد • ${weatherDesc(weather!['code'] as int)}'
                        : (isLoadingWeather
                            ? 'در حال به‌روزرسانی...'
                            : (weatherError.isNotEmpty ? weatherError : 'در حال دریافت اطلاعات')),
                    style: AppText.cardTitle.copyWith(
                      color: c.textPrimary,
                      height: 1.2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: 'به‌روزرسانی آب و هوا و اوقات شرعی',
              child: DashboardRefreshButton(
                isRefreshing: isRefreshing || isLoadingWeather,
                onPressed: onRefresh,
                isDark: isDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
