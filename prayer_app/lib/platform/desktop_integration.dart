import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import '../core/prayer_schedule.dart';

/// Pure construction of the native menu-bar payload. Null when there is no next prayer.
Map<String, dynamic>? buildMenuBarPayload({
  required PrayerSchedule schedule,
  String? hadith,
}) {
  final np = schedule.nextPrayer;
  if (np == null) return null;

  final hours = np.delta.inHours;
  final mins = np.delta.inMinutes % 60;
  final remainingFormatted =
      '${faDigits(hours.toString().padLeft(2, '0'))}:${faDigits(mins.toString().padLeft(2, '0'))}';

  final dateStr =
      '${schedule.weekdayName} ${faDigits('${schedule.jalali.day}')} ${schedule.monthName} ${faDigits('${schedule.jalali.year}')}';

  final timesMap = <String, String>{};
  // Raw HH:mm (Latin digits) for native adhan notification scheduling.
  final adhanTimes = <String, String>{};
  for (final key in prayerLabels.keys) {
    final raw = schedule.prayerTimes[key];
    if (raw != null) {
      timesMap[key] = faDigits(raw.toString());
      adhanTimes[key] = raw.toString();
    }
  }
  final tomorrowAdhanTimes = <String, String>{
    for (final key in prayerLabels.keys)
      if (schedule.tomorrowPrayerTimes[key] != null) key: schedule.tomorrowPrayerTimes[key]!,
  };
  final today = schedule.gregorian;

  return {
    'title': remainingFormatted,
    'sfSymbol': np.sfSymbol,
    'remainingTime': remainingFormatted,
    'nextPrayer': {
      'key': np.key,
      'label': np.label,
      'sfSymbol': np.sfSymbol,
      'time': faDigits(np.time),
      'delta': remainingFormatted,
    },
    'times': timesMap,
    'zikr': schedule.zikr.label.isNotEmpty ? schedule.zikr.label : null,
    'hadith': hadith,
    'date': dateStr,
    'adhan': {
      'day': '${today.year}-${today.month}-${today.day}',
      'times': adhanTimes,
      'tomorrowTimes': tomorrowAdhanTimes,
      'labels': prayerLabels,
    },
  };
}

class DesktopIntegration {
  static const MethodChannel _channel = MethodChannel('prayer_app/menubar');

  static bool get isSupported => !kIsWeb && Platform.isMacOS;

  /// Update native macOS status item & dropdown menu from deep PrayerSchedule
  static Future<void> sync({
    required PrayerSchedule schedule,
    String? hadith,
  }) async {
    if (!isSupported) return;

    try {
      final payload = buildMenuBarPayload(schedule: schedule, hadith: hadith);
      if (payload == null) return;
      await _channel.invokeMethod('updateMenuBar', payload);
    } catch (e) {
      debugPrint('DesktopIntegration error: $e');
    }
  }

  static Future<void> setWidgetMode(bool isWidget) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('setWidgetMode', {'isWidget': isWidget});
    } catch (_) {}
  }

  static Future<void> showWindow() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('showWindow');
    } catch (_) {}
  }

  static Future<void> hideWindow() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('hideWindow');
    } catch (_) {}
  }

  static Future<void> toggleWindow() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('toggleWindow');
    } catch (_) {}
  }

  static Future<void> setAlwaysOnTop(bool isTop) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('setAlwaysOnTop', {'isTop': isTop});
    } catch (_) {}
  }
}
