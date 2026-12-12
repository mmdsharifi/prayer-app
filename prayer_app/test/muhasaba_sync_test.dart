import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/app/dhikr_session.dart';
import 'package:prayer_app/app/muhasaba_session.dart';
import 'package:prayer_app/app/reading_log.dart';
import 'package:prayer_app/app/reminder_scheduler.dart';
import 'package:prayer_app/core/app_settings.dart';
import 'package:prayer_app/core/muhasaba/auto_fill.dart';
import 'package:prayer_app/core/muhasaba/deeds.dart';
import 'package:prayer_app/core/muhasaba/muhasaba_journal.dart';
import 'package:prayer_app/core/prayer_data.dart';
import 'package:prayer_app/core/reminders/reminder_plan.dart';
import 'package:prayer_app/data/kv_store.dart';
import 'package:prayer_app/data/notify/local_notifier.dart';
import 'package:prayer_app/features/me/muhasaba_page.dart';

DeedCatalog _catalog() => DeedCatalog.fromJson(
  jsonDecode(File('assets/alamal/deeds.json').readAsStringSync())
      as Map<String, dynamic>,
);

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 5));

/// A Muhasaba session over real sources with a movable clock.
class _Rig {
  DateTime now;
  final MemoryKeyValueStore store;
  final SettingsController settings;
  late final DhikrSession dhikr;
  late final ReadingLog reading;
  late final MuhasabaSession m;

  _Rig(this.now, {MemoryKeyValueStore? store, DayBoundary? boundary})
    : store = store ?? MemoryKeyValueStore(),
      settings = SettingsController(
        AppSettings.defaults.copyWith(
          dayBoundary: boundary ?? DayBoundary.midnight,
        ),
      ) {
    Future<KeyValueStore> kv() async => this.store;
    dhikr = DhikrSession(kv, clock: () => now);
    reading = ReadingLog(kv, clock: () => now);
    m = MuhasabaSession(
      store: kv,
      dhikr: dhikr,
      reading: reading,
      settings: settings,
      maghrib: () => '17:00',
      clock: () => now,
    );
  }

  Future<void> load() async {
    await m.load(PrayerData({}, {}));
    await dhikr.load(PrayerData({}, {}));
    await _flush();
  }

  /// Counts [n] of the free counter's istighfar phrase.
  void istighfar(int n) {
    final t = dhikr.tasbih;
    t.select(t.phrases.firstWhere((p) => deedForPhrase(p) == 'istighfar'));
    for (var i = 0; i < n; i++) {
      t.increment();
    }
  }

  int count(String date, [String id = 'istighfar']) =>
      m.journal.count(date, id);
}

class _FlakyNotifier extends NoLocalNotifier {
  int failures;
  int calls = 0;
  _FlakyNotifier({this.failures = 0, super.onlyWhileOpen});

  @override
  Future<void> schedule(List<ReminderSlot> slots) async {
    calls++;
    // Slow enough that a second replan would overlap if not queued.
    await Future<void>.delayed(const Duration(milliseconds: 2));
    if (failures > 0) {
      failures--;
      throw StateError('denied');
    }
    await super.schedule(slots);
  }
}

Map<String, String> _times(DateTime _) => const {
  'fajr': '05:30',
  'sunrise': '07:00',
  'dhuhr': '12:00',
  'asr': '15:00',
  'maghrib': '17:00',
  'isha': '18:30',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MHS-06 counts after maghrib', () {
    test(
      'MHS-06 dhikr after maghrib counts towards the next day, not lost',
      () async {
        final r = _Rig(
          DateTime(2026, 12, 12, 16),
          boundary: DayBoundary.maghrib,
        );
        await r.load();
        r.istighfar(2);
        expect(r.count('2026-12-12'), 2);
        r.now = DateTime(2026, 12, 12, 18);
        r.istighfar(3);
        expect(r.count('2026-12-12'), 2, reason: 'today closed at maghrib');
        expect(r.count('2026-12-13'), 3, reason: 'the evening is tomorrow');
        r.now = DateTime(2026, 12, 13, 0, 30);
        r.istighfar(4);
        expect(r.count('2026-12-13'), 7, reason: 'the counter reset at 0:00');
      },
    );
  });

  group('MHS-02 additive auto counts', () {
    test('MHS-02 startup neither zeroes nor doubles saved counts', () async {
      final store = MemoryKeyValueStore();
      final first = _Rig(DateTime(2026, 12, 12, 9), store: store);
      await first.load();
      first.istighfar(10);
      await _flush();
      expect(first.count('2026-12-12'), 10);

      final again = _Rig(DateTime(2026, 12, 12, 10), store: store);
      // Before the counter is read back it shows 0: that is not a reset.
      await again.m.load(PrayerData({}, {}));
      expect(again.count('2026-12-12'), 10);
      await again.dhikr.load(PrayerData({}, {}));
      await _flush();
      expect(again.count('2026-12-12'), 10);
      again.istighfar(1);
      expect(again.count('2026-12-12'), 11);
    });

    test('MHS-02 an upgrade keeps what the old version wrote today', () async {
      final store = MemoryKeyValueStore();
      // The old version wrote the counter's total and kept no "seen".
      await store.setJson(MuhasabaJournal.storageKey, {
        'days': {
          '2026-12-12': {'istighfar': 10},
        },
      });
      await store.setJson(TasbihCounter.storeKey, {
        'date': '2026-12-12',
        'phrase': 'أَسْتَغْفِرُ اللَّهَ',
        'counts': {'أَسْتَغْفِرُ اللَّهَ': 10},
      });
      final r = _Rig(DateTime(2026, 12, 12, 9), store: store);
      await r.load();
      expect(r.count('2026-12-12'), 10);
    });

    test('MHS-02 a corrected item keeps the user number', () async {
      final r = _Rig(DateTime(2026, 12, 12, 9));
      await r.load();
      r.istighfar(5);
      r.m.journal.setCount('2026-12-12', r.m.catalog!.byId('istighfar')!, 2);
      r.istighfar(5);
      expect(r.count('2026-12-12'), 2);
    });
  });

  group('MHS-07 delete all', () {
    test('MHS-07 delete all is not filled again from the counters', () async {
      final r = _Rig(DateTime(2026, 12, 12, 9));
      await r.load();
      r.istighfar(5);
      await r.reading.add(3);
      expect(r.count('2026-12-12', 'quran'), 1);
      await r.m.clearAll();
      await _flush();
      expect(r.m.journal.dates, isEmpty);
      expect(r.reading.pagesToday, 0, reason: 'Quran pages are cleared too');
      expect(
        (await r.store.getJson(MuhasabaJournal.storageKey)).valueOrNull,
        isNull,
      );
      r.istighfar(1);
      expect(r.count('2026-12-12'), 1, reason: 'only what came after');
    });

    test('MHS-07 a save still in flight cannot undo delete all', () async {
      final store = MemoryKeyValueStore();
      final j = MuhasabaJournal(() async {
        await Future<void>.delayed(const Duration(milliseconds: 3));
        return store;
      });
      await j.load();
      j.setCount('2026-12-12', _catalog().byId('quran')!, 2);
      await j.clear();
      await j.saved;
      expect(
        (await store.getJson(MuhasabaJournal.storageKey)).valueOrNull,
        isNull,
      );
    });
  });

  group('SET-02 import', () {
    test('SET-02 import keeps only real dates, known deeds, capped counts', () {
      final c = _catalog();
      final j = MuhasabaJournal(() async => MemoryKeyValueStore());
      final days = j.importJson({
        'days': {
          '2026-12-12': {'quran': 3, 'morning': 9, 'nope': 4, 'gheebat': -1},
          '2026-02-31': {'quran': 1},
          '2026-1-5': {'quran': 1},
          'x': 'y',
        },
        'manual': {
          '2026-12-12': ['quran', 'nope'],
        },
        'reviewed': ['2026-12-12', '2026-13-01', 5],
      }, c);
      expect(days, 1);
      expect(j.dates, ['2026-12-12']);
      expect(j.day('2026-12-12'), {'quran': 3, 'morning': 1});
      expect(j.isManual('2026-12-12', 'quran'), isTrue);
      expect(j.isManual('2026-12-12', 'nope'), isFalse);
      expect(j.isReviewed('2026-12-12'), isTrue);
    });

    test('SET-02 a text that is not a journal changes nothing', () {
      final c = _catalog();
      final j = MuhasabaJournal(() async => MemoryKeyValueStore());
      j.setCount('2026-12-12', c.byId('quran')!, 2);
      expect(j.importJson({'nope': 1}, c), isNull);
      expect(j.importJson([1, 2], c), isNull);
      expect(
        j.importJson({
          'days': {
            '2026-02-31': {'quran': 1},
          },
        }, c),
        isNull,
        reason: 'nothing valid in it',
      );
      expect(j.count('2026-12-12', 'quran'), 2);
    });
  });

  group('MHS-05 calendar dates', () {
    test('MHS-05 day steps are calendar days, never 24 h steps', () {
      expect(isoDate(addDays(DateTime(2026, 3, 1), -1)), '2026-02-28');
      expect(isoDate(addDays(DateTime(2026, 12, 31, 23, 30), 1)), '2027-01-01');
      final j = MuhasabaJournal(() async => MemoryKeyValueStore());
      final week = j.totals(_catalog(), '2026-03-03', 7);
      expect(week.map((d) => d.date), [
        '2026-02-25',
        '2026-02-26',
        '2026-02-27',
        '2026-02-28',
        '2026-03-01',
        '2026-03-02',
        '2026-03-03',
      ]);
    });

    test('MHS-05 a page link with an impossible date falls back to today', () {
      expect(isIsoDate('2026-12-12'), isTrue);
      expect(isIsoDate('2026-02-31'), isFalse);
      expect(isIsoDate('2026-1-5'), isFalse);
      expect(isIsoDate('abc'), isFalse);
      expect(MuhasabaPage(date: '2026-02-31').date, isNull);
      expect(MuhasabaPage(date: '2026-02-28').date, '2026-02-28');
    });
  });

  group('NTF-02 scheduling', () {
    ReminderScheduler scheduler(_FlakyNotifier n) => ReminderScheduler(
      notifier: n,
      settings: SettingsController(
        AppSettings.defaults.copyWith(reminders: {ReminderKind.morning}),
      ),
      timesOn: _times,
      store: () async => MemoryKeyValueStore(),
      clock: () => DateTime(2026, 12, 12, 9),
    );

    test(
      'NTF-02 a refused schedule is tried again on the next replan',
      () async {
        final n = _FlakyNotifier(failures: 1);
        final r = scheduler(n);
        await r.replan();
        expect(r.scheduled, isEmpty, reason: 'the OS did not take it');
        await r.replan();
        expect(n.calls, 2);
        expect(r.scheduled, isNotEmpty);
        expect(n.scheduled, isNotEmpty);
      },
    );

    test('NTF-02 replans run one at a time', () async {
      final n = _FlakyNotifier();
      final r = scheduler(n);
      final s = r.settings;
      final first = r.replan();
      await s.update(s.value.copyWith(reminders: {}));
      final second = r.replan();
      await Future.wait([first, second]);
      expect(n.scheduled, isEmpty, reason: 'the last change wins');
      expect(r.scheduled, isEmpty);
    });

    test(
      'NTF-02 where timers live only while open, every replan schedules',
      () async {
        final n = _FlakyNotifier(onlyWhileOpen: true);
        final r = scheduler(n);
        await r.replan();
        await r.replan();
        expect(n.calls, 2, reason: 'slots entering the next 24 h get a timer');
        final native = _FlakyNotifier();
        final r2 = scheduler(native);
        await r2.replan();
        await r2.replan();
        expect(native.calls, 1, reason: 'an unchanged plan is left alone');
      },
    );

    test('NTF-02 a replan that throws does not block later ones', () async {
      final n = _FlakyNotifier();
      var broken = true;
      final r = ReminderScheduler(
        notifier: n,
        settings: SettingsController(
          AppSettings.defaults.copyWith(reminders: {ReminderKind.morning}),
        ),
        timesOn: (day) {
          if (broken) throw StateError('no prayer times yet');
          return _times(day);
        },
        store: () async => MemoryKeyValueStore(),
        clock: () => DateTime(2026, 12, 12, 9),
      );
      await r.replan();
      expect(r.scheduled, isEmpty);
      broken = false;
      await r.replan();
      expect(r.scheduled, isNotEmpty, reason: 'the queue kept running');
    });

    test('NTF-02 a replan after dispose does nothing', () async {
      final n = _FlakyNotifier();
      final r = scheduler(n);
      r.dispose();
      await r.replan();
      expect(n.calls, 0);
    });
  });
}
