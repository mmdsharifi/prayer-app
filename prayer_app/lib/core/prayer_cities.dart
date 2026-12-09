import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

/// A city with an official prayer-time table in `assets/prayer_times/`
/// (built by `tool/extract_prayer_times.py`).
class PrayerCity {
  final int id;
  final String name;
  final String province;
  final double latitude;
  final double longitude;

  /// Asr in the table follows the Hanafi rule.
  final bool hanafi;

  const PrayerCity({
    required this.id,
    required this.name,
    required this.province,
    required this.latitude,
    required this.longitude,
    this.hanafi = false,
  });

  static const bukan = PrayerCity(
    id: 22,
    name: 'بوکان',
    province: 'آذربایجان غربی',
    latitude: 36.521111,
    longitude: 46.208889,
  );

  factory PrayerCity.fromJson(Map<String, dynamic> j) => PrayerCity(
    id: (j['id'] as num).toInt(),
    name: j['name'] as String,
    province: j['province'] as String? ?? '',
    latitude: (j['lat'] as num).toDouble(),
    longitude: (j['lon'] as num).toDouble(),
    hanafi: j['hanafi'] == true,
  );

  @override
  bool operator ==(Object other) => other is PrayerCity && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class PrayerCityCatalog {
  static const asset = 'assets/prayer_times/cities.json';
  static String timesAsset(int cityId) => 'assets/prayer_times/$cityId.json';

  final List<PrayerCity> cities;
  final int defaultCityId;

  const PrayerCityCatalog(this.cities, {this.defaultCityId = 22});

  /// Used before the catalog loads, and as a last resort.
  static const fallback = PrayerCityCatalog([PrayerCity.bukan]);

  factory PrayerCityCatalog.parse(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    final cities = [
      for (final c in (j['cities'] as List))
        PrayerCity.fromJson(Map<String, dynamic>.from(c as Map)),
    ];
    if (cities.isEmpty) return fallback;
    return PrayerCityCatalog(
      cities,
      defaultCityId: (j['default_city_id'] as num?)?.toInt() ?? 22,
    );
  }

  static Future<PrayerCityCatalog> load({AssetBundle? bundle}) async {
    try {
      return PrayerCityCatalog.parse(
        await (bundle ?? rootBundle).loadString(asset),
      );
    } catch (_) {
      return fallback;
    }
  }

  PrayerCity? find(int id) {
    for (final c in cities) {
      if (c.id == id) return c;
    }
    return null;
  }

  PrayerCity get defaultCity => find(defaultCityId) ?? cities.first;

  /// [id] if it is in the catalog, otherwise the default city.
  PrayerCity resolve(int id) => find(id) ?? defaultCity;

  PrayerCity? findByName(String name) {
    final n = name.trim();
    for (final c in cities) {
      if (c.name == n) return c;
    }
    return null;
  }

  /// Cities grouped by province (provinces and cities in Persian order).
  Map<String, List<PrayerCity>> byProvince() {
    final sorted = [...cities]
      ..sort((a, b) {
        final p = comparePersian(a.province, b.province);
        return p != 0 ? p : comparePersian(a.name, b.name);
      });
    final out = <String, List<PrayerCity>>{};
    for (final c in sorted) {
      out
          .putIfAbsent(c.province.isEmpty ? 'سایر' : c.province, () => [])
          .add(c);
    }
    return out;
  }

  /// Cities whose name or province contains [query] (Arabic/Persian letter
  /// variants are treated as equal).
  List<PrayerCity> search(String query) {
    final q = normalizePersian(query.trim());
    if (q.isEmpty) return cities;
    return [
      for (final c in cities)
        if (normalizePersian(c.name).contains(q) ||
            normalizePersian(c.province).contains(q))
          c,
    ];
  }
}

const _persianAlphabet = 'آاأإبپتثجچحخدذرزژسشصضطظعغفقکگلمنوهیئ';

int _rank(int rune) {
  final ch = String.fromCharCode(rune);
  final i = _persianAlphabet.indexOf(normalizePersian(ch));
  return i < 0 ? 1000 + rune : i;
}

/// Orders strings by the Persian alphabet (پ after ب, گ after ک, …).
int comparePersian(String a, String b) {
  final ra = a.runes.toList(), rb = b.runes.toList();
  for (var i = 0; i < ra.length && i < rb.length; i++) {
    final d = _rank(ra[i]) - _rank(rb[i]);
    if (d != 0) return d;
  }
  return ra.length - rb.length;
}

String normalizePersian(String s) => s
    .replaceAll('ي', 'ی')
    .replaceAll('ى', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAll('‌', ' ')
    .toLowerCase();

/// Jalali "month-day" key for day [dayOfYear] (1 = 1 Farvardin), matching the
/// keys of `PrayerData.times`.
String jalaliKeyForDayOfYear(int dayOfYear) {
  if (dayOfYear <= 186) {
    return '${(dayOfYear - 1) ~/ 31 + 1}-${(dayOfYear - 1) % 31 + 1}';
  }
  if (dayOfYear <= 336) {
    final d = dayOfYear - 187;
    return '${d ~/ 30 + 7}-${d % 30 + 1}';
  }
  return '12-${dayOfYear - 336}';
}

/// Parses a city file into the `PrayerData.times` shape:
/// `{"m-d": {"fajr": "5:04", "sunrise": ..., ...}}`.
Map<String, dynamic> parseCityTimes(String json) {
  final j = jsonDecode(json) as Map<String, dynamic>;
  final keys = (j['keys'] as List).cast<String>();
  final days = (j['days'] as List).cast<String>();
  final out = <String, dynamic>{};
  for (var i = 0; i < days.length; i++) {
    final values = days[i].split(' ');
    if (values.length != keys.length) continue;
    out[jalaliKeyForDayOfYear(i + 1)] = {
      for (var k = 0; k < keys.length; k++) keys[k]: values[k],
    };
  }
  return out;
}

Future<Map<String, dynamic>> loadCityTimes(
  int cityId, {
  AssetBundle? bundle,
}) async => parseCityTimes(
  await (bundle ?? rootBundle).loadString(PrayerCityCatalog.timesAsset(cityId)),
);
