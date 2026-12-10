import 'dhikr_model.dart';
import 'moments/moment_rule.dart';

/// Jalali month lengths (Esfand has 30 days in leap years).
const jalaliMonthLengths = <String, int>{
  'فروردین': 31, 'اردیبهشت': 31, 'خرداد': 31, 'تیر': 31, 'مرداد': 31, 'شهریور': 31,
  'مهر': 30, 'آبان': 30, 'آذر': 30, 'دی': 30, 'بهمن': 30, 'اسفند': 30,
};

class PrayerData {
  /// Prayer times keyed by Jalali "month-day"; filled from the chosen city's
  /// table (see `prayer_cities.dart`).
  final Map<String, dynamic> times;
  final Map<String, int> months;
  Map<String, dynamic> azkar = const {};
  List<DhikrItem> fullMorningAzkar = const [];
  List<DhikrItem> fullEveningAzkar = const [];
  List<dynamic> schedule = const [];
  List hadiths = const [];
  List<dynamic> quranJuz = const [];

  /// Moment engine rules from `assets/moments.json` (MOM-26).
  List<MomentRule> moments = const [];
  PrayerData(this.times, this.months);

  /// A copy sharing all content except the prayer-times table.
  PrayerData withTimes(Map<String, dynamic> newTimes) => PrayerData(newTimes, months)
    ..azkar = azkar
    ..fullMorningAzkar = fullMorningAzkar
    ..fullEveningAzkar = fullEveningAzkar
    ..schedule = schedule
    ..hadiths = hadiths
    ..quranJuz = quranJuz
    ..moments = moments;

}
