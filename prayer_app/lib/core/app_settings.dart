import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_cities.dart';
import 'prayer_data.dart';
import 'prayer_schedule.dart' show AppThemeMode;

const prayerKeys = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];

/// Fixed UTC offsets offered in settings (no DST; Iran has had none since 2022).
const timeZoneOffsets = <int>[
  -600, -480, -420, -360, -300, -240, -180, 0, 60, 120, 180, 210, 240, 270, //
  300, 330, 345, 360, 420, 480, 540, 600,
];

/// Iran Standard Time; the prayer tables are published in it.
const iranUtcOffsetMinutes = 210;

String formatUtcOffset(int minutes) {
  final sign = minutes < 0 ? '−' : '+';
  final m = minutes.abs();
  final mm = m % 60;
  return 'UTC$sign${m ~/ 60}${mm == 0 ? '' : ':${mm.toString().padLeft(2, '0')}'}';
}

/// When a Muhasaba day closes (MHS-06).
enum DayBoundary {
  midnight('نیمه‌شب'),
  maghrib('مغرب (روز اسلامی)');

  final String labelFa;
  const DayBoundary(this.labelFa);
}

/// The local reminders a user can turn on (NTF-01). All are off by default.
enum ReminderKind {
  muhasaba('مرور شبانهٔ محاسبه', 'پس از عشا'),
  morning('اذکار صبح', 'ربع ساعت پس از اذان صبح'),
  evening('اذکار عصر', 'ربع ساعت پس از اذان عصر'),
  kahf('سورهٔ کهف و صلوات', 'پنجشنبه هنگام مغرب'),
  duha('نماز ضحی', 'بیست دقیقه پس از طلوع آفتاب');

  final String labelFa;
  final String whenFa;
  const ReminderKind(this.labelFa, this.whenFa);
}

@immutable
class AppSettings {
  /// A [PrayerCity.id] from the bundled catalog.
  final int cityId;

  /// Null means "follow the device's time zone".
  final int? utcOffsetMinutes;

  /// Minutes added to each prayer (keys from [prayerKeys]).
  final Map<String, int> adjustments;
  final AppThemeMode themeMode;

  /// Show da'if (weak) adhkar and du'as, labelled (MOM-27, D-12). Off by default.
  final bool showWeakNarrations;

  /// Keep a dhikr's recitation on the device once it has played (DHK-05),
  /// so it plays offline next time. On by default.
  final bool saveDhikrAudio;

  /// When the Muhasaba day closes (MHS-06); midnight by default.
  final DayBoundary dayBoundary;

  /// Minutes after isha for the evening review reminder (MHS-04).
  final int reviewMinutesAfterIsha;

  /// Reminders the user turned on (NTF-01).
  final Set<ReminderKind> reminders;

  const AppSettings({
    this.cityId = 22,
    this.utcOffsetMinutes = iranUtcOffsetMinutes,
    this.adjustments = const {},
    this.themeMode = AppThemeMode.system,
    this.showWeakNarrations = false,
    this.saveDhikrAudio = true,
    this.dayBoundary = DayBoundary.midnight,
    this.reviewMinutesAfterIsha = 60,
    this.reminders = const {},
  });

  static const defaults = AppSettings();

  AppSettings copyWith({
    int? cityId,
    int? Function()? utcOffsetMinutes,
    Map<String, int>? adjustments,
    AppThemeMode? themeMode,
    bool? showWeakNarrations,
    bool? saveDhikrAudio,
    DayBoundary? dayBoundary,
    int? reviewMinutesAfterIsha,
    Set<ReminderKind>? reminders,
  }) => AppSettings(
    cityId: cityId ?? this.cityId,
    utcOffsetMinutes: utcOffsetMinutes != null
        ? utcOffsetMinutes()
        : this.utcOffsetMinutes,
    adjustments: adjustments ?? this.adjustments,
    themeMode: themeMode ?? this.themeMode,
    showWeakNarrations: showWeakNarrations ?? this.showWeakNarrations,
    saveDhikrAudio: saveDhikrAudio ?? this.saveDhikrAudio,
    dayBoundary: dayBoundary ?? this.dayBoundary,
    reviewMinutesAfterIsha:
        reviewMinutesAfterIsha ?? this.reviewMinutesAfterIsha,
    reminders: reminders ?? this.reminders,
  );

  Map<String, dynamic> toJson() => {
    'cityId': cityId,
    'utcOffsetMinutes': utcOffsetMinutes,
    'adjustments': adjustments,
    'themeMode': themeMode.name,
    'showWeakNarrations': showWeakNarrations,
    'saveDhikrAudio': saveDhikrAudio,
    'dayBoundary': dayBoundary.name,
    'reviewMinutesAfterIsha': reviewMinutesAfterIsha,
    'reminders': [
      for (final r in ReminderKind.values)
        if (reminders.contains(r)) r.name,
    ],
  };

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    const d = AppSettings.defaults;
    return AppSettings(
      cityId: (j['cityId'] as num?)?.toInt() ?? d.cityId,
      utcOffsetMinutes: j.containsKey('utcOffsetMinutes')
          ? (j['utcOffsetMinutes'] as num?)?.toInt()
          : d.utcOffsetMinutes,
      adjustments: {
        for (final e in ((j['adjustments'] as Map?) ?? const {}).entries)
          if (e.value is num &&
              (e.value as num) != 0 &&
              prayerKeys.contains(e.key))
            e.key.toString(): (e.value as num).toInt().clamp(-60, 60),
      },
      themeMode: AppThemeMode.values.firstWhere(
        (e) => e.name == j['themeMode'],
        orElse: () => d.themeMode,
      ),
      showWeakNarrations: j['showWeakNarrations'] == true,
      saveDhikrAudio: j['saveDhikrAudio'] != false,
      dayBoundary:
          DayBoundary.values.asNameMap()[j['dayBoundary']] ?? d.dayBoundary,
      reviewMinutesAfterIsha:
          ((j['reviewMinutesAfterIsha'] as num?)?.toInt() ??
                  d.reviewMinutesAfterIsha)
              .clamp(0, 240),
      reminders: {
        for (final n in (j['reminders'] as List?) ?? const [])
          ?ReminderKind.values.asNameMap()[n],
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      jsonEncode(toJson()) == jsonEncode(other.toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Holds the user's settings and persists every change.
class SettingsController extends ChangeNotifier {
  static const prefsKey = 'app_settings_v2';

  /// The first release stored a city name and coordinates under this key.
  static const legacyPrefsKey = 'app_settings_v1';

  AppSettings _value;
  SettingsController([this._value = AppSettings.defaults]) {
    AppClock.configure(_value);
  }

  AppSettings get value => _value;

  /// Loads saved settings. A saved city missing from [catalog] falls back to
  /// the catalog's default.
  Future<void> load({
    PrayerCityCatalog catalog = PrayerCityCatalog.fallback,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      AppSettings? loaded;
      if (raw != null) {
        loaded = AppSettings.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map),
        );
      } else {
        final legacy = prefs.getString(legacyPrefsKey);
        if (legacy != null) {
          final j = Map<String, dynamic>.from(jsonDecode(legacy) as Map);
          final city = catalog.findByName(j['cityName'] as String? ?? '');
          loaded = AppSettings.fromJson({
            ...j,
            'cityId': city?.id ?? catalog.defaultCityId,
          });
        }
      }
      if (loaded != null) {
        _set(loaded.copyWith(cityId: catalog.resolve(loaded.cityId).id));
      }
    } catch (_) {
      // Corrupt or unavailable storage: keep defaults.
    }
  }

  Future<void> update(AppSettings next) async {
    if (next == _value) return;
    _set(next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, jsonEncode(next.toJson()));
    } catch (_) {}
  }

  Future<void> reset() => update(AppSettings.defaults);

  void _set(AppSettings v) {
    _value = v;
    AppClock.configure(v);
    notifyListeners();
  }
}

/// "Now" as wall-clock time in the user's chosen time zone.
class AppClock {
  static int? _offsetMinutes = iranUtcOffsetMinutes;

  static void configure(AppSettings s) => _offsetMinutes = s.utcOffsetMinutes;

  /// The real instant of [wall], a time in the app's clock (as [now] gives
  /// and the prayer tables use). Scheduled reminders need it (NTF-02).
  static DateTime toInstant(DateTime wall) {
    final offset = _offsetMinutes;
    if (offset == null) {
      return DateTime(
        wall.year,
        wall.month,
        wall.day,
        wall.hour,
        wall.minute,
      ).toUtc();
    }
    return DateTime.utc(
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
    ).subtract(Duration(minutes: offset));
  }

  static DateTime now() {
    final offset = _offsetMinutes;
    if (offset == null) return DateTime.now();
    final u = DateTime.now().toUtc().add(Duration(minutes: offset));
    return DateTime(
      u.year,
      u.month,
      u.day,
      u.hour,
      u.minute,
      u.second,
      u.millisecond,
    );
  }
}

/// [base] with the chosen city's table ([cityTimes], from [loadCityTimes]) and
/// the user's per-prayer adjustments applied.
PrayerData applyPrayerSettings(
  PrayerData base,
  AppSettings s,
  Map<String, dynamic> cityTimes,
) {
  final adj = s.adjustments;
  if (adj.values.every((v) => v == 0)) return base.withTimes(cityTimes);
  return base.withTimes({
    for (final e in cityTimes.entries)
      if (e.value is Map)
        e.key: {
          for (final r in (e.value as Map).entries)
            r.key.toString(): shiftTime(r.value.toString(), adj[r.key] ?? 0),
        },
  });
}

/// "H:MM" moved by [minutes], wrapping around midnight.
String shiftTime(String hm, int minutes) {
  if (minutes == 0) return hm;
  final p = hm.split(':');
  if (p.length != 2) return hm;
  final total =
      ((int.parse(p[0]) * 60 + int.parse(p[1]) + minutes) % 1440 + 1440) % 1440;
  return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
}
