import 'dart:async';

import '../../core/reminders/reminder_plan.dart';
import 'local_notifier_stub.dart'
    if (dart.library.js_interop) 'local_notifier_web.dart'
    if (dart.library.io) 'local_notifier_io.dart';

/// Local reminders only, no server (NTF-01). Native platforms schedule
/// through the OS; the web shows them while the app is open (NTF-03).
abstract class LocalNotifier {
  /// The platform's notifier.
  static LocalNotifier create() => createPlatformNotifier();

  /// False where reminders can't run at all.
  bool get isSupported;

  /// Web: reminders arrive only while the app is open (NTF-03).
  bool get onlyWhileOpen;

  /// Asks the OS; true when reminders may be shown.
  Future<bool> requestPermission();

  /// Replaces every pending reminder with [slots] (NTF-02).
  Future<void> schedule(List<ReminderSlot> slots);

  /// Routes of tapped reminders (NTF-06).
  Stream<String> get taps;

  /// The route of the reminder that launched the app, if any (NTF-06).
  Future<String?> launchRoute();

  void dispose();
}

/// Does nothing: tests and platforms without notifications.
class NoLocalNotifier implements LocalNotifier {
  final List<ReminderSlot> scheduled = [];
  final StreamController<String> _taps = StreamController.broadcast();
  bool granted;
  final bool supported;
  int permissionRequests = 0;
  @override
  final bool onlyWhileOpen;
  NoLocalNotifier({
    this.granted = true,
    this.supported = true,
    this.onlyWhileOpen = false,
  });

  @override
  bool get isSupported => supported;
  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return granted;
  }

  @override
  Future<void> schedule(List<ReminderSlot> slots) async => scheduled
    ..clear()
    ..addAll(slots);

  @override
  Stream<String> get taps => _taps.stream;
  void tap(String route) => _taps.add(route);

  @override
  Future<String?> launchRoute() async => null;

  @override
  void dispose() => _taps.close();
}
