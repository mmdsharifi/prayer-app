import 'prayer_schedule.dart' show toMin;

enum ScenePhase { dawn, morning, noon, afternoon, sunset, evening, night, midnight }

ScenePhase phaseFor(DateTime now, Map<String, dynamic>? today) {
  final h = now.hour * 60.0 + now.minute;
  if (today == null) return ScenePhase.night;
  final fajr = toMin(today['fajr']);
  final sunrise = toMin(today['sunrise']);
  final dhuhr = toMin(today['dhuhr']);
  final asr = toMin(today['asr']);
  final maghrib = toMin(today['maghrib']);
  final isha = toMin(today['isha']);

  if (h >= fajr && h < sunrise) return ScenePhase.dawn;
  if (h >= sunrise && h < dhuhr) return ScenePhase.morning;
  if (h >= dhuhr && h < asr) return ScenePhase.noon;
  if (h >= asr && h < maghrib - 30) return ScenePhase.afternoon;
  if (h >= maghrib - 30 && h < maghrib + 45) return ScenePhase.sunset;
  if (h >= maghrib + 45 && h < isha + 90) return ScenePhase.evening;
  if (h >= 0 && h < fajr - 90) return ScenePhase.midnight;
  return ScenePhase.night;
}

bool isNightTheme(DateTime now, Map<String, dynamic>? today) {
  if (today == null) return true;
  final h = now.hour * 60.0 + now.minute;
  return h >= toMin(today['maghrib']) - 30 || h < toMin(today['fajr']);
}
