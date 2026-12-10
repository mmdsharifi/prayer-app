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
  final String cityName;
  final bool isLoadingWeather;
  final bool isRefreshing;
  final Future<void> Function() onRefresh;

  const WeatherCard({
    super.key,
    required this.isDark,
    required this.weather,
    required this.weatherError,
    this.cityName = 'بوکان',
    required this.isLoadingWeather,
    required this.isRefreshing,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return LiquidGlassCard(
      isDark: isDark,
      padding: Space.cardPaddingCompact,
      borderRadius: Radii.cardBr,
      onTap: isLoadingWeather ? null : () => onRefresh(),
      child: Center(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            IconBadge(
              icon: weather != null ? weatherSfIcon(weather!['code'] as int, isDay: weather!['day'] != false) : CupertinoIcons.cloud_sun_fill,
              color: c.accent,
              isDark: isDark,
              size: 40,
            ),
            const SizedBox(width: Space.md),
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
                        'هوای $cityName',
                        style: AppText.sectionLabel.copyWith(
                          color: isDark ? c.textMuted : c.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.xs + 2),
                  Text(
                    weather != null
                        ? '${faDigits('${weather!['temp'].round()}')}° سانتی‌گراد • ${weatherDesc(weather!['code'] as int, isDay: weather!['day'] != false)}'
                        : (isLoadingWeather
                            ? 'در حال به‌روزرسانی...'
                            : (weatherError.isNotEmpty ? weatherError : 'در حال دریافت اطلاعات')),
                    style: AppText.cardTitle.copyWith(
                      color: c.textPrimary,
                      height: 1.45,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.sm),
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
