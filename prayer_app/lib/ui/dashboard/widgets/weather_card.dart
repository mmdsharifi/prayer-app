import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/prayer_schedule.dart' show faDigits;
import '../../../core/weather_codes.dart';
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
    return LiquidGlassCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderRadius: BorderRadius.circular(18),
      onTap: isLoadingWeather ? null : () => onRefresh(),
      child: Center(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: isDark ? 0.22 : 0.15),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                weather != null ? weatherSfIcon(weather!['code'] as int) : CupertinoIcons.cloud_sun_fill,
                color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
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
                        color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'هوای بوکان',
                        style: TextStyle(
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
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
                    style: TextStyle(
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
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
