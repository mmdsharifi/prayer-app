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

/// True for a real `yyyy-mm-dd` date ("2026-02-31" and "2026-1-5" are not).
bool isIsoDate(String s) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return false;
  return isoDate(parseIsoDate(s)) == s;
}

/// The calendar date [days] after [d] (negative: before). Built from the
/// date's parts, so a daylight-saving change can't skip or repeat a day as
/// adding `Duration(days: n)` can.
DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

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
      return isoDate(addDays(today, 1));
    }
  }
  return isoDate(today);
}

/// One day's totals for the history chart (MHS-05).
typedef DayTotals = ({String date, int good, int avoid});

/// The private daily review, stored only on this device (MHS-05, MHS-07):
/// `{days: {date: {deedId: count}}, manual: {date: [deedId]}, reviewed: [date]}`.
///
/// Counts the app knows (MHS-02) are added by [addAuto]; once the user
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

  /// Writes run in order, so an older copy can never land after a newer
  /// one (or after [clear]).
  Future<void> _writes = Future.value();

  /// Resolves once everything changed so far is on disk.
  Future<void> get saved => _writes;

  void _write(Future<void> Function(KeyValueStore s) op) {
    _writes = _writes.then((_) async => op(await _store())).catchError((
      Object e,
    ) {
      debugPrint('muhasaba: saving failed ($e)');
    });
  }

  void _save() {
    notifyListeners();
    final json = toJson();
    _write((s) => s.setJson(storageKey, json));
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

  /// Adds [delta] of [deed], done just now, to [date] (MHS-02). Items the
  /// user set by hand that day keep their number.
  void addAuto(String date, Deed deed, int delta) {
    if (delta <= 0 || isManual(date, deed.id)) return;
    final day = _days.putIfAbsent(date, () => {});
    final max = deed.max;
    final v = (day[deed.id] ?? 0) + delta;
    final next = max != null && v > max ? max : v;
    if (next == day[deed.id]) return;
    day[deed.id] = next;
    _save();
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
          final date = isoDate(addDays(last, -i));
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
        final date = isoDate(addDays(last, -i));
        if ((_days[date]?[deed.id] ?? 0) > 0) n++;
      }
      if (n > 0 && (best == null || n > best.days)) {
        best = (deed: deed, days: n);
      }
    }
    return best;
  }

  /// Replaces everything with an exported copy (SET-02 import). Only real
  /// dates, known deeds and positive counts (capped at the deed's maximum)
  /// are kept. Returns how many days were restored, or null, changing
  /// nothing, when [json] isn't a journal.
  int? importJson(Object? json, DeedCatalog catalog) {
    if (json is! Map || json['days'] is! Map) return null;
    final days = <String, Map<String, int>>{};
    for (final d in (json['days'] as Map).entries) {
      final date = '${d.key}';
      if (!isIsoDate(date) || d.value is! Map) continue;
      final counts = <String, int>{};
      for (final e in (d.value as Map).entries) {
        final deed = catalog.byId('${e.key}');
        final v = e.value;
        if (deed == null || v is! int || v <= 0) continue;
        final max = deed.max;
        counts[deed.id] = max != null && v > max ? max : v;
      }
      if (counts.isNotEmpty) days[date] = counts;
    }
    final source = json['days'] as Map;
    if (source.isNotEmpty && days.isEmpty) return null;
    final manual = <String, Set<String>>{};
    final m = json['manual'];
    if (m is Map) {
      for (final d in m.entries) {
        final date = '${d.key}';
        if (!isIsoDate(date) || d.value is! List) continue;
        manual[date] = {
          for (final id in d.value as List)
            if (catalog.byId('$id') != null) '$id',
        };
      }
    }
    final reviewed = <String>{};
    final r = json['reviewed'];
    if (r is List) {
      for (final date in r) {
        if (date is String && isIsoDate(date)) reviewed.add(date);
      }
    }
    _days
      ..clear()
      ..addAll(days);
    _manual
      ..clear()
      ..addAll(manual);
    _reviewed
      ..clear()
      ..addAll(reviewed);
    _save();
    return days.length;
  }

  /// Whether anything is recorded (import asks before replacing it).
  bool get isEmpty => _days.values.every((d) => d.isEmpty) && _reviewed.isEmpty;

  /// Delete all (MHS-07).
  Future<void> clear() {
    _days.clear();
    _manual.clear();
    _reviewed.clear();
    notifyListeners();
    _write((s) => s.remove(storageKey));
    return _writes;
  }
}
