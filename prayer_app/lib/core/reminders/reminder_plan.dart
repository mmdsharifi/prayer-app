import 'package:flutter/foundation.dart';

import '../app_settings.dart';

/// One reminder to deliver (NTF-01). [at] is a time in the app's clock;
/// [route] is where tapping it lands (NTF-06).
@immutable
class ReminderSlot {
  final int id;
  final ReminderKind kind;
  final DateTime at;
  final String title;
  final String body;
  final String route;
  const ReminderSlot({
    required this.id,
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
    required this.route,
  });

  @override
  String toString() => '${kind.name}@$at';
}

/// Days scheduled ahead: iOS keeps only 64 pending notifications, so the
/// window rolls and is rebuilt on every open and settings change (NTF-02).
const reminderWindowDays = 7;

/// The reminders for the next [days] days after [now], from each day's
/// prayer times ([timesOn] gives "HH:mm" by key, adjusted).
List<ReminderSlot> planReminders({
  required AppSettings settings,
  required DateTime now,
  required Map<String, String> Function(DateTime day) timesOn,
  int days = reminderWindowDays,
}) {
  final out = <ReminderSlot>[];
  final start = DateTime(now.year, now.month, now.day);
  for (var i = 0; i <= days; i++) {
    final day = DateTime(start.year, start.month, start.day + i);
    final times = timesOn(day);
    DateTime? at(String key, int plus) {
      final p = times[key]?.split(':');
      final h = int.tryParse(p?.first ?? ''), m = int.tryParse(p?.last ?? '');
      if (h == null || m == null) return null;
      return DateTime(day.year, day.month, day.day, h, m + plus);
    }

    for (final kind in ReminderKind.values) {
      if (!settings.reminders.contains(kind)) continue;
      final slot = switch (kind) {
        ReminderKind.muhasaba => (
          at('isha', settings.reviewMinutesAfterIsha),
          'مرور امروز',
          'چند لحظه برای مرور آرام امروز.',
          '/me/muhasaba/review',
        ),
        ReminderKind.morning => (
          at('fajr', 15),
          'اذکار صبح',
          'روز را با یاد خدا آغاز کنید.',
          '/dhikr/morning',
        ),
        ReminderKind.evening => (
          at('asr', 15),
          'اذکار عصر',
          'وقت اذکار عصر است.',
          '/dhikr/evening',
        ),
        // Thursday maghrib opens the night and day of Friday.
        ReminderKind.kahf => (
          day.weekday == DateTime.thursday ? at('maghrib', 0) : null,
          'شب جمعه',
          'سورهٔ کهف و صلوات بر پیامبر ﷺ.',
          '/quran/surah/18',
        ),
        ReminderKind.duha => (
          at('sunrise', 20),
          'نماز ضحی',
          'وقت نماز ضحی آغاز شد.',
          '/',
        ),
      };
      final when = slot.$1;
      if (when == null || !when.isAfter(now)) continue;
      out.add(
        ReminderSlot(
          // Stable per kind and day offset: ≤ 5 kinds × 8 days.
          id: kind.index * 100 + i,
          kind: kind,
          at: when,
          title: slot.$2,
          body: slot.$3,
          route: slot.$4,
        ),
      );
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}
