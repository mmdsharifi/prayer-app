import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart' show debugPrint;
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
    unawaited(_showAsync(s));
  }

  /// Android Chrome and iOS Home-Screen apps reject `new Notification()`
  /// ("Illegal constructor"); they only show notifications through the
  /// service worker, which reports taps back with a message.
  Future<void> _showAsync(ReminderSlot s) async {
    final options = web.NotificationOptions(
      body: s.body,
      tag: '${s.kind.name}-${s.id}',
      data: s.route.toJS,
    );
    try {
      if (_hasServiceWorker) {
        final reg = await web.window.navigator.serviceWorker
            .getRegistration()
            .toDart;
        if (reg != null) {
          _listenToWorker();
          await reg.showNotification(s.title, options).toDart;
          return;
        }
      }
    } catch (e) {
      debugPrint('reminders: service worker notification failed ($e)');
    }
    try {
      final n = web.Notification(s.title, options);
      n.onclick = ((web.Event _) {
        web.window.focus();
        _taps.add(s.route);
        n.close();
      }).toJS;
    } catch (e) {
      debugPrint('reminders: notification failed ($e)');
    }
  }

  bool get _hasServiceWorker =>
      (globalContext['navigator'] as JSObject).has('serviceWorker');

  bool _listening = false;
  void _listenToWorker() {
    if (_listening) return;
    _listening = true;
    web.window.navigator.serviceWorker.addEventListener(
      'message',
      ((web.MessageEvent e) {
        final data = e.data;
        if (data == null || !data.isA<JSObject>()) return;
        final o = data as JSObject;
        if ((o['type'] as JSString?)?.toDart != 'notification-tap') return;
        final route = (o['route'] as JSString?)?.toDart;
        if (route != null && !_taps.isClosed) _taps.add(route);
      }).toJS,
    );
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
