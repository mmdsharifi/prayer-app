import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/core/app_settings.dart';
import 'package:prayer_app/core/muhasaba/auto_fill.dart';
import 'package:prayer_app/core/muhasaba/deeds.dart';
import 'package:prayer_app/core/muhasaba/muhasaba_journal.dart';
import 'package:prayer_app/data/kv_store.dart';
import 'package:prayer_app/app/reading_log.dart';

DeedCatalog _catalog() => DeedCatalog.fromJson(
  jsonDecode(File('assets/alamal/deeds.json').readAsStringSync())
      as Map<String, dynamic>,
);

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  group('MHS-01 deeds', () {
    test(
      'MHS-01 20 good deeds and 15 to avoid; adhkar are once-a-day checks',
      () {
        final c = _catalog();
        expect(c.good, hasLength(20));
        expect(c.avoid, hasLength(15));
        expect(c.byId('morning')!.isCheck, isTrue);
        expect(c.byId('evening')!.isCheck, isTrue);
        expect(c.byId('istighfar')!.isCheck, isFalse);
      },
    );

    test('MHS-03 every deed carries its ayah or hadith with a reference', () {
      for (final d in _catalog().all) {
        expect(d.arabic, isNotEmpty, reason: d.id);
        expect(d.fa, isNotEmpty, reason: d.id);
        expect(d.ref, isNotEmpty, reason: d.id);
      }
    });
  });

  group('MHS-02 auto-fill', () {
    test('MHS-02 tasbih phrases count towards their deed', () {
      expect(deedForPhrase('أَسْتَغْفِرُ اللَّهَ'), 'istighfar');
      expect(deedForPhrase('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ'), 'tasbih');
      expect(deedForPhrase('الْحَمْدُ لِلَّهِ'), 'hamd');
      expect(deedForPhrase('اللَّهُ أَكْبَرُ'), 'akbar');
      expect(deedForPhrase('لَا إِلَهَ إِلَّا اللَّهُ'), 'tahlil');
      expect(
        deedForPhrase('لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ'),
        'hawla',
      );
      expect(deedForPhrase('اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ'), 'salawat');
      expect(deedForPhrase('حَسْبِيَ اللَّهُ'), isNull);
      final auto = autoCounts(
        morningDone: true,
        eveningDone: false,
        quranPages: 3,
        tasbih: {'أَسْتَغْفِرُ اللَّهَ': 33, 'أستغفر الله وأتوب إليه': 7},
      );
      expect(auto['morning'], 1);
      expect(auto['evening'], 0);
      expect(auto['quran'], 3);
      expect(auto['istighfar'], 40);
    });

    test('MHS-02 the user can always correct an auto count', () async {
      final j = MuhasabaJournal(() async => MemoryKeyValueStore());
      await j.load();
      final c = _catalog();
      j.addAuto('2026-12-12', c.byId('morning')!, 1);
      j.addAuto('2026-12-12', c.byId('istighfar')!, 10);
      expect(j.count('2026-12-12', 'istighfar'), 10);
      j.setCount('2026-12-12', c.byId('istighfar')!, 13);
      j.addAuto('2026-12-12', c.byId('istighfar')!, 7);
      expect(j.count('2026-12-12', 'istighfar'), 13, reason: 'manual wins');
      j.addAuto('2026-12-12', c.byId('morning')!, 1);
      expect(j.count('2026-12-12', 'morning'), 1, reason: 'a check is max 1');
      j.setCount('2026-12-12', c.byId('morning')!, 5);
      expect(j.count('2026-12-12', 'morning'), 1, reason: 'a check is max 1');
    });
  });

  group('MHS-05 history', () {
    test(
      'MHS-05 stored per day as {date: {deedId: count}}, survives a reload',
      () async {
        final store = MemoryKeyValueStore();
        final c = _catalog();
        final j = MuhasabaJournal(() async => store);
        await j.load();
        j.setCount('2026-12-10', c.byId('quran')!, 4);
        j.setCount('2026-12-12', c.byId('quran')!, 2);
        j.setCount('2026-12-12', c.byId('gheebat')!, 1);
        j.markReviewed('2026-12-12');
        await _flush();
        final saved =
            (await store.getJson(MuhasabaJournal.storageKey)).valueOrNull
                as Map;
        expect(saved['days'], {
          '2026-12-10': {'quran': 4},
          '2026-12-12': {'quran': 2, 'gheebat': 1},
        });

        final again = MuhasabaJournal(() async => store);
        await again.load();
        final week = again.totals(c, '2026-12-12', 7);
        expect(week, hasLength(7));
        expect(week.last, (date: '2026-12-12', good: 2, avoid: 1));
        expect(week[4], (date: '2026-12-10', good: 4, avoid: 0));
        expect(again.mostConsistent(c, '2026-12-12', 7)!.deed.id, 'quran');
        expect(again.isReviewed('2026-12-12'), isTrue);
      },
    );

    test('MHS-07 delete all and import', () async {
      final store = MemoryKeyValueStore();
      final j = MuhasabaJournal(() async => store);
      await j.load();
      j.setCount('2026-12-12', _catalog().byId('quran')!, 2);
      final export = jsonDecode(jsonEncode(j.toJson()));
      await j.clear();
      expect(j.dates, isEmpty);
      expect(j.importJson({'nope': 1}, _catalog()), isNull);
      expect(j.importJson(export, _catalog()), 1);
      expect(j.count('2026-12-12', 'quran'), 2);
    });
  });

  group('MHS-06 day boundary', () {
    test(
      'MHS-06 midnight by default; maghrib moves the evening to tomorrow',
      () {
        final evening = DateTime(2026, 12, 12, 18, 0);
        expect(muhasabaDay(evening, maghrib: '17:00'), '2026-12-12');
        expect(
          muhasabaDay(evening, boundary: DayBoundary.maghrib, maghrib: '17:00'),
          '2026-12-13',
        );
        expect(
          muhasabaDay(
            DateTime(2026, 12, 12, 16, 59),
            boundary: DayBoundary.maghrib,
            maghrib: '17:00',
          ),
          '2026-12-12',
        );
        expect(AppSettings.defaults.dayBoundary, DayBoundary.midnight);
      },
    );
  });

  group('ME-01 reading streak', () {
    test('ME-01 distinct pages per day and days in a row', () async {
      var now = DateTime(2026, 12, 10, 9);
      final log = ReadingLog(
        () async => MemoryKeyValueStore(),
        clock: () => now,
      );
      await log.add(1);
      await log.add(1);
      await log.add(2);
      expect(log.pagesToday, 2);
      now = DateTime(2026, 12, 11, 9);
      await log.add(3);
      now = DateTime(2026, 12, 12, 8);
      expect(log.streak, 2, reason: 'today not read yet');
      await log.add(4);
      expect(log.streak, 3);
    });
  });
}
