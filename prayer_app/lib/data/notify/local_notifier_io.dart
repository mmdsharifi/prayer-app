import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/app_settings.dart' show AppClock, ReminderKind;
import '../../core/reminders/reminder_plan.dart';
import 'local_notifier.dart';

/// macOS keeps its own native adhan notifications (and their delegate),
/// so reminders run on iOS and Android only.
LocalNotifier createPlatformNotifier() => Platform.isIOS || Platform.isAndroid
    ? _OsNotifier()
    : NoLocalNotifier(granted: false, supported: false);

/// `flutter_local_notifications` (NTF-01). Times are passed as UTC
/// instants, so no device time-zone lookup is needed. Android uses inexact
/// alarms: no exact-alarm permission (NTF-06).
class _OsNotifier implements LocalNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  Future<void>? _init;

  Future<void> _ready() => _init ??= () async {
    tzdata.initializeTimeZones();
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: darwin,
      ),
      onDidReceiveNotificationResponse: (r) {
        final route = r.payload;
        if (route != null && route.isNotEmpty) _taps.add(route);
      },
    );
  }();

  @override
  bool get isSupported => true;
  @override
  bool get onlyWhileOpen => false;

  @override
  Future<bool> requestPermission() async {
    await _ready();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final ok =
        await ios?.requestPermissions(alert: true, sound: true) ??
        await android?.requestNotificationsPermission() ??
        false;
    return ok;
  }

  @override
  Future<void> schedule(List<ReminderSlot> slots) async {
    await _ready();
    // Only our ids (kind × 100 + day), never other notifications.
    for (final k in ReminderKind.values) {
      for (var d = 0; d <= reminderWindowDays; d++) {
        await _plugin.cancel(id: k.index * 100 + d);
      }
    }
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'reminders',
        'یادآورها',
        importance: Importance.defaultImportance,
      ),
      iOS: DarwinNotificationDetails(),
    );
    for (final s in slots.take(60)) {
      await _plugin.zonedSchedule(
        id: s.id,
        scheduledDate: tz.TZDateTime.from(AppClock.toInstant(s.at), tz.UTC),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: s.title,
        body: s.body,
        payload: s.route,
      );
    }
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> launchRoute() async {
    await _ready();
    final d = await _plugin.getNotificationAppLaunchDetails();
    if (d?.didNotificationLaunchApp != true) return null;
    final route = d?.notificationResponse?.payload;
    return route == null || route.isEmpty ? null : route;
  }

  @override
  void dispose() => _taps.close();
}
