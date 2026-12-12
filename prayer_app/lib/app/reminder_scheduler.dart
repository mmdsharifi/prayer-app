import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/app_settings.dart';
import '../core/reminders/reminder_plan.dart';
import '../data/kv_store.dart';
import '../data/notify/local_notifier.dart';

/// Keeps the OS's pending reminders in step with the settings and prayer
/// times (NTF-01, NTF-02): replanned on open, on every change, and hourly
/// (the web holds only the next day's timers).
class ReminderScheduler extends ChangeNotifier {
  final LocalNotifier notifier;
  final SettingsController settings;
  final Map<String, String> Function(DateTime day) timesOn;
  final Future<KeyValueStore> Function() _store;
  final DateTime Function() clock;

  ReminderScheduler({
    required this.notifier,
    required this.settings,
    required this.timesOn,
    required Future<KeyValueStore> Function() store,
    this.clock = AppClock.now,
  }) : _store = store;

  static const offeredKey = 'reminders.offered';

  Timer? _hourly;
  StreamSubscription<String>? _tapSub;
  final _routes = StreamController<String>.broadcast();
  List<ReminderSlot> _lastPlan = const [];
  bool? _offered;

  /// Routes to open: tapped reminders and the one that launched the app.
  Stream<String> get routes => _routes.stream;

  /// What was last handed to the OS.
  List<ReminderSlot> get scheduled => _lastPlan;

  bool get onlyWhileOpen => notifier.onlyWhileOpen;

  Future<void> start() async {
    _tapSub ??= notifier.taps.listen(_routes.add);
    _hourly ??= Timer.periodic(const Duration(hours: 1), (_) => replan());
    try {
      final launch = await notifier.launchRoute();
      if (launch != null) _routes.add(launch);
    } catch (e) {
      debugPrint('reminders: launch route unavailable ($e)');
    }
  }

  /// Replans run one at a time, so two quick changes can't interleave
  /// their cancel and schedule passes (a reminder just turned off firing).
  Future<void> _queue = Future.value();

  /// Rebuilds the rolling window (NTF-02). Nothing is touched while every
  /// reminder is off and nothing was scheduled.
  ///
  /// A failed replan is logged and never blocks the ones after it.
  Future<void> replan() => _queue = _queue.then((_) async {
    try {
      await _replan();
    } catch (e) {
      debugPrint('reminders: replan failed ($e)');
    }
  });

  bool _disposed = false;

  Future<void> _replan() async {
    if (_disposed) return;
    final s = settings.value;
    final plan = s.reminders.isEmpty
        ? const <ReminderSlot>[]
        : planReminders(settings: s, now: clock(), timesOn: timesOn);
    if (plan.isEmpty && _lastPlan.isEmpty) return;
    // The web only holds timers for the next 24 h, so it reschedules on
    // every replan; elsewhere an unchanged plan is left alone.
    if (!notifier.onlyWhileOpen &&
        listEquals(_ids(plan), _ids(_lastPlan)) &&
        listEquals(_times(plan), _times(_lastPlan))) {
      return;
    }
    try {
      await notifier.schedule(plan);
      // Only a plan the OS accepted counts as scheduled; after a failure
      // the next replan tries again.
      _lastPlan = plan;
    } catch (e) {
      debugPrint('reminders: scheduling failed ($e)');
    }
    if (!_disposed) notifyListeners();
  }

  static List<int> _ids(List<ReminderSlot> p) => [for (final s in p) s.id];
  static List<DateTime> _times(List<ReminderSlot> p) => [
    for (final s in p) s.at,
  ];

  /// Turns [kind] on after asking the OS (NTF-01, asked in context).
  /// Returns false, changing nothing, when permission is refused.
  Future<bool> enable(ReminderKind kind) async {
    bool ok;
    try {
      ok = await notifier.requestPermission();
    } catch (_) {
      ok = false;
    }
    if (!ok) return false;
    final s = settings.value;
    await settings.update(s.copyWith(reminders: {...s.reminders, kind}));
    return true;
  }

  Future<void> disable(ReminderKind kind) async {
    final s = settings.value;
    await settings.update(
      s.copyWith(reminders: {...s.reminders}..remove(kind)),
    );
  }

  /// Whether the evening reminder was already offered on Muhasaba.
  Future<bool> wasOffered() async => _offered ??=
      (await (await _store()).getJson(offeredKey)).valueOrNull == true;

  Future<void> markOffered() async {
    _offered = true;
    if (!_disposed) notifyListeners();
    await (await _store()).setJson(offeredKey, true);
  }

  @override
  void dispose() {
    _disposed = true;
    _hourly?.cancel();
    _tapSub?.cancel();
    _routes.close();
    notifier.dispose();
    super.dispose();
  }
}
