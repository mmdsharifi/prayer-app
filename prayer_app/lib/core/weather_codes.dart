import 'package:flutter/cupertino.dart';

/// [isDay] is Open-Meteo's `is_day`: no sun at night.
IconData weatherSfIcon(int code, {bool isDay = true}) {
  if (code == 0) {
    return isDay ? CupertinoIcons.sun_max_fill : CupertinoIcons.moon_stars_fill;
  }
  if (code <= 3) {
    return isDay ? CupertinoIcons.cloud_sun_fill : CupertinoIcons.cloud_moon_fill;
  }
  if (code <= 48) return CupertinoIcons.cloud_fog_fill;
  if (code <= 57) return CupertinoIcons.cloud_drizzle_fill;
  if (code <= 67) return CupertinoIcons.cloud_rain_fill;
  if (code <= 77) return CupertinoIcons.snow;
  if (code <= 82) return CupertinoIcons.cloud_heavyrain_fill;
  if (code <= 86) return CupertinoIcons.snow;
  return CupertinoIcons.cloud_bolt_rain_fill;
}

String weatherDesc(int code, {bool isDay = true}) {
  if (code == 0) return isDay ? 'صاف و آفتابی' : 'صاف';
  if (code <= 3) return 'نیمه‌ابری';
  if (code <= 48) return 'مه‌آلود';
  if (code <= 57) return 'باران ملایم';
  if (code <= 67) return 'بارانی';
  if (code <= 77) return 'برف خفیف';
  if (code <= 82) return 'رگبار باران';
  if (code <= 86) return 'بارش برف';
  return 'رعد و برق';
}

/// What the sky is doing, from an Open-Meteo WMO `weather_code`.
/// Drives the scene: clouds, fog, rain and snow.
enum SkyCondition { clear, partlyCloudy, overcast, fog, drizzle, rain, snow, storm }

SkyCondition skyConditionFor(int? code) {
  if (code == null || code <= 1) return SkyCondition.clear;
  if (code == 2) return SkyCondition.partlyCloudy;
  if (code == 3) return SkyCondition.overcast;
  if (code <= 48) return SkyCondition.fog;
  if (code <= 57) return SkyCondition.drizzle;
  if (code <= 67) return SkyCondition.rain;
  if (code <= 77) return SkyCondition.snow;
  if (code <= 82) return SkyCondition.rain;
  if (code <= 86) return SkyCondition.snow;
  return SkyCondition.storm;
}
