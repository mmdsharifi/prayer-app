import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'dhikr_model.dart';

class PrayerData {
  final Map<String, dynamic> times;
  final Map<String, int> months;
  Map<String, dynamic> azkar = const {};
  List<DhikrItem> fullMorningAzkar = const [];
  List<DhikrItem> fullEveningAzkar = const [];
  List<dynamic> schedule = const [];
  List hadiths = const [];
  List<dynamic> quranJuz = const [];
  PrayerData(this.times, this.months);

  static Future<PrayerData> load() async {
    final s = await rootBundle.loadString('assets/times.json');
    final j = jsonDecode(s);
    final d = PrayerData(
        j['times'], Map<String, dynamic>.from(j['months']).cast<String, int>());
    d.azkar = jsonDecode(await rootBundle.loadString('assets/azkar.json'));
    try {
      final fullAzkarJson =
          jsonDecode(await rootBundle.loadString('assets/azkar_full.json'));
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
    d.schedule =
        (jsonDecode(await rootBundle.loadString('assets/schedule.json')))['schedule_rules'];
    d.hadiths = (jsonDecode(await rootBundle.loadString('assets/hadith.json')))['hadiths'];
    try {
      d.quranJuz = (jsonDecode(await rootBundle.loadString('assets/quran_juz.json')))['juz_list'];
    } catch (_) {
      d.quranJuz = [];
    }
    return d;
  }
}
