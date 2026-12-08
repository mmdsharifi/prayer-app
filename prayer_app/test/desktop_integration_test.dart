import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/main.dart';

void main() {
  PrayerData fixture() => PrayerData({
        '6-5': {
          'fajr': '04:30',
          'sunrise': '06:00',
          'dhuhr': '12:30',
          'asr': '16:00',
          'maghrib': '19:15',
          'isha': '20:45',
        },
        '6-6': {
          'fajr': '04:31',
          'sunrise': '06:01',
          'dhuhr': '12:30',
          'asr': '16:00',
          'maghrib': '19:14',
          'isha': '20:44',
        },
      }, {});

  group('buildMenuBarPayload', () {
    test('formats countdown and times with Persian digits', () {
      final schedule =
          PrayerSchedule.resolve(data: fixture(), now: DateTime(2026, 8, 27, 10, 0));
      final p = buildMenuBarPayload(schedule: schedule, hadith: 'H')!;

      expect(p['title'], '۰۲:۳۰');
      expect(p['remainingTime'], '۰۲:۳۰');
      expect(p['nextPrayer']['key'], 'dhuhr');
      expect(p['nextPrayer']['time'], '۱۲:۳۰');
      expect(p['nextPrayer']['delta'], '۰۲:۳۰');
      expect(p['times']['fajr'], '۰۴:۳۰');
      expect(p['hadith'], 'H');
      expect(p['date'], contains('۱۴۰۵'));
    });

    test('adhan block carries Latin-digit times, day and labels', () {
      final schedule =
          PrayerSchedule.resolve(data: fixture(), now: DateTime(2026, 8, 27, 10, 0));
      final adhan = buildMenuBarPayload(schedule: schedule)!['adhan'] as Map;

      expect(adhan['day'], '2026-8-27');
      expect(adhan['times']['fajr'], '04:30');
      expect(adhan['times']['isha'], '20:45');
      expect(adhan['tomorrowTimes']['fajr'], '04:31');
      expect(adhan['labels'], prayerLabels);
    });

    test('hadith defaults to null', () {
      final schedule =
          PrayerSchedule.resolve(data: fixture(), now: DateTime(2026, 8, 27, 10, 0));
      expect(buildMenuBarPayload(schedule: schedule)!['hadith'], isNull);
    });

    test('returns null when there is no next prayer', () {
      final schedule = PrayerSchedule.resolve(
          data: PrayerData({}, {}), now: DateTime(2026, 8, 27, 10, 0));
      expect(schedule.nextPrayer, isNull);
      expect(buildMenuBarPayload(schedule: schedule), isNull);
    });
  });
}
