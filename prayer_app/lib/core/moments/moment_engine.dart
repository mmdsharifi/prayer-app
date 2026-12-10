/// The Moment engine (spec 000 §4): a pure function from "now" to the dhikr
/// and reminders that fit it. No I/O, so tests drive it with a fixed clock.
library;

import '../prayer_data.dart';
import '../prayer_schedule.dart' show gregorianToHijri, jalaliToday;
import 'moment_rule.dart';

export 'moment_rule.dart';

/// Current weather as the engine sees it (MOM-08…11, MOM-25).
class MomentWeather {
  /// Open-Meteo WMO `weather_code`.
  final int code;
  final double? windKmh;

  /// When rain was last observed, for "rain just stopped" (MOM-08b).
  final DateTime? lastRainAt;

  const MomentWeather({required this.code, this.windKmh, this.lastRainAt});

  /// Rain, drizzle, showers and thunderstorms.
  static bool isRainCode(int c) =>
      (c >= 51 && c <= 67) || (c >= 80 && c <= 82) || c >= 95;
}

/// Wind from this speed counts as strong (MOM-10).
const strongWindKmh = 40.0;

/// "Rain just stopped" lasts this long (MOM-08b).
const rainStoppedFor = Duration(hours: 2);

class MomentContext {
  /// Wall-clock time in the user's chosen zone ([AppClock.now], MOM-24).
  final DateTime now;

  /// Prayer times (`HH:mm`, with the user's adjustments) by day offset from
  /// today: -1, 0, 1 and 2. Windows crossing midnight need the neighbours.
  final Map<int, Map<String, String>> times;

  /// Null when there is no weather data (offline): weather rules are skipped.
  final MomentWeather? weather;
  final bool morningDone;
  final bool eveningDone;

  /// Show da'if items, labelled (MOM-27, off by default).
  final bool includeWeak;

  /// Rules the user hid for today (MOM-33).
  final Set<String> hidden;

  /// Days added to the calculated Hijri date (CAL-04 correction).
  final int hijriOffsetDays;

  const MomentContext({
    required this.now,
    required this.times,
    this.weather,
    this.morningDone = false,
    this.eveningDone = false,
    this.includeWeak = false,
    this.hidden = const {},
    this.hijriOffsetDays = 0,
  });

  /// Builds the times map from the city's Jalali-keyed table.
  static Map<int, Map<String, String>> timesFromData(
    PrayerData data,
    DateTime now,
  ) {
    Map<String, String> forDay(int offset) {
      final jt = jalaliToday(now.add(Duration(days: offset)));
      final raw = data.times['${jt.month}-${jt.day}'];
      if (raw is! Map) return const {};
      return {
        for (final e in raw.entries)
          if (e.value is String) e.key.toString(): e.value as String,
      };
    }

    return {for (final o in const [-1, 0, 1, 2]) o: forDay(o)};
  }
}

/// One card in the carousel.
class Recommendation {
  final MomentRule rule;

  /// When the matched window closes; null for open-ended (weather) moments.
  final DateTime? windowEnd;

  const Recommendation(this.rule, this.windowEnd);

  String get id => rule.id;
  int get priority => rule.priority;

  @override
  String toString() => 'Recommendation($id, $priority, ends $windowEnd)';
}

const maxRecommendations = 6;
const _prayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

/// Ranked by priority, then by how soon the window ends (MOM-20), deduplicated,
/// at most [maxRecommendations]; the fallback only when nothing else is
/// active (MOM-21).
List<Recommendation> recommend(List<MomentRule> rules, MomentContext ctx) {
  final e = _Eval(ctx);
  bool allowed(MomentRule r) =>
      !ctx.hidden.contains(r.id) &&
      (ctx.includeWeak || r.grade != Grade.daif) &&
      !(r.hideWhenDone == 'morning' && ctx.morningDone) &&
      !(r.hideWhenDone == 'evening' && ctx.eveningDone);

  final out = <Recommendation>[];
  final seen = <String>{};
  for (final r in rules) {
    if (r.fallback || !allowed(r) || seen.contains(r.id)) continue;
    final m = e.match(r);
    if (m == null) continue;
    seen.add(r.id);
    out.add(Recommendation(r, m.end == null ? null : e.toLocal(m.end!)));
  }
  out.sort((a, b) {
    final p = b.priority.compareTo(a.priority);
    if (p != 0) return p;
    final ae = a.windowEnd, be = b.windowEnd;
    if (ae == null || be == null) return ae == null ? (be == null ? 0 : 1) : -1;
    return ae.compareTo(be);
  });
  if (out.isEmpty) {
    for (final r in rules) {
      if (r.fallback && allowed(r)) return [Recommendation(r, null)];
    }
  }
  return out.take(maxRecommendations).toList();
}

/// The next instant after [MomentContext.now] when [recommend] may change
/// (MOM-32): a window opens or closes, the Islamic day turns at maghrib, or
/// the calendar day turns (hidden-for-today resets). Null if unknown.
DateTime? nextMomentChange(List<MomentRule> rules, MomentContext ctx) {
  final e = _Eval(ctx);
  final now = e.now;
  final candidates = <DateTime>[
    DateTime.utc(now.year, now.month, now.day + 1),
  ];
  void add(DateTime? t) {
    if (t != null && t.isAfter(now)) candidates.add(t);
  }

  for (final o in const [0, 1]) {
    add(e.at(o, 'maghrib'));
  }
  final rain = ctx.weather?.lastRainAt;
  if (rain != null) add(e.toWall(rain).add(rainStoppedFor));
  for (final r in rules) {
    for (final w in r.when) {
      if (w.afterPrayers != null) {
        for (final o in const [-1, 0, 1]) {
          for (final p in _prayers) {
            final s = e.at(o, p);
            add(s);
            add(s?.add(Duration(minutes: w.afterPrayers!)));
          }
        }
      }
      if (w.hasWindow) {
        for (final o in const [-1, 0, 1]) {
          final win = e.window(w, o);
          add(win?.start);
          add(win?.end);
        }
      }
    }
  }
  candidates.sort();
  return e.toLocal(candidates.first);
}

/// Evaluation in wall-clock time. Everything is kept in UTC-tagged
/// [DateTime]s so daylight-saving shifts never move a boundary.
class _Eval {
  final MomentContext ctx;
  final DateTime now;
  late final DateTime today = DateTime.utc(now.year, now.month, now.day);

  _Eval(this.ctx) : now = _wall(ctx.now);

  static DateTime _wall(DateTime t) => DateTime.utc(
    t.year, t.month, t.day, t.hour, t.minute, t.second, t.millisecond,
  );

  DateTime toWall(DateTime t) => _wall(t);

  DateTime toLocal(DateTime t) =>
      DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);

  /// Prayer [key] on day [offset] from today, or null if unknown.
  DateTime? at(int offset, String key) {
    final v = ctx.times[offset]?[key];
    if (v == null) return null;
    final p = v.split(':');
    final h = int.tryParse(p[0]), m = int.tryParse(p.length > 1 ? p[1] : '');
    if (h == null || m == null) return null;
    return DateTime.utc(today.year, today.month, today.day + offset, h, m);
  }

  static final _expr = RegExp(r'^([a-z]+)(?:([+-])(\d+))?$');

  /// A boundary like `sunrise+20` on day [offset].
  DateTime? boundary(String expr, int offset) {
    if (expr == 'lastThird') {
      final m = at(offset, 'maghrib'), f = at(offset + 1, 'fajr');
      if (m == null || f == null) return null;
      return m.add(f.difference(m) * 2 ~/ 3);
    }
    final g = _expr.firstMatch(expr);
    if (g == null) return null;
    final base = at(offset, g.group(1)!);
    if (base == null || g.group(2) == null) return base;
    final n = int.parse(g.group(3)!);
    return base.add(Duration(minutes: g.group(2) == '+' ? n : -n));
  }

  /// The window opening on day [offset]; it ends on the next day when its
  /// end comes before its start (MOM-22).
  ({DateTime start, DateTime end})? window(MomentWhen w, int offset) {
    final start = boundary(w.from!, offset);
    if (start == null) return null;
    var end = boundary(w.to!, offset);
    if (end != null && !end.isAfter(start)) end = boundary(w.to!, offset + 1);
    if (end == null) return null;
    return (start: start, end: end);
  }

  /// The Gregorian date whose daytime the Islamic day at [t] ends with: it
  /// turns at maghrib, not midnight (MOM-23).
  DateTime islamicDate(DateTime t) {
    final date = DateTime.utc(t.year, t.month, t.day);
    final offset = date.difference(today).inDays;
    final maghrib = at(offset, 'maghrib');
    return maghrib != null && !t.isBefore(maghrib)
        ? DateTime.utc(date.year, date.month, date.day + 1)
        : date;
  }

  /// When the Islamic day containing [t] ends (its maghrib).
  DateTime? islamicDayEnd(DateTime t) {
    final d = islamicDate(t);
    return at(d.difference(today).inDays, 'maghrib');
  }

  bool calendarOk(MomentWhen w, DateTime t) {
    if (!w.hasCalendar) return true;
    final d = islamicDate(t);
    if (w.weekdays != null && !w.weekdays!.contains(d.weekday)) return false;
    final shifted = d.add(Duration(days: ctx.hijriOffsetDays));
    final hj = gregorianToHijri(shifted.year, shifted.month, shifted.day);
    if (w.hijriMonth != null && hj.month != w.hijriMonth) return false;
    final r = w.hijriDays;
    if (r != null && (hj.day < r.from || hj.day > r.to)) return false;
    return true;
  }

  bool weatherOk(WeatherTrigger t) {
    final w = ctx.weather;
    if (w == null) return false; // offline: skipped silently (MOM-25)
    final c = w.code;
    final raining = MomentWeather.isRainCode(c);
    switch (t) {
      case WeatherTrigger.rain:
        return raining;
      case WeatherTrigger.heavyRain:
        return const {65, 67, 82, 95, 96, 99}.contains(c);
      case WeatherTrigger.thunder:
        return c >= 95;
      case WeatherTrigger.snow:
        return (c >= 71 && c <= 77) || c == 85 || c == 86;
      case WeatherTrigger.wind:
        return (w.windKmh ?? 0) >= strongWindKmh;
      case WeatherTrigger.rainStopped:
        final last = w.lastRainAt;
        if (raining || last == null) return false;
        final since = now.difference(_wall(last));
        return !since.isNegative && since <= rainStoppedFor;
    }
  }

  /// Whether [r] is active now, and when its window ends.
  ({DateTime? end})? match(MomentRule r) {
    ({DateTime? end})? best;
    for (final w in r.when) {
      final m = _matchWhen(w);
      if (m == null) continue;
      // Several alternatives may match: keep the one that lasts longest.
      if (best == null ||
          best.end != null && (m.end == null || m.end!.isAfter(best.end!))) {
        best = m;
      }
    }
    return best;
  }

  ({DateTime? end})? _matchWhen(MomentWhen w) {
    if (w.weather != null && !weatherOk(w.weather!)) return null;
    final after = w.afterPrayers;
    if (after != null) {
      for (final o in const [-1, 0]) {
        for (final p in _prayers) {
          final s = at(o, p);
          if (s == null) continue;
          final end = s.add(Duration(minutes: after));
          if (!now.isBefore(s) && now.isBefore(end) && calendarOk(w, s)) {
            return (end: end);
          }
        }
      }
      return null;
    }
    if (w.hasWindow) {
      for (final o in const [-1, 0]) {
        final win = window(w, o);
        if (win == null) continue;
        // Calendar rules use the Islamic date at the window's start, so a
        // window that crosses maghrib keeps the day it opened on.
        if (!now.isBefore(win.start) &&
            now.isBefore(win.end) &&
            calendarOk(w, win.start)) {
          return (end: win.end);
        }
      }
      return null;
    }
    if (!calendarOk(w, now)) return null;
    return (end: w.hasCalendar ? islamicDayEnd(now) : null);
  }
}
