import 'package:flutter/foundation.dart';

import '../prayer_schedule.dart' show gregorianToHijri;

/// One hadith from the corpus (spec 000 HDT-01). Starter items carry only the
/// short fields; a downloaded pack adds [explanation], [benefits] and [link].
@immutable
class Hadith {
  final String id;
  final String category;
  final String sub;
  final String title;
  final String arabic;
  final String persian;
  final String explanation;
  final String benefits;
  final String grade;
  final String takhrij;
  final String link;
  final String? collection;

  const Hadith({
    required this.id,
    required this.category,
    required this.title,
    required this.arabic,
    required this.persian,
    this.sub = '',
    this.explanation = '',
    this.benefits = '',
    this.grade = '',
    this.takhrij = '',
    this.link = '',
    this.collection,
  });

  factory Hadith.fromJson(Map<String, dynamic> j) => Hadith(
    id: '${j['id']}',
    category: j['cat'] as String,
    sub: (j['sub'] as String?) ?? '',
    title: (j['title'] as String?) ?? '',
    arabic: (j['ar'] as String?) ?? '',
    persian: (j['fa'] as String?) ?? '',
    explanation: (j['explanation'] as String?) ?? '',
    benefits: (j['benefits'] as String?) ?? '',
    grade: (j['grade'] as String?) ?? '',
    takhrij: (j['takhrij'] as String?) ?? '',
    link: (j['link'] as String?) ?? '',
    collection: j['collection'] as String?,
  );

  /// The line under the text: grade and source.
  String get reference =>
      [takhrij, grade].where((s) => s.trim().isNotEmpty).join(' · ');

  /// A short label (bookmarks, lists).
  String get label => title.isNotEmpty ? title : persian;
}

/// The seven categories, in the source's order (HDT-02).
/// [count] is the pack's size for that category (manifest version 1).
enum HadithCategory {
  quran('قرآن کریم و علوم آن', 100),
  hadith('حدیث و علوم آن', 66),
  aqidah('عقیده', 189),
  fiqh('فقه و اصول فقه', 720),
  dawah('دعوت و احتساب', 44),
  sirah('سیرت و تاریخ', 72),
  fadail('فضائل و آداب', 1262);

  final String title;
  final int count;
  const HadithCategory(this.title, this.count);

  static int get total => values.fold(0, (s, c) => s + c.count);

  static HadithCategory? byKey(String key) => values.asNameMap()[key];
}

/// Persian names of the sub-topics (HDT-02).
const hadithSubTopics = <String, String>{
  'salah': 'نماز',
  'dhikr': 'ذکر و دعا',
  'tilawah': 'تلاوت',
  'rizq': 'رزق و کسب',
  'ramadan': 'رمضان و روزه',
  'hajj': 'حج و قربانی',
  'jumuah': 'جمعه',
  'tawbah': 'توبه',
};

/// The sub-topic a day prefers (HDT-04): Friday, then Ramadan, then the
/// first thirteen days of Dhu al-Hijjah. Null on other days.
String? hadithTopicFor(DateTime day) {
  if (day.weekday == DateTime.friday) return 'jumuah';
  final h = gregorianToHijri(day.year, day.month, day.day);
  if (h.month == 9) return 'ramadan';
  if (h.month == 12 && h.day <= 13) return 'hajj';
  return null;
}

/// Today's hadith (HDT-04, HOME-04): deterministic per Hijri day, so two
/// devices with the same [pool] agree; drawn from the day's topic when the
/// pool has any.
Hadith? dailyHadith(List<Hadith> pool, DateTime day) {
  if (pool.isEmpty) return null;
  final topic = hadithTopicFor(day);
  final topical = topic == null
      ? const <Hadith>[]
      : [
          for (final h in pool)
            if (h.sub == topic) h,
        ];
  final from = [...(topical.isEmpty ? pool : topical)]
    ..sort((a, b) => a.id.compareTo(b.id));
  final h = gregorianToHijri(day.year, day.month, day.day);
  // A small integer hash so neighbouring days don't pick neighbours.
  var seed = h.year * 372 + h.month * 31 + h.day;
  seed = (seed * 2654435761) & 0x7fffffff;
  return from[seed % from.length];
}
