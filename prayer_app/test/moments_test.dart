import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/core/app_settings.dart';
import 'package:prayer_app/core/moments/moment_engine.dart';
import 'package:prayer_app/core/prayer_cities.dart';
import 'package:prayer_app/core/prayer_data.dart';
import 'package:prayer_app/core/prayer_schedule.dart';

/// The bundled rules, read straight from the asset.
final List<MomentRule> rules = MomentRule.listFromJson(
  jsonDecode(File('assets/moments.json').readAsStringSync()),
);

const _times = {
  'fajr': '05:00',
  'sunrise': '06:30',
  'dhuhr': '12:00',
  'asr': '15:30',
  'maghrib': '17:30',
  'isha': '19:00',
};

MomentContext ctx(
  DateTime now, {
  MomentWeather? weather,
  bool morningDone = false,
  bool eveningDone = false,
  bool includeWeak = false,
  Set<String> hidden = const {},
}) => MomentContext(
  now: now,
  times: {
    for (final o in const [-1, 0, 1, 2]) o: _times,
  },
  weather: weather,
  morningDone: morningDone,
  eveningDone: eveningDone,
  includeWeak: includeWeak,
  hidden: hidden,
);

List<String> ids(MomentContext c, [List<MomentRule>? r]) =>
    recommend(r ?? rules, c).map((e) => e.id).toList();

/// The first date from 2026 on whose calculated Hijri date passes [test].
DateTime dateWhere(
  bool Function(DateTime d, ({int year, int month, int day}) h) test,
) {
  var d = DateTime(2026, 1, 1);
  for (var i = 0; i < 800; i++, d = DateTime(d.year, d.month, d.day + 1)) {
    if (test(d, gregorianToHijri(d.year, d.month, d.day))) return d;
  }
  throw StateError('no such date');
}

DateTime hijri(int month, int day) =>
    dateWhere((_, h) => h.month == month && h.day == day);

/// A day with no calendar moments: an ordinary weekday mid-month.
DateTime plainDay(int weekday) => dateWhere(
  (d, h) =>
      d.weekday == weekday &&
      const {2, 3, 4, 5, 6, 7, 8, 11}.contains(h.month) &&
      h.day >= 3 &&
      h.day <= 10,
);

DateTime at(DateTime d, int h, [int m = 0]) =>
    DateTime(d.year, d.month, d.day, h, m);

MomentRule rule(
  String id, {
  int priority = 50,
  Grade grade = Grade.sahih,
  List<MomentWhen> when = const [
    MomentWhen(weekdays: {1, 2, 3, 4, 5, 6, 7}),
  ],
  bool fallback = false,
}) => MomentRule(
  id: id,
  priority: priority,
  title: id,
  arabic: 'ذكر',
  source: 'test',
  grade: grade,
  kind: Kind.marfu,
  link: Uri.parse('/moment/$id'),
  fallback: fallback,
  when: when,
);

void main() {
  final tuesday = plainDay(DateTime.tuesday);
  final thursday = plainDay(DateTime.thursday);
  final friday = DateTime(thursday.year, thursday.month, thursday.day + 1);

  group('data', () {
    test('MOM-26 every rule in moments.json has a source and Arabic text', () {
      expect(rules, isNotEmpty);
      for (final r in rules) {
        expect(r.source.trim(), isNotEmpty, reason: r.id);
        expect(r.arabic.trim(), isNotEmpty, reason: r.id);
        expect(r.title.trim(), isNotEmpty, reason: r.id);
      }
      expect({for (final r in rules) r.id}.length, rules.length);
    });

    test('MOM-26 a rule without a source is rejected', () {
      expect(
        () => MomentRule.fromJson({
          'id': 'X',
          'priority': 1,
          'title': 't',
          'arabic': 'a',
          'grade': 'sahih',
          'kind': 'marfu',
          'link': '/x',
        }),
        throwsFormatException,
      );
    });

    test('MOM-27 every rule carries a grade and a kind', () {
      final raw =
          (jsonDecode(File('assets/moments.json').readAsStringSync())
                  as Map)['rules']
              as List;
      for (final r in raw.cast<Map>()) {
        expect(
          Grade.values.map((g) => g.name),
          contains(r['grade']),
          reason: '${r['id']}',
        );
        expect(
          Kind.values.map((k) => k.name),
          contains(r['kind']),
          reason: '${r['id']}',
        );
      }
    });

    test('MOM-27 da\'if items are off by default and shown when enabled', () {
      final weak = [rule('W', grade: Grade.daif), rule('S')];
      final now = at(tuesday, 13);
      expect(ids(ctx(now), weak), ['S']);
      expect(ids(ctx(now, includeWeak: true), weak), containsAll(['W', 'S']));
    });

    test('MOM-27 the thunder dhikr is labelled mawquf, not marfu\'', () {
      expect(rules.firstWhere((r) => r.id == 'MOM-09').kind, Kind.mawquf);
    });

    test('MOM-17 the fallback rule exists and is marked as such', () {
      expect(rules.where((r) => r.fallback).map((r) => r.id), ['MOM-17']);
    });
  });

  group('rules', () {
    test('MOM-01 morning adhkar from fajr to sunrise+20, hidden once done', () {
      expect(ids(ctx(at(tuesday, 5, 30))), contains('MOM-01'));
      expect(ids(ctx(at(tuesday, 6, 49))), contains('MOM-01'));
      expect(ids(ctx(at(tuesday, 6, 51))), isNot(contains('MOM-01')));
      expect(
        ids(ctx(at(tuesday, 5, 30), morningDone: true)),
        isNot(contains('MOM-01')),
      );
    });

    test('MOM-02 Duha from sunrise+20 to dhuhr-10', () {
      expect(ids(ctx(at(tuesday, 6, 40))), isNot(contains('MOM-02')));
      expect(ids(ctx(at(tuesday, 6, 50))), contains('MOM-02'));
      expect(ids(ctx(at(tuesday, 11, 49))), contains('MOM-02'));
      expect(ids(ctx(at(tuesday, 11, 50))), isNot(contains('MOM-02')));
    });

    test('MOM-03 evening adhkar from asr to maghrib, hidden once done', () {
      expect(ids(ctx(at(tuesday, 16))), contains('MOM-03'));
      expect(ids(ctx(at(tuesday, 17, 31))), isNot(contains('MOM-03')));
      expect(
        ids(ctx(at(tuesday, 16), eveningDone: true)),
        isNot(contains('MOM-03')),
      );
    });

    test('MOM-04 after-prayer adhkar for 20 minutes after each prayer', () {
      for (final h in [(5, 10), (12, 10), (15, 40), (17, 40), (19, 10)]) {
        expect(ids(ctx(at(tuesday, h.$1, h.$2))).first, 'MOM-04', reason: '$h');
      }
      expect(ids(ctx(at(tuesday, 12, 25))), isNot(contains('MOM-04')));
    });

    test('MOM-05 Friday salawat from Thursday maghrib to Friday maghrib', () {
      expect(ids(ctx(at(thursday, 17))), isNot(contains('MOM-05')));
      expect(ids(ctx(at(thursday, 21))), contains('MOM-05'));
      expect(ids(ctx(at(friday, 10))), contains('MOM-05'));
      expect(ids(ctx(at(friday, 17, 31))), isNot(contains('MOM-05')));
    });

    test('MOM-06 Surah al-Kahf in the Friday window, linked to the surah', () {
      expect(ids(ctx(at(friday, 9))), contains('MOM-06'));
      expect(ids(ctx(at(tuesday, 9))), isNot(contains('MOM-06')));
      final kahf = rules.firstWhere((r) => r.id == 'MOM-06');
      expect(kahf.link.path, '/quran/surah/18');
      expect(kahf.grade, Grade.disputed);
    });

    test('MOM-07 the hour of answered du\'a from Friday asr to maghrib', () {
      expect(ids(ctx(at(friday, 16))), contains('MOM-07'));
      expect(ids(ctx(at(friday, 14))), isNot(contains('MOM-07')));
      expect(ids(ctx(at(thursday, 16))), isNot(contains('MOM-07')));
    });

    test('MOM-08 rain shows the rain du\'a', () {
      final r = ids(
        ctx(at(tuesday, 13), weather: const MomentWeather(code: 61)),
      );
      expect(r.first, 'MOM-08');
    });

    test('MOM-08b rain that stopped within 2 hours', () {
      final now = at(tuesday, 13);
      MomentContext c(int code, Duration ago) => ctx(
        now,
        weather: MomentWeather(code: code, lastRainAt: now.subtract(ago)),
      );
      expect(ids(c(0, const Duration(hours: 1))), contains('MOM-08b'));
      expect(ids(c(0, const Duration(hours: 3))), isNot(contains('MOM-08b')));
      expect(ids(c(61, const Duration(hours: 1))), isNot(contains('MOM-08b')));
    });

    test('MOM-08c heavy rain and storms rank above plain rain', () {
      final r = ids(
        ctx(at(tuesday, 13), weather: const MomentWeather(code: 65)),
      );
      expect(r.take(2), ['MOM-08c', 'MOM-08']);
    });

    test('MOM-09 thunder shows the dhikr of thunder', () {
      expect(
        ids(ctx(at(tuesday, 13), weather: const MomentWeather(code: 95))),
        contains('MOM-09'),
      );
    });

    test('MOM-10 strong wind shows the wind du\'a', () {
      MomentContext c(double w) =>
          ctx(at(tuesday, 13), weather: MomentWeather(code: 3, windKmh: w));
      expect(ids(c(50)), contains('MOM-10'));
      expect(ids(c(20)), isNot(contains('MOM-10')));
    });

    test('MOM-11 snow shows a general dhikr with an honest note', () {
      final r = ids(
        ctx(at(tuesday, 13), weather: const MomentWeather(code: 73)),
      );
      expect(r, contains('MOM-11'));
      expect(
        rules.firstWhere((x) => x.id == 'MOM-11').note,
        contains('نقل نشده'),
      );
    });

    test('MOM-12 witr from isha+30 to fajr, linked to the witr adhkar', () {
      expect(ids(ctx(at(tuesday, 19, 20))), isNot(contains('MOM-12')));
      expect(ids(ctx(at(tuesday, 20))), contains('MOM-12'));
      expect(ids(ctx(at(tuesday, 2))), contains('MOM-12'));
      expect(ids(ctx(at(tuesday, 5, 1))), isNot(contains('MOM-12')));
      expect(
        rules.firstWhere((x) => x.id == 'MOM-12').link.path,
        '/dhikr/witr',
      );
    });

    test('MOM-12b sleep adhkar is its own card, linked to Hisn chapter 28', () {
      expect(ids(ctx(at(tuesday, 20))), contains('MOM-12b'));
      expect(ids(ctx(at(tuesday, 5, 1))), isNot(contains('MOM-12b')));
      final sleep = rules.firstWhere((x) => x.id == 'MOM-12b');
      expect(sleep.link.path, '/dhikr/hisn-28');
      expect(
        rules.firstWhere((x) => x.id == 'MOM-12').title,
        isNot(contains('خواب')),
      );
    });

    test('MOM-13 the last third of the night', () {
      // Night 17:30 → 05:00 is 11 h 30; its last third starts at 01:10.
      expect(ids(ctx(at(tuesday, 1))), isNot(contains('MOM-13')));
      expect(ids(ctx(at(tuesday, 1, 15))), contains('MOM-13'));
    });

    test('MOM-14 Sunday and Wednesday nights remind of the sunnah fast', () {
      final sunday = plainDay(DateTime.sunday);
      final wednesday = plainDay(DateTime.wednesday);
      final monday = plainDay(DateTime.monday);
      expect(ids(ctx(at(sunday, 20))), contains('MOM-14'));
      expect(ids(ctx(at(wednesday, 20))), contains('MOM-14'));
      expect(ids(ctx(at(monday, 20))), isNot(contains('MOM-14')));
      expect(ids(ctx(at(sunday, 12))), isNot(contains('MOM-14')));
    });

    test('MOM-15 Ayyam al-Bid from the 12th after maghrib to the 15th', () {
      final d12 = hijri(6, 12);
      expect(ids(ctx(at(d12, 10))), isNot(contains('MOM-15')));
      expect(ids(ctx(at(d12, 18))), contains('MOM-15'));
      expect(ids(ctx(at(hijri(6, 15), 10))), contains('MOM-15'));
      expect(ids(ctx(at(hijri(6, 15), 18))), isNot(contains('MOM-15')));
    });

    test('MOM-16 Ramadan: iftar du\'a near maghrib, suhoor before fajr', () {
      final r = hijri(9, 5);
      expect(ids(ctx(at(r, 17, 20))), contains('MOM-16'));
      expect(ids(ctx(at(r, 4, 30))), contains('MOM-16s'));
      expect(ids(ctx(at(hijri(8, 5), 17, 20))), isNot(contains('MOM-16')));
    });

    test('MOM-16b Laylat al-Qadr du\'a in the last ten nights', () {
      expect(ids(ctx(at(hijri(9, 24), 21))), contains('MOM-16b'));
      expect(ids(ctx(at(hijri(9, 10), 21))), isNot(contains('MOM-16b')));
    });

    test('MOM-16c fasting Tasu\'a and Ashura', () {
      expect(ids(ctx(at(hijri(1, 10), 10))), contains('MOM-16c'));
      expect(ids(ctx(at(hijri(1, 12), 10))), isNot(contains('MOM-16c')));
    });

    test('MOM-18 crescent du\'a on the first evening of a Hijri month', () {
      final last = dateWhere((d, h) {
        final n = gregorianToHijri(d.year, d.month, d.day + 1);
        return n.day == 1 && h.month == 6;
      });
      expect(ids(ctx(at(last, 18))), contains('MOM-18'));
      expect(ids(ctx(at(last, 12))), isNot(contains('MOM-18')));
    });

    test('MOM-19 takbir in the first ten days of Dhul-Hijjah', () {
      expect(ids(ctx(at(hijri(12, 3), 10))), contains('MOM-19'));
      expect(ids(ctx(at(hijri(12, 20), 10))), isNot(contains('MOM-19')));
    });

    test('MOM-19b Arafah fasting, with the weak du\'a labelled', () {
      expect(ids(ctx(at(hijri(12, 9), 10))), contains('MOM-19b'));
      expect(rules.firstWhere((r) => r.id == 'MOM-19b').note, contains('ضعیف'));
    });

    test('MOM-19c Eid takbir: Fitr eve to the morning, and the Adha days', () {
      final eve = dateWhere((d, h) {
        final n = gregorianToHijri(d.year, d.month, d.day + 1);
        return h.month == 9 && n.month == 10 && n.day == 1;
      });
      final eid = DateTime(eve.year, eve.month, eve.day + 1);
      expect(ids(ctx(at(eve, 20))), contains('MOM-19c'));
      expect(ids(ctx(at(eid, 6))), contains('MOM-19c'));
      expect(ids(ctx(at(eid, 10))), isNot(contains('MOM-19c')));
      expect(ids(ctx(at(hijri(12, 11), 10))), contains('MOM-19c'));
    });
  });

  group('engine', () {
    test('MOM-17 the fallback shows only when nothing else is active', () {
      expect(ids(ctx(at(tuesday, 13))), ['MOM-17']);
      expect(ids(ctx(at(tuesday, 16))), isNot(contains('MOM-17')));
    });

    test('MOM-20 sorted by priority, then by how soon the window ends', () {
      final r = [
        rule(
          'late',
          priority: 50,
          when: const [MomentWhen(from: 'dhuhr', to: 'maghrib')],
        ),
        rule(
          'soon',
          priority: 50,
          when: const [MomentWhen(from: 'dhuhr', to: 'asr')],
        ),
        rule(
          'high',
          priority: 90,
          when: const [MomentWhen(from: 'dhuhr', to: 'maghrib')],
        ),
      ];
      expect(ids(ctx(at(tuesday, 13)), r), ['high', 'soon', 'late']);
    });

    test(
      'MOM-21 deduplicated by id, at most six, fallback only when empty',
      () {
        final r = [
          for (var i = 0; i < 8; i++) rule('R$i', priority: 50 + i),
          rule('R7', priority: 99),
          rule('F', priority: 1, fallback: true, when: const []),
        ];
        final out = ids(ctx(at(tuesday, 13)), r);
        expect(out.length, maxRecommendations);
        expect(out.toSet().length, out.length);
        expect(out, isNot(contains('F')));
        expect(
          ids(
            ctx(at(tuesday, 13), hidden: {for (var i = 0; i < 8; i++) 'R$i'}),
            r,
          ),
          ['F'],
        );
      },
    );

    test('MOM-22 windows that cross midnight work', () {
      final r = [
        rule(
          'night',
          when: const [MomentWhen(from: 'isha', to: 'fajr')],
        ),
      ];
      expect(ids(ctx(at(tuesday, 23, 30)), r), ['night']);
      expect(ids(ctx(at(tuesday, 0, 30)), r), ['night']);
      expect(ids(ctx(at(tuesday, 4, 59)), r), ['night']);
      final end = recommend(r, ctx(at(tuesday, 23, 30))).single.windowEnd;
      expect(end, DateTime(tuesday.year, tuesday.month, tuesday.day + 1, 5));
    });

    test('MOM-23 Friday and Hijri rules switch at maghrib, not midnight', () {
      expect(ids(ctx(at(thursday, 17, 29))), isNot(contains('MOM-05')));
      expect(ids(ctx(at(thursday, 17, 30))), contains('MOM-05'));
      expect(ids(ctx(at(thursday, 23, 59))), contains('MOM-05'));
    });

    test('MOM-24 uses city times with the user\'s minute adjustments', () {
      final table = {
        for (final o in const [-1, 0, 1, 2])
          () {
            final j = jalaliToday(
              DateTime(thursday.year, thursday.month, thursday.day + o),
            );
            return '${j.month}-${j.day}';
          }(): Map<String, dynamic>.from(
            _times,
          ),
      };
      final base = PrayerData(table, jalaliMonthLengths);
      final adjusted = applyPrayerSettings(
        base,
        const AppSettings(adjustments: {'maghrib': 10}),
        table,
      );
      MomentContext c(DateTime now) => MomentContext(
        now: now,
        times: MomentContext.timesFromData(adjusted, now),
      );
      expect(ids(c(at(thursday, 17, 35))), isNot(contains('MOM-05')));
      expect(ids(c(at(thursday, 17, 40))), contains('MOM-05'));
    });

    test('MOM-25 with no weather data, weather rules are skipped silently', () {
      final out = ids(ctx(at(tuesday, 13)));
      expect(
        out.where(
          (id) =>
              id.startsWith('MOM-08') ||
              const {'MOM-09', 'MOM-10', 'MOM-11'}.contains(id),
        ),
        isEmpty,
      );
    });

    test('MOM-32 the next change is the next window boundary', () {
      // At 13:00 the next boundary is asr (15:30): evening adhkar opens.
      expect(
        nextMomentChange(rules, ctx(at(tuesday, 13))),
        at(tuesday, 15, 30),
      );
      // At 15:35 the after-asr window closes at 15:50.
      expect(
        nextMomentChange(rules, ctx(at(tuesday, 15, 35))),
        at(tuesday, 15, 50),
      );
    });

    test('MOM-33 hidden moments are left out', () {
      expect(
        ids(ctx(at(tuesday, 16), hidden: {'MOM-03'})),
        isNot(contains('MOM-03')),
      );
    });
  });

  group('journeys', () {
    test('J7 changing city moves the Duha window with its sunrise', () {
      final now = at(tuesday, 7);
      PrayerData city(int id) => PrayerData(
        parseCityTimes(File('assets/prayer_times/$id.json').readAsStringSync()),
        jalaliMonthLengths,
      );
      DateTime duhaStart(PrayerData d) {
        final sunrise = MomentContext.timesFromData(d, now)[0]!['sunrise']!;
        final p = sunrise.split(':').map(int.parse).toList();
        return at(tuesday, p[0], p[1]).add(const Duration(minutes: 20));
      }

      final catalog = jsonDecode(
        File('assets/prayer_times/cities.json').readAsStringSync(),
      );
      final ids0 = [
        for (final c in (catalog is Map ? catalog['cities'] : catalog) as List)
          (c as Map)['id'] as int,
      ];
      final a = city(ids0.first), b = city(ids0.last);
      final sa = duhaStart(a), sb = duhaStart(b);
      expect(sa, isNot(sb), reason: 'the two cities should differ');
      for (final (d, start) in [(a, sa), (b, sb)]) {
        MomentContext c(DateTime t) =>
            MomentContext(now: t, times: MomentContext.timesFromData(d, t));
        expect(
          ids(c(start.subtract(const Duration(minutes: 1)))),
          isNot(contains('MOM-02')),
        );
        expect(ids(c(start)), contains('MOM-02'));
      }
    });
  });
}
