import 'package:flutter/foundation.dart';

import '../core/app_settings.dart' show AppClock;
import '../core/muhasaba/muhasaba_journal.dart' show isoDate;
import '../data/kv_store.dart';

/// Mushaf pages read per day: `{date: [page]}`. Feeds Muhasaba's Quran
/// count (MHS-02) and the reading streak on Me (ME-01). Keeps 400 days.
class ReadingLog extends ChangeNotifier {
  static const storageKey = 'quran.read';
  static const _keepDays = 400;

  final Future<KeyValueStore> Function() _store;
  final DateTime Function() clock;
  ReadingLog(this._store, {this.clock = AppClock.now});

  final Map<String, Set<int>> _days = {};
  Future<void>? _loading;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final saved = (await (await _store()).getJson(storageKey)).valueOrNull;
    if (saved is Map) {
      for (final e in saved.entries) {
        if (e.value is List) {
          _days['${e.key}'] = {
            for (final p in e.value as List)
              if (p is int) p,
          };
        }
      }
    }
    notifyListeners();
  }

  String get _today => isoDate(clock());

  /// Records [page] as read today.
  Future<void> add(int page) async {
    await load();
    final day = _days.putIfAbsent(_today, () => {});
    if (!day.add(page)) return;
    final cutoff = isoDate(clock().subtract(const Duration(days: _keepDays)));
    _days.removeWhere((d, _) => d.compareTo(cutoff) < 0);
    notifyListeners();
    await (await _store()).setJson(storageKey, {
      for (final e in _days.entries) e.key: e.value.toList()..sort(),
    });
  }

  int pagesOn(String date) => _days[date]?.length ?? 0;
  int get pagesToday => pagesOn(_today);

  /// Days in a row, ending today (or yesterday, when today has no reading
  /// yet), with at least one page read.
  int get streak {
    var d = clock();
    if (pagesOn(isoDate(d)) == 0) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (pagesOn(isoDate(d)) > 0) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }
}
