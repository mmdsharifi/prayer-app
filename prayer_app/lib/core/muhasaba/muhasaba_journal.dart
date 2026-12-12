import 'package:flutter/foundation.dart';

import '../../data/kv_store.dart';
import '../app_settings.dart' show DayBoundary;
import 'deeds.dart';

/// `yyyy-mm-dd`, zero-padded so keys sort by date.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime parseIsoDate(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// The Muhasaba day [now] belongs to (MHS-06). With [DayBoundary.maghrib]
/// the day turns at [maghrib] ("HH:mm" today), so the evening counts
/// towards the next date, as the Islamic day does.
String muhasabaDay(
  DateTime now, {
  DayBoundary boundary = DayBoundary.midnight,
  String? maghrib,
}) {
  final today = DateTime(now.year, now.month, now.day);
  if (boundary == DayBoundary.maghrib && maghrib != null) {
    final p = maghrib.split(':');
    final h = int.tryParse(p[0]), m = int.tryParse(p.length > 1 ? p[1] : '');
    if (h != null && m != null && now.hour * 60 + now.minute >= h * 60 + m) {
      return isoDate(today.add(const Duration(days: 1)));
    }
  }
  return isoDate(today);
}

/// One day's totals for the history chart (MHS-05).
typedef DayTotals = ({String date, int good, int avoid});

/// The private daily review, stored only on this device (MHS-05, MHS-07):
/// `{days: {date: {deedId: count}}, manual: {date: [deedId]}, reviewed: [date]}`.
///
/// Counts the app knows (MHS-02) are written by [syncAuto]; once the user
/// changes an item by hand that day, their number stays.
class MuhasabaJournal extends ChangeNotifier {
  static const storageKey = 'muhasaba';

  final Future<KeyValueStore> Function() _store;
  MuhasabaJournal(this._store);

  final Map<String, Map<String, int>> _days = {};
  final Map<String, Set<String>> _manual = {};
  final Set<String> _reviewed = {};
  Future<void>? _loading;
  bool _loaded = false;
  bool get isLoaded => _loaded;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final saved = (await (await _store()).getJson(storageKey)).valueOrNull;
    _read(saved);
    _loaded = true;
    notifyListeners();
  }

  void _read(Object? saved) {
    _days.clear();
    _manual.clear();
    _reviewed.clear();
    if (saved is! Map) return;
    final days = saved['days'];
    if (days is Map) {
      for (final d in days.entries) {
        if (d.value is! Map) continue;
        _days['${d.key}'] = {
          for (final e in (d.value as Map).entries)
            if (e.value is int && (e.value as int) > 0)
              '${e.key}': e.value as int,
        };
      }
    }
    final manual = saved['manual'];
    if (manual is Map) {
      for (final d in manual.entries) {
        if (d.value is List) {
          _manual['${d.key}'] = {for (final id in d.value as List) '$id'};
        }
      }
    }
    final reviewed = saved['reviewed'];
    if (reviewed is List) _reviewed.addAll(reviewed.map((e) => '$e'));
  }

  Map<String, Object?> toJson() => {
    'days': {
      for (final d in _days.entries)
        if (d.value.isNotEmpty) d.key: d.value,
    },
    'manual': {
      for (final d in _manual.entries)
        if (d.value.isNotEmpty) d.key: d.value.toList()..sort(),
    },
    'reviewed': _reviewed.toList()..sort(),
  };

  void _save() {
    notifyListeners();
    final json = toJson();
    _store().then((s) => s.setJson(storageKey, json));
  }

  /// Every date with something recorded, oldest first.
  List<String> get dates =>
      (_days.keys.toSet()..addAll(_reviewed)).toList()..sort();

  Map<String, int> day(String date) => Map.unmodifiable(_days[date] ?? {});

  int count(String date, String id) => _days[date]?[id] ?? 0;

  bool isManual(String date, String id) => _manual[date]?.contains(id) ?? false;

  /// The user's own number for [id] on [date] (MHS-02 "can always correct").
  void setCount(String date, Deed deed, int value) {
    final max = deed.max;
    final v = value < 0 ? 0 : (max != null && value > max ? max : value);
    final day = _days.putIfAbsent(date, () => {});
    (_manual[date] ??= {}).add(deed.id);
    if (v == 0) {
      day.remove(deed.id);
    } else {
      day[deed.id] = v;
    }
    _save();
  }

  /// Writes the counts the app knows for [date], except items the user set.
  void syncAuto(String date, Map<String, int> auto) {
    final day = _days.putIfAbsent(date, () => {});
    final manual = _manual[date] ?? const {};
    var changed = false;
    for (final e in auto.entries) {
      if (manual.contains(e.key)) continue;
      final current = day[e.key] ?? 0;
      if (current == e.value) continue;
      if (e.value <= 0) {
        day.remove(e.key);
      } else {
        day[e.key] = e.value;
      }
      changed = true;
    }
    if (changed) _save();
  }

  bool isReviewed(String date) => _reviewed.contains(date);

  /// The evening check-in for [date] is done (MHS-04).
  void markReviewed(String date) {
    if (_reviewed.add(date)) _save();
  }

  int get reviewedDays => _reviewed.length;

  /// Totals per day for the [days] days ending at [end] (MHS-05).
  List<DayTotals> totals(DeedCatalog catalog, String end, int days) {
    final last = parseIsoDate(end);
    final good = {for (final d in catalog.good) d.id};
    return [
      for (var i = days - 1; i >= 0; i--)
        () {
          final date = isoDate(last.subtract(Duration(days: i)));
          var g = 0, a = 0;
          for (final e in (_days[date] ?? const <String, int>{}).entries) {
            if (good.contains(e.key)) {
              g += e.value;
            } else {
              a += e.value;
            }
          }
          return (date: date, good: g, avoid: a);
        }(),
    ];
  }

  /// The good deed done on the most of the [days] days ending at [end]
  /// ("most consistent deed", MHS-05), with how many days. Null if none.
  ({Deed deed, int days})? mostConsistent(
    DeedCatalog catalog,
    String end,
    int days,
  ) {
    final last = parseIsoDate(end);
    ({Deed deed, int days})? best;
    for (final deed in catalog.good) {
      var n = 0;
      for (var i = 0; i < days; i++) {
        final date = isoDate(last.subtract(Duration(days: i)));
        if ((_days[date]?[deed.id] ?? 0) > 0) n++;
      }
      if (n > 0 && (best == null || n > best.days)) {
        best = (deed: deed, days: n);
      }
    }
    return best;
  }

  /// Replaces everything with an exported copy (SET-02 import). Returns
  /// false, changing nothing, when [json] isn't a journal.
  bool importJson(Object? json) {
    if (json is! Map || json['days'] is! Map) return false;
    _read(json);
    _save();
    return true;
  }

  /// Delete all (MHS-07).
  Future<void> clear() async {
    _days.clear();
    _manual.clear();
    _reviewed.clear();
    notifyListeners();
    await (await _store()).remove(storageKey);
  }
}
