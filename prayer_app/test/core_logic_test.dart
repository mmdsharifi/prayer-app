import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/main.dart';

void main() {
  group('weather_codes', () {
    test('weatherDesc maps WMO code ranges', () {
      expect(weatherDesc(0), 'صاف و آفتابی');
      expect(weatherDesc(2), 'نیمه‌ابری');
      expect(weatherDesc(3), 'نیمه‌ابری');
      expect(weatherDesc(45), 'مه‌آلود');
      expect(weatherDesc(55), 'باران ملایم');
      expect(weatherDesc(63), 'بارانی');
      expect(weatherDesc(75), 'برف خفیف');
      expect(weatherDesc(81), 'رگبار باران');
      expect(weatherDesc(85), 'بارش برف');
    });

    test('unknown / high codes default to thunderstorm', () {
      expect(weatherDesc(95), 'رعد و برق');
      expect(weatherDesc(999), 'رعد و برق');
      expect(weatherSfIcon(999), CupertinoIcons.cloud_bolt_rain_fill);
    });

    test('no sun at night', () {
      expect(weatherDesc(0, isDay: false), 'صاف');
      expect(weatherSfIcon(0, isDay: false), CupertinoIcons.moon_stars_fill);
      expect(weatherSfIcon(2, isDay: false), CupertinoIcons.cloud_moon_fill);
    });

    test('weatherSfIcon maps ranges', () {
      expect(weatherSfIcon(0), CupertinoIcons.sun_max_fill);
      expect(weatherSfIcon(1), CupertinoIcons.cloud_sun_fill);
      expect(weatherSfIcon(48), CupertinoIcons.cloud_fog_fill);
      expect(weatherSfIcon(51), CupertinoIcons.cloud_drizzle_fill);
      expect(weatherSfIcon(61), CupertinoIcons.cloud_rain_fill);
      expect(weatherSfIcon(71), CupertinoIcons.snow);
      expect(weatherSfIcon(80), CupertinoIcons.cloud_heavyrain_fill);
      expect(weatherSfIcon(86), CupertinoIcons.snow);
    });
  });

  group('theme resolution', () {
    test('explicit light/dark ignore platform and solar state', () {
      expect(
          resolveIsDark(AppThemeMode.light,
              platformBrightness: Brightness.dark, isSolarNight: true),
          isFalse);
      expect(
          resolveIsDark(AppThemeMode.dark,
              platformBrightness: Brightness.light, isSolarNight: false),
          isTrue);
    });

    test('system follows platform brightness, else solar night', () {
      expect(
          resolveIsDark(AppThemeMode.system,
              platformBrightness: Brightness.dark, isSolarNight: false),
          isTrue);
      expect(
          resolveIsDark(AppThemeMode.system,
              platformBrightness: Brightness.light, isSolarNight: true),
          isFalse);
      expect(resolveIsDark(AppThemeMode.system, isSolarNight: true), isTrue);
      expect(resolveIsDark(AppThemeMode.system, isSolarNight: false), isFalse);
    });

    test('AppThemeMode cycles system -> light -> dark -> system', () {
      expect(AppThemeMode.system.next, AppThemeMode.light);
      expect(AppThemeMode.light.next, AppThemeMode.dark);
      expect(AppThemeMode.dark.next, AppThemeMode.system);
    });
  });

  group('getSmartZikr / resolveBoundary edge cases', () {
    const times = {
      'fajr': '04:30',
      'sunrise': '06:00',
      'dhuhr': '12:30',
      'asr': '16:00',
      'maghrib': '19:15',
      'isha': '20:45',
    };

    PrayerData build({bool withGeneral = true}) {
      final d = PrayerData({'6-5': times}, {});
      d.schedule = [
        {'from': 'fajr', 'to': 'sunrise', 'label': 'DAWN', 'arabic': 'a', 'note': 'n'},
        {'from': 'maghrib+0', 'to': 'fajr', 'label': 'NIGHT', 'arabic': 'b', 'note': 'm'},
        if (withGeneral)
          {'from': 'always', 'to': 'always', 'label': 'GEN', 'arabic': 'c', 'note': 'k'},
      ];
      return d;
    }

    test('resolveBoundary handles +0 and unmatched format', () {
      expect(resolveBoundary('maghrib+0', times), 1155.0);
      expect(resolveBoundary('isha', times), 1245.0);
    });

    test('night window is active late evening; after-midnight pinned to fallback', () {
      final late = getSmartZikr(build(), DateTime(2026, 8, 27, 23, 0));
      expect(late['label'], 'NIGHT');
      expect(late['active'], true);
      // Pins current behaviour: a `to: fajr` window is extended by 24h, so the
      // after-midnight part is not matched for the same day's times.
      final early = getSmartZikr(build(), DateTime(2026, 8, 27, 2, 0));
      expect(early['label'], 'GEN');
      expect(early['active'], false);
    });

    test('window start inclusive, end exclusive', () {
      expect(getSmartZikr(build(), DateTime(2026, 8, 27, 4, 30))['label'], 'DAWN');
      final atEnd = getSmartZikr(build(), DateTime(2026, 8, 27, 6, 0));
      expect(atEnd['active'], false);
      expect(atEnd['label'], 'GEN');
    });

    test('falls back to general zikr, or empty when none defined', () {
      final noon = DateTime(2026, 8, 27, 12, 0);
      expect(getSmartZikr(build(), noon)['active'], false);
      expect(getSmartZikr(build(), noon)['label'], 'GEN');
      final none = getSmartZikr(build(withGeneral: false), noon);
      expect(none, {'label': '', 'arabic': '', 'note': '', 'active': false});
    });

    test('missing day in times gives default label', () {
      final z = getSmartZikr(build(), DateTime(2026, 1, 1, 12, 0));
      expect(z['label'], 'ذکر');
      expect(z['active'], false);
    });
  });

  group('scene_phase', () {
    const times = {
      'fajr': '04:30',
      'sunrise': '06:00',
      'dhuhr': '12:30',
      'asr': '16:00',
      'maghrib': '19:15',
      'isha': '20:45',
    };
    test('phaseFor boundaries', () {
      expect(phaseFor(DateTime(2026, 8, 27, 5, 0), times), ScenePhase.dawn);
      expect(phaseFor(DateTime(2026, 8, 27, 9, 0), times), ScenePhase.morning);
      expect(phaseFor(DateTime(2026, 8, 27, 13, 0), times), ScenePhase.noon);
      expect(phaseFor(DateTime(2026, 8, 27, 17, 0), times), ScenePhase.afternoon);
      expect(phaseFor(DateTime(2026, 8, 27, 19, 0), times), ScenePhase.sunset);
      expect(phaseFor(DateTime(2026, 8, 27, 21, 0), times), ScenePhase.evening);
      expect(phaseFor(DateTime(2026, 8, 27, 1, 0), times), ScenePhase.midnight);
      expect(phaseFor(DateTime(2026, 8, 27, 12, 0), null), ScenePhase.night);
    });

    test('isNightTheme', () {
      expect(isNightTheme(DateTime(2026, 8, 27, 12, 0), times), isFalse);
      expect(isNightTheme(DateTime(2026, 8, 27, 19, 0), times), isTrue);
      expect(isNightTheme(DateTime(2026, 8, 27, 3, 0), times), isTrue);
      expect(isNightTheme(DateTime(2026, 8, 27, 12, 0), null), isTrue);
    });
  });
}
