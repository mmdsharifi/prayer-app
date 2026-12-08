import 'dart:math';
import 'package:flutter/material.dart';

class CelestialPosition {
  final double x; // 0.0 (left / West) to 1.0 (right / East)
  final double y; // 0.0 (zenith / Top) to 1.0 (horizon / Bottom)
  final double altitude; // 0.0 (horizon/below) to 1.0 (zenith)
  final bool isSun; // true = sun, false = moon
  final bool isVisible;
  final Color primaryColor;
  final Color glowColor;
  final double radius;

  const CelestialPosition({
    required this.x,
    required this.y,
    required this.altitude,
    required this.isSun,
    required this.isVisible,
    required this.primaryColor,
    required this.glowColor,
    this.radius = 46.0,
  });
}

class MoonPhaseInfo {
  final int hijriDay;
  final double illumination; // 0.0 (New Moon) to 1.0 (Full Moon)
  final bool isFullMoon;
  final bool isCrescent;
  final String nameFa;
  final double shadowOffset; // -1.0 to 1.0 for crescent/gibbous shading

  const MoonPhaseInfo({
    required this.hijriDay,
    required this.illumination,
    required this.isFullMoon,
    required this.isCrescent,
    required this.nameFa,
    required this.shadowOffset,
  });
}

class MoonPhaseCalculator {
  static MoonPhaseInfo calculate(int hijriDay) {
    final day = hijriDay.clamp(1, 30);
    // Synodic lunar cycle is ~29.53 days
    final cycleFraction = (day - 1) / 29.53;
    final illumination = (1.0 - cos(cycleFraction * 2 * pi)) / 2.0;

    final isFullMoon = day >= 13 && day <= 16;
    final isCrescent = day <= 4 || day >= 27;

    String nameFa;
    if (day == 1 || day == 30) {
      nameFa = 'هلال اول ماه (محاق)';
    } else if (day >= 2 && day <= 4) {
      nameFa = 'هلال متزاید (Crescent)';
    } else if (day >= 5 && day <= 9) {
      nameFa = 'تربیع اول (First Quarter)';
    } else if (day >= 10 && day <= 12) {
      nameFa = 'احدب متزاید (Gibbous)';
    } else if (day >= 13 && day <= 16) {
      nameFa = 'بدر کامل (Full Moon 🌕)';
    } else if (day >= 17 && day <= 21) {
      nameFa = 'احدب متناقص (Waning Gibbous)';
    } else if (day >= 22 && day <= 26) {
      nameFa = 'تربیع دوم (Third Quarter)';
    } else {
      nameFa = 'هلال آخر ماه (Waning Crescent)';
    }

    // Shadow offset calculation for crescent/gibbous visual rendering
    // day 1: +1.0 (fully covered from right/left), day 14: 0.0 (full), day 29: -1.0
    final shadowOffset = cos(cycleFraction * 2 * pi);

    return MoonPhaseInfo(
      hijriDay: day,
      illumination: illumination,
      isFullMoon: isFullMoon,
      isCrescent: isCrescent,
      nameFa: nameFa,
      shadowOffset: shadowOffset,
    );
  }
}

class CelestialTrajectoryCalculator {
  static int _parseTimeToMinutes(String? timeStr, {int defaultMinutes = 0}) {
    if (timeStr == null || !timeStr.contains(':')) return defaultMinutes;
    final parts = timeStr.split(':');
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return h * 60 + m;
  }

  static CelestialPosition calculate({
    required DateTime now,
    required Map<String, dynamic> prayerTimes,
    required int hijriDay,
  }) {
    final nowMinutes = now.hour * 60 + now.minute + (now.second / 60.0);

    final fajr = _parseTimeToMinutes(prayerTimes['fajr'] as String?, defaultMinutes: 270); // 04:30
    final sunrise = _parseTimeToMinutes(prayerTimes['sunrise'] as String?, defaultMinutes: 360); // 06:00
    final dhuhr = _parseTimeToMinutes(prayerTimes['dhuhr'] as String?, defaultMinutes: 750); // 12:30
    final maghrib = _parseTimeToMinutes(prayerTimes['maghrib'] as String?, defaultMinutes: 1170); // 19:30

    final isDaytime = nowMinutes >= sunrise && nowMinutes <= maghrib;
    final isDawn = nowMinutes >= fajr && nowMinutes < sunrise;

    if (isDaytime) {
      // SUN IN THE SKY
      if (nowMinutes <= dhuhr) {
        // Sunrise to Dhuhr (Ascending from East/Right to Zenith/Center)
        final duration = (dhuhr - sunrise).clamp(1, 1440);
        final t = ((nowMinutes - sunrise) / duration).clamp(0.0, 1.0);

        final x = 0.86 - (0.36 * t); // 0.86 (East) -> 0.50 (Center)
        final altitude = sin(t * pi / 2.0); // 0.0 -> 1.0
        final y = 0.42 - (0.30 * altitude); // 0.42 (Horizon) -> 0.12 (Zenith)

        final primaryColor = Color.lerp(
          const Color(0xFFF59E0B), // Warm Sunrise Amber
          const Color(0xFFFEF08A), // Bright Solar Yellow
          t,
        )!;

        final glowColor = Color.lerp(
          const Color(0xFFF97316), // Warm Orange Aura
          const Color(0xFFFDE047), // Radiant Sunburst Aura
          t,
        )!;

        return CelestialPosition(
          x: x,
          y: y,
          altitude: altitude,
          isSun: true,
          isVisible: true,
          primaryColor: primaryColor,
          glowColor: glowColor,
          radius: 46.0 + (altitude * 4.0),
        );
      } else {
        // Dhuhr to Maghrib (Descending from Zenith/Center to West/Left)
        final duration = (maghrib - dhuhr).clamp(1, 1440);
        final t = ((nowMinutes - dhuhr) / duration).clamp(0.0, 1.0);

        final x = 0.50 - (0.38 * t); // 0.50 (Center) -> 0.12 (West)
        final altitude = cos(t * pi / 2.0); // 1.0 -> 0.0
        final y = 0.12 + (0.30 * (1.0 - altitude)); // 0.12 (Zenith) -> 0.42 (Horizon)

        final primaryColor = Color.lerp(
          const Color(0xFFFEF08A), // Bright Solar Yellow
          const Color(0xFFF97316), // Deep Sunset Amber
          t,
        )!;

        final glowColor = Color.lerp(
          const Color(0xFFFDE047), // Radiant Sunburst
          const Color(0xFFEA580C), // Fiery Sunset Corona
          t,
        )!;

        return CelestialPosition(
          x: x,
          y: y,
          altitude: altitude,
          isSun: true,
          isVisible: true,
          primaryColor: primaryColor,
          glowColor: glowColor,
          radius: 46.0 + (altitude * 4.0),
        );
      }
    } else if (isDawn) {
      // Dawn / Pre-sunrise glow rising up from East
      final duration = (sunrise - fajr).clamp(1, 1440);
      final t = ((nowMinutes - fajr) / duration).clamp(0.0, 1.0);

      final x = 0.94 - (0.08 * t);
      final y = 0.65 - (0.23 * t); // Rising up to 0.42
      final altitude = 0.15 * t;

      return CelestialPosition(
        x: x,
        y: y,
        altitude: altitude,
        isSun: true,
        isVisible: true,
        primaryColor: const Color(0xFFF59E0B).withValues(alpha: 0.85),
        glowColor: const Color(0xFFFB7185),
        radius: 42.0,
      );
    } else {
      // NIGHTTIME: MOON IN THE SKY
      double nightProgress;
      if (nowMinutes > maghrib) {
        // Maghrib (19:30) to Midnight (24:00)
        final totalNightSpan = (1440 - maghrib) + sunrise;
        final elapsed = nowMinutes - maghrib;
        nightProgress = (elapsed / totalNightSpan).clamp(0.0, 1.0);
      } else {
        // Midnight (00:00) to Sunrise (06:00)
        final totalNightSpan = (1440 - maghrib) + sunrise;
        final elapsed = (1440 - maghrib) + nowMinutes;
        nightProgress = (elapsed / totalNightSpan).clamp(0.0, 1.0);
      }

      // Moon traverses from East (0.86) across zenith (0.50) to West (0.14)
      final x = 0.86 - (0.72 * nightProgress);
      final altitude = sin(nightProgress * pi); // Peaks at midnight
      final y = 0.42 - (0.28 * altitude);

      return CelestialPosition(
        x: x,
        y: y,
        altitude: altitude,
        isSun: false,
        isVisible: true,
        primaryColor: const Color(0xFFF8FAFC),
        glowColor: const Color(0xFF93C5FD),
        radius: 38.0,
      );
    }
  }
}
