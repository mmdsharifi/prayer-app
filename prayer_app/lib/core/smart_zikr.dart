import 'prayer_data.dart';
import 'prayer_schedule.dart';

/// Resolve a schedule boundary like "fajr", "sunrise+25", "dhuhr-20"
double resolveBoundary(String expr, Map<String, dynamic> today) {
  if (expr == 'always') return -1;
  final plusMatch = RegExp(r'^([a-z]+)\+(\d+)$').firstMatch(expr);
  final minusMatch = RegExp(r'^([a-z]+)-(\d+)$').firstMatch(expr);
  if (plusMatch != null) return toMin(today[plusMatch.group(1)]!) + double.parse(plusMatch.group(2)!);
  if (minusMatch != null) return toMin(today[minusMatch.group(1)]!) - double.parse(minusMatch.group(2)!);
  return toMin(today[expr]!);
}

/// Calculate the next upcoming prayer time and countdown Duration
({String label, String time, Duration delta})? calculateNextPrayer(PrayerData data, DateTime now) {
  final jt = jalaliToday(now);
  final today = data.times['${jt.month}-${jt.day}'];
  if (today == null) return null;
  const order = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
  final nowMin = now.hour * 60 + now.minute;
  for (final k in order) {
    final val = today[k];
    if (val == null) continue;
    final parts = (val as String).split(':');
    final t = int.parse(parts[0]) * 60 + int.parse(parts[1]);
    if (t > nowMin) {
      return (
        label: prayerLabels[k]!,
        time: val,
        delta: Duration(minutes: t - nowMin)
      );
    }
  }
  final nd = jalaliToday(now.add(const Duration(days: 1)));
  final tm = data.times['${nd.month}-${nd.day}'];
  if (tm == null || tm['fajr'] == null) return null;
  final parts = (tm['fajr'] as String).split(':');
  final t = int.parse(parts[0]) * 60 + int.parse(parts[1]);
  return (
    label: prayerLabels['fajr']!,
    time: tm['fajr'] as String,
    delta: Duration(minutes: t - nowMin + 24 * 60)
  );
}

/// Smart azkar suggestion based on current time vs schedule rules
Map<String, dynamic> getSmartZikr(PrayerData data, DateTime now) {
  final jt = jalaliToday(now);
  final today = data.times['${jt.month}-${jt.day}'];
  if (today == null) return {'label': 'ذکر', 'arabic': '', 'note': '', 'active': false};
  final nowMin = (now.hour * 60 + now.minute).toDouble();

  // Priority: find active window
  for (final rule in data.schedule) {
    final from = rule['from'] as String;
    final to = rule['to'] as String;
    if (from == 'always') continue;
    final f = resolveBoundary(from, today);
    double t;
    if (to == 'fajr') {
      t = resolveBoundary('fajr', today) + 24 * 60;
    } else {
      t = resolveBoundary(to, today);
    }
    double nf = f, nt = t;
    if (nt < nf) {
      if (nowMin < nf) {
        nf -= 24 * 60;
      } else {
        nt += 24 * 60;
      }
    }
    if (nowMin >= nf && nowMin < nt) {
      return {'label': rule['label'], 'arabic': rule['arabic'], 'note': rule['note'], 'active': true};
    }
  }
  // Fallback: general zikr
  final gen = data.schedule.firstWhere((r) => r['from'] == 'always', orElse: () => {});
  if (gen.isNotEmpty) {
    return {'label': gen['label'], 'arabic': gen['arabic'], 'note': gen['note'], 'active': false};
  }
  return {'label': '', 'arabic': '', 'note': '', 'active': false};
}
