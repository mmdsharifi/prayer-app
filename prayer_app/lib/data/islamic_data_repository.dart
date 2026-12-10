import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../core/dhikr_model.dart';
import '../core/moments/moment_rule.dart';
import 'package:http/http.dart' as http;
import '../core/prayer_data.dart';

/// Abstract Port / Seam for Islamic Content & Environmental Weather Data
abstract class IslamicDataRepository {
  Future<PrayerData> loadData();
  Future<Map<String, dynamic>?> fetchWeather({
    double lat = 36.5211,
    double lon = 46.2089,
  });
}

/// Offline / Asset-based Adapter
class AssetIslamicDataRepository implements IslamicDataRepository {
  const AssetIslamicDataRepository();

  @override
  Future<PrayerData> loadData() async {
    // Fetch every file at once: on the web each is a network round trip, and
    // loading them one after another kept the splash up for ~2s longer.
    Future<String?> load(String path) =>
        rootBundle.loadString(path).then<String?>((v) => v, onError: (_) => null);
    final files = await Future.wait([
      rootBundle.loadString('assets/azkar.json'),
      load('assets/azkar_full.json'),
      rootBundle.loadString('assets/schedule.json'),
      rootBundle.loadString('assets/hadith.json'),
      load('assets/quran_juz.json'),
      load('assets/moments.json'),
    ]);

    // Prayer times are per city and loaded separately (loadCityTimes).
    final d = PrayerData(const {}, jalaliMonthLengths);
    d.azkar = jsonDecode(files[0]!);
    try {
      final fullAzkarJson = jsonDecode(files[1]!);
      d.fullMorningAzkar = ((fullAzkarJson['morning'] as List?) ?? [])
          .map((e) => DhikrItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      d.fullEveningAzkar = ((fullAzkarJson['evening'] as List?) ?? [])
          .map((e) => DhikrItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      d.fullMorningAzkar = [];
      d.fullEveningAzkar = [];
    }
    d.schedule = jsonDecode(files[2]!)['schedule_rules'];
    d.hadiths = jsonDecode(files[3]!)['hadiths'];
    try {
      d.quranJuz = jsonDecode(files[4]!)['juz_list'];
    } catch (_) {
      d.quranJuz = [];
    }
    try {
      d.moments = MomentRule.listFromJson(jsonDecode(files[5]!));
    } catch (e) {
      // A broken rules file must not take Home down; the data test catches it.
      d.moments = const [];
    }
    return d;
  }

  @override
  Future<Map<String, dynamic>?> fetchWeather({
    double lat = 36.5211,
    double lon = 46.2089,
  }) async {
    return {
      'temp': 20.0,
      'code': 0,
    };
  }
}

/// Production Network + Asset Fallback Adapter
class HttpIslamicDataRepository implements IslamicDataRepository {
  final AssetIslamicDataRepository _fallback = const AssetIslamicDataRepository();
  final http.Client _client;

  HttpIslamicDataRepository({http.Client? client})
      : _client = client ?? http.Client();

  @override
  Future<PrayerData> loadData() async {
    return _fallback.loadData();
  }

  @override
  Future<Map<String, dynamic>?> fetchWeather({
    double lat = 36.5211,
    double lon = 46.2089,
  }) async {
    try {
      final url = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code,wind_speed_10m,is_day',
      );
      final res = await _client.get(url).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body);
        final cur = j['current'];
        return {
          'temp': (cur['temperature_2m'] as num).toDouble(),
          'code': cur['weather_code'] as int,
          if (cur['is_day'] is num) 'day': cur['is_day'] != 0,
          if (cur['wind_speed_10m'] is num)
            'wind': (cur['wind_speed_10m'] as num).toDouble(),
        };
      }
    } catch (_) {
      // Graceful fallback on network failure
    }
    return null;
  }
}
