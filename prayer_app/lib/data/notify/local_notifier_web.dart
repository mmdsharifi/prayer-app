import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import '../../core/app_settings.dart' show AppClock;
import '../../core/reminders/reminder_plan.dart';
import 'local_notifier.dart';

LocalNotifier createPlatformNotifier() => _WebNotifier();

/// The browser's Notification API with timers: reminders arrive only while
/// the app is open (NTF-03), which the settings page says.
class _WebNotifier implements LocalNotifier {
  final _taps = StreamController<String>.broadcast();
  final List<Timer> _timers = [];

  bool get _hasApi => globalContext.has('Notification');

  @override
  bool get isSupported => _hasApi;
  @override
  bool get onlyWhileOpen => true;

  @override
  Future<bool> requestPermission() async {
    if (!_hasApi) return false;
    if (web.Notification.permission == 'granted') return true;
    final r = await web.Notification.requestPermission().toDart;
    return r.toDart == 'granted';
  }

  @override
  Future<void> schedule(List<ReminderSlot> slots) async {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    if (!_hasApi) return;
    final now = DateTime.now().toUtc();
    for (final s in slots) {
      final wait = AppClock.toInstant(s.at).difference(now);
      // Timers further out than a day are rebuilt on the next open.
      if (wait.isNegative || wait > const Duration(days: 1)) continue;
      _timers.add(Timer(wait, () => _show(s)));
    }
  }

  void _show(ReminderSlot s) {
    if (web.Notification.permission != 'granted') return;
    final n = web.Notification(
      s.title,
      web.NotificationOptions(body: s.body, tag: '${s.kind.name}-${s.id}'),
    );
    n.onclick = ((web.Event _) {
      web.window.focus();
      _taps.add(s.route);
      n.close();
    }).toJS;
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> launchRoute() async => null;

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _taps.close();
  }
}
