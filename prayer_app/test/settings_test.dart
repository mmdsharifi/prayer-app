import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

int _min(String hm) {
  final p = hm.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

/// Reads bundled assets straight from disk (fast, no rootBundle needed).
String _asset(String path) => File(path).readAsStringSync();
PrayerCityCatalog _catalog() =>
    PrayerCityCatalog.parse(_asset(PrayerCityCatalog.asset));
Map<String, dynamic> _times(int id) =>
    parseCityTimes(_asset(PrayerCityCatalog.timesAsset(id)));

/// Records weather requests; returns fixed content and weather.
class _FakeRepository implements IslamicDataRepository {
  final requests = <(double, double)>[];

  @override
  Future<PrayerData> loadData() =>
      const AssetIslamicDataRepository().loadData();

  @override
  Future<Map<String, dynamic>?> fetchWeather({
    double lat = 0,
    double lon = 0,
  }) async {
    requests.add((lat, lon));
    return {'temp': 12.0, 'code': 0};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ───────────────────────── Bundled data integrity ─────────────────────────
  group('bundled prayer tables', () {
    final catalog = _catalog();

    test('catalog lists all 41 cities with coordinates and provinces', () {
      expect(catalog.cities, hasLength(41));
      expect(catalog.defaultCityId, 22);
      expect(catalog.defaultCity.name, 'بوکان');
      expect(
        catalog.cities.map((c) => c.id).toSet(),
        hasLength(41),
        reason: 'ids are unique',
      );
      for (final c in catalog.cities) {
        expect(c.name.trim(), isNotEmpty);
        expect(c.province, isNotEmpty, reason: '${c.name} has a province');
        expect(
          c.latitude,
          inInclusiveRange(25, 40),
          reason: '${c.name} latitude inside Iran',
        );
        expect(
          c.longitude,
          inInclusiveRange(44, 64),
          reason: '${c.name} longitude inside Iran',
        );
        expect(
          File(PrayerCityCatalog.timesAsset(c.id)).existsSync(),
          isTrue,
          reason: 'table for ${c.name}',
        );
      }
    });

    test('Rigan is the only Hanafi city', () {
      expect(catalog.cities.where((c) => c.hanafi).map((c) => c.name), [
        'ریگان',
      ]);
    });

    for (final city in _catalog().cities) {
      test('${city.name} (${city.id}): 366 ordered, continuous days', () {
        final times = _times(city.id);
        expect(times, hasLength(366));
        int? prevDay;
        for (var d = 1; d <= 366; d++) {
          final row = (times[jalaliKeyForDayOfYear(d)] as Map)
              .cast<String, String>();
          final mins = [for (final k in prayerKeys) _min(row[k]!)];
          expect(
            mins,
            orderedEquals([...mins]..sort()),
            reason: 'day $d in order: $row',
          );
          expect(
            mins.first,
            inInclusiveRange(2 * 60 + 30, 7 * 60),
            reason: 'day $d fajr in the early morning',
          );
          expect(
            mins[2],
            inInclusiveRange(11 * 60, 13 * 60 + 30),
            reason: 'day $d dhuhr around midday (no DST)',
          );
          expect(
            mins.last,
            inInclusiveRange(17 * 60, 22 * 60),
            reason: 'day $d isha in the evening',
          );
          // Day to day, times drift by a couple of minutes at most.
          if (prevDay != null && d != 1) {
            expect(
              (mins[2] - prevDay).abs(),
              lessThanOrEqualTo(3),
              reason: 'day $d dhuhr has no jump',
            );
          }
          prevDay = mins[2];
        }
      });
    }

    test('Bukan matches the previously published official table (±1 min)', () {
      // The old assets/times.json (last version: git history) was this same
      // table, with a few minutes hand-corrected.
      final bukan = _times(22);
      expect(bukan['1-1'], {
        'fajr': '5:04',
        'sunrise': '6:35',
        'dhuhr': '12:41',
        'asr': '15:47',
        'maghrib': '18:42',
        'isha': '19:55',
      });
      expect(bukan['9-18'], {
        'fajr': '5:51',
        'sunrise': '7:26',
        'dhuhr': '12:29',
        'asr': '14:55',
        'maghrib': '17:16',
        'isha': '18:30',
      });
    });

    test(
      'summer days are shifted back from the source\'s old daylight time',
      () {
        // The API still carries +1h for 2 Farvardin..30 Shahrivar.
        final bukan = _times(22);
        expect(bukan['1-2']!['dhuhr'], '12:41');
        expect(bukan['6-30']!['dhuhr'], startsWith('12:'));
        expect(bukan['6-31']!['dhuhr'], startsWith('12:'));
      },
    );

    test(
      'source typos are repaired (Bukan day 123 sunrise, Baneh day 143 dhuhr)',
      () {
        expect(_times(22)[jalaliKeyForDayOfYear(123)]!['sunrise'], '5:34');
        expect(_times(210)[jalaliKeyForDayOfYear(143)]!['dhuhr'], '12:46');
      },
    );

    test(
      'Qeshm villages: early daylight-time end and day-186 hour error are fixed',
      () {
        for (final id in [437, 439, 442, 444, 445, 447]) {
          final t = _times(id);
          for (final day in [184, 185, 186, 187]) {
            expect(
              _min(t[jalaliKeyForDayOfYear(day)]!['dhuhr'] as String),
              inInclusiveRange(11 * 60 + 30, 12 * 60 + 30),
              reason: 'city $id day $day',
            );
          }
        }
      },
    );

    test('afternoon cells written in 12-hour notation are fixed (Parsian)', () {
      expect(
        _times(448)[jalaliKeyForDayOfYear(91)]!['dhuhr'],
        startsWith('12:'),
      );
    });

    test(
      'Mashhad uses its Hanafi-column asr when the standard one is empty',
      () {
        final asr = _min(_times(128)['1-1']!['asr'] as String);
        expect(asr, inInclusiveRange(14 * 60, 17 * 60));
      },
    );
  });

  // ─────────────────────────────── Catalog ───────────────────────────────
  group('PrayerCityCatalog', () {
    final catalog = _catalog();

    test('resolve falls back to the default city for unknown ids', () {
      expect(catalog.resolve(22).name, 'بوکان');
      expect(catalog.resolve(999999).id, 22);
      expect(catalog.find(999999), isNull);
    });

    test(
      'search matches city or province, tolerant of Arabic letter forms',
      () {
        expect(catalog.search('بوکان').map((c) => c.id), [22]);
        expect(catalog.search('بوكان').map((c) => c.id), [
          22,
        ], reason: 'Arabic kaf');
        expect(
          catalog.search('کردستان').map((c) => c.name),
          containsAll(['سنندج', 'سقز', 'بانه', 'مریوان']),
        );
        expect(catalog.search('  '), hasLength(41));
        expect(catalog.search('لندن'), isEmpty);
      },
    );

    test('byProvince groups every city once, in Persian order', () {
      final groups = catalog.byProvince();
      expect(groups.values.expand((e) => e), hasLength(41));
      final names = groups['کردستان']!.map((c) => c.name).toList();
      expect(names, [...names]..sort(comparePersian));
    });

    test('comparePersian follows the Persian alphabet', () {
      final words = [
        'گوری',
        'پاوه',
        'کرمانشاه',
        'بانه',
        'چالوس',
        'ارومیه',
        'ژیان',
      ];
      expect([...words]..sort(comparePersian), [
        'ارومیه',
        'بانه',
        'پاوه',
        'چالوس',
        'ژیان',
        'کرمانشاه',
        'گوری',
      ]);
    });

    test('parse falls back to Bukan when the catalog is empty', () {
      expect(PrayerCityCatalog.parse('{"cities": []}').cities, [
        PrayerCity.bukan,
      ]);
    });

    test('jalaliKeyForDayOfYear covers month boundaries', () {
      expect(jalaliKeyForDayOfYear(1), '1-1');
      expect(jalaliKeyForDayOfYear(31), '1-31');
      expect(jalaliKeyForDayOfYear(32), '2-1');
      expect(jalaliKeyForDayOfYear(186), '6-31');
      expect(jalaliKeyForDayOfYear(187), '7-1');
      expect(jalaliKeyForDayOfYear(336), '11-30');
      expect(jalaliKeyForDayOfYear(337), '12-1');
      expect(jalaliKeyForDayOfYear(366), '12-30');
      final keys = {for (var d = 1; d <= 366; d++) jalaliKeyForDayOfYear(d)};
      expect(keys, hasLength(366));
    });

    test('loads from the asset bundle', () async {
      final loaded = await PrayerCityCatalog.load();
      expect(loaded.cities, hasLength(41));
      final times = await loadCityTimes(22);
      expect(times['1-1']!['fajr'], '5:04');
    });
  });

  // ─────────────────────────────── Settings ───────────────────────────────
  group('AppSettings', () {
    test('defaults: Bukan, Iran time, no adjustments, system theme', () {
      const d = AppSettings.defaults;
      expect(d.cityId, 22);
      expect(d.utcOffsetMinutes, iranUtcOffsetMinutes);
      expect(d.adjustments, isEmpty);
      expect(d.themeMode, AppThemeMode.system);
    });

    test('JSON round trip', () {
      const s = AppSettings(
        cityId: 128,
        utcOffsetMinutes: null,
        adjustments: {'fajr': -2, 'isha': 5},
        themeMode: AppThemeMode.dark,
      );
      expect(
        AppSettings.fromJson(
          jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
        ),
        s,
      );
    });

    test('fromJson drops unknown keys, zero and out-of-range adjustments', () {
      final s = AppSettings.fromJson({
        'adjustments': {'fajr': 0, 'isha': 500, 'bogus': 3},
        'themeMode': 'neon',
      });
      expect(s.adjustments, {'isha': 60});
      expect(s.themeMode, AppThemeMode.system);
      expect(s.cityId, 22);
    });

    test('copyWith can clear the time zone to follow the device', () {
      expect(
        AppSettings.defaults
            .copyWith(utcOffsetMinutes: () => null)
            .utcOffsetMinutes,
        isNull,
      );
      expect(
        AppSettings.defaults.copyWith(cityId: 5).utcOffsetMinutes,
        iranUtcOffsetMinutes,
      );
    });

    test('formatUtcOffset', () {
      expect(formatUtcOffset(210), 'UTC+3:30');
      expect(formatUtcOffset(0), 'UTC+0');
      expect(formatUtcOffset(-300), 'UTC−5');
      expect(formatUtcOffset(345), 'UTC+5:45');
    });
  });

  group('SettingsController', () {
    final catalog = _catalog();

    test('persists and reloads', () async {
      SharedPreferences.setMockInitialValues({});
      final c = SettingsController();
      await c.update(
        AppSettings.defaults.copyWith(
          cityId: 210,
          themeMode: AppThemeMode.light,
        ),
      );
      final reloaded = SettingsController();
      await reloaded.load(catalog: catalog);
      expect(reloaded.value.cityId, 210);
      expect(reloaded.value.themeMode, AppThemeMode.light);
    });

    test('migrates first-release settings by city name', () async {
      SharedPreferences.setMockInitialValues({
        SettingsController.legacyPrefsKey: jsonEncode({
          'cityName': 'مهاباد',
          'latitude': 36.76,
          'longitude': 45.72,
          'utcOffsetMinutes': 210,
          'timesSource': 'calculated',
          'adjustments': {'fajr': 2},
          'themeMode': 'dark',
        }),
      });
      final c = SettingsController();
      await c.load(catalog: catalog);
      expect(catalog.resolve(c.value.cityId).name, 'مهاباد');
      expect(c.value.adjustments, {'fajr': 2});
      expect(c.value.themeMode, AppThemeMode.dark);
    });

    test('legacy custom city not in the catalog falls back to Bukan', () async {
      SharedPreferences.setMockInitialValues({
        SettingsController.legacyPrefsKey: jsonEncode({'cityName': 'استانبول'}),
      });
      final c = SettingsController();
      await c.load(catalog: catalog);
      expect(c.value.cityId, 22);
    });

    test(
      'saved city removed from the catalog falls back to the default',
      () async {
        SharedPreferences.setMockInitialValues({
          SettingsController.prefsKey: jsonEncode({'cityId': 424242}),
        });
        final c = SettingsController();
        await c.load(catalog: catalog);
        expect(c.value.cityId, 22);
      },
    );

    test('corrupt storage keeps defaults', () async {
      SharedPreferences.setMockInitialValues({
        SettingsController.prefsKey: '{not json',
      });
      final c = SettingsController();
      await c.load(catalog: catalog);
      expect(c.value, AppSettings.defaults);
    });

    test('notifies listeners once per real change', () async {
      SharedPreferences.setMockInitialValues({});
      final c = SettingsController();
      var calls = 0;
      c.addListener(() => calls++);
      await c.update(AppSettings.defaults);
      expect(calls, 0, reason: 'no-op update');
      await c.update(AppSettings.defaults.copyWith(cityId: 20));
      await c.reset();
      expect(calls, 2);
    });
  });

  group('AppClock', () {
    tearDown(() => AppClock.configure(AppSettings.defaults));

    test('fixed offset shows wall-clock time in that zone', () {
      AppClock.configure(
        AppSettings.defaults.copyWith(utcOffsetMinutes: () => 0),
      );
      final utc = DateTime.now().toUtc();
      final now = AppClock.now();
      expect(now.isUtc, isFalse);
      expect(
        DateTime.utc(now.year, now.month, now.day, now.hour, now.minute)
            .difference(
              DateTime.utc(utc.year, utc.month, utc.day, utc.hour, utc.minute),
            )
            .inMinutes
            .abs(),
        lessThanOrEqualTo(1),
      );
    });

    test('null offset follows the device', () {
      AppClock.configure(
        AppSettings.defaults.copyWith(utcOffsetMinutes: () => null),
      );
      expect(
        AppClock.now().difference(DateTime.now()).inSeconds.abs(),
        lessThanOrEqualTo(1),
      );
    });
  });

  group('applyPrayerSettings', () {
    final base = PrayerData(const {}, jalaliMonthLengths)..hadiths = ['h'];
    final bukan = _times(22);

    test('uses the city table unchanged without adjustments', () {
      final d = applyPrayerSettings(base, AppSettings.defaults, bukan);
      expect(d.times['9-18'], bukan['9-18']);
      expect(d.hadiths, ['h'], reason: 'other content is kept');
    });

    test('shifts only adjusted prayers', () {
      final d = applyPrayerSettings(
        base,
        AppSettings.defaults.copyWith(adjustments: {'fajr': 3, 'isha': -2}),
        bukan,
      );
      expect(d.times['9-18']['fajr'], '5:54');
      expect(d.times['9-18']['isha'], '18:28');
      expect(d.times['9-18']['dhuhr'], '12:29');
    });

    test('drives PrayerSchedule for the chosen city', () {
      final now = DateTime(2026, 12, 9, 10); // 18 Azar 1405
      final tehran = applyPrayerSettings(
        base,
        AppSettings.defaults,
        _times(_catalog().findByName('تهران')!.id),
      );
      final schedule = PrayerSchedule.resolve(data: tehran, now: now);
      expect(schedule.prayerTimes.keys, containsAll(prayerKeys));
      expect(schedule.prayerTimes['dhuhr'], isNot(bukan['9-18']['dhuhr']));
      expect(schedule.nextPrayer?.key, 'dhuhr');
    });

    test('shiftTime wraps around midnight', () {
      expect(shiftTime('23:58', 5), '0:03');
      expect(shiftTime('0:02', -5), '23:57');
      expect(shiftTime('5:04', 0), '5:04');
      expect(shiftTime('bad', 5), 'bad');
    });
  });

  // ──────────────────────────────── Widgets ────────────────────────────────
  group('SettingsPage', () {
    final catalog = _catalog();

    Future<SettingsController> pumpPage(
      WidgetTester tester, {
      double width = 900,
      AppSettings? initial,
    }) async {
      tester.view.physicalSize = Size(width, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final c = SettingsController(initial ?? AppSettings.defaults);
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(controller: c, catalog: catalog, isDark: true),
        ),
      );
      await tester.pumpAndSettle();
      return c;
    }

    for (final width in [340.0, 900.0]) {
      for (final dark in [true, false]) {
        testWidgets(
          'lays out without overflow at ${width}px, ${dark ? 'dark' : 'light'}',
          (tester) async {
            tester.view.physicalSize = Size(width, 1800);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final c = SettingsController(
              AppSettings.defaults.copyWith(
                adjustments: {'fajr': -12},
                utcOffsetMinutes: () => null,
              ),
            );
            await tester.pumpWidget(
              MaterialApp(
                home: SettingsPage(
                  controller: c,
                  catalog: catalog,
                  isDark: dark,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.text('تنظیمات'), findsOneWidget);
          },
        );
      }
    }

    testWidgets('shows the current city and its province', (tester) async {
      await pumpPage(tester);
      expect(find.text('بوکان'), findsOneWidget);
      expect(find.text('استان آذربایجان غربی'), findsOneWidget);
    });

    testWidgets('picking a city from the sheet saves it', (tester) async {
      final c = await pumpPage(tester);
      await tester.tap(find.byKey(const ValueKey('cityPickerRow')));
      await tester.pumpAndSettle();
      expect(find.text('انتخاب شهر'), findsOneWidget);
      expect(
        find.text('کردستان'),
        findsOneWidget,
        reason: 'grouped by province',
      );

      final sanandaj = catalog.findByName('سنندج')!;
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('city-${sanandaj.id}')),
        200,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.byKey(ValueKey('city-${sanandaj.id}')));
      await tester.pumpAndSettle();

      expect(c.value.cityId, sanandaj.id);
      expect(find.text('سنندج'), findsOneWidget);
      expect(find.text('استان کردستان'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(SettingsController.prefsKey),
        contains('"cityId":${sanandaj.id}'),
      );
    });

    testWidgets('city search filters the list and shows an empty state', (
      tester,
    ) async {
      await pumpPage(tester);
      await tester.tap(find.byKey(const ValueKey('cityPickerRow')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('citySearch')),
        'مریوان',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('city-${catalog.findByName('مریوان')!.id}')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('city-22')), findsNothing);

      await tester.enterText(find.byKey(const ValueKey('citySearch')), 'xyz');
      await tester.pumpAndSettle();
      expect(find.text('شهری پیدا نشد'), findsOneWidget);
    });

    testWidgets('dismissing the sheet keeps the city', (tester) async {
      final c = await pumpPage(tester);
      await tester.tap(find.byKey(const ValueKey('cityPickerRow')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5)); // barrier
      await tester.pumpAndSettle();
      expect(c.value.cityId, 22);
    });

    testWidgets('Hanafi cities are labelled', (tester) async {
      await pumpPage(
        tester,
        initial: AppSettings.defaults.copyWith(
          cityId: catalog.findByName('ریگان')!.id,
        ),
      );
      expect(find.text('عصر حنفی'), findsOneWidget);
    });

    testWidgets('adjustment steppers change and clamp the value', (
      tester,
    ) async {
      final c = await pumpPage(
        tester,
        initial: AppSettings.defaults.copyWith(adjustments: {'isha': 59}),
      );
      final plus = find.byKey(const ValueKey('adj-fajr-plus'));
      await tester.ensureVisible(plus);
      await tester.tap(plus);
      await tester.pumpAndSettle();
      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(c.value.adjustments['fajr'], 2);
      expect(find.text('+۲'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('adj-fajr-minus')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('adj-fajr-minus')));
      await tester.pumpAndSettle();
      expect(
        c.value.adjustments.containsKey('fajr'),
        isFalse,
        reason: 'zero is removed',
      );

      final ishaPlus = find.byKey(const ValueKey('adj-isha-plus'));
      await tester.ensureVisible(ishaPlus);
      await tester.tap(ishaPlus);
      await tester.pumpAndSettle();
      expect(c.value.adjustments['isha'], 60);
      expect(
        tester.widget<IconButton>(ishaPlus).onPressed,
        isNull,
        reason: 'disabled at +60',
      );
    });

    testWidgets('theme choice is saved', (tester) async {
      final c = await pumpPage(tester);
      await tester.ensureVisible(find.text('تاریک'));
      await tester.tap(find.text('تاریک'));
      await tester.pumpAndSettle();
      expect(c.value.themeMode, AppThemeMode.dark);
    });

    testWidgets('time zone other than Iran shows a warning', (tester) async {
      await pumpPage(
        tester,
        initial: AppSettings.defaults.copyWith(utcOffsetMinutes: () => 0),
      );
      expect(find.textContaining('به وقت ایران منتشر شده'), findsOneWidget);
    });

    testWidgets('time zone row shows Iran by default, with no warning', (
      tester,
    ) async {
      await pumpPage(tester, width: 375);
      final row = find.byKey(const ValueKey('timeZoneRow'));
      expect(
        find.descendant(of: row, matching: find.text('وقت ایران')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text('UTC+3:30')),
        findsOneWidget,
      );
      expect(find.textContaining('به وقت ایران منتشر شده'), findsNothing);
      expect(find.text('منطقه زمانی'), findsOneWidget, reason: 'no duplicate');
    });

    for (final width in [340.0, 900.0]) {
      testWidgets('picking a time zone from the sheet saves it (${width}px)', (
        tester,
      ) async {
        final c = await pumpPage(tester, width: width);
        await tester.tap(find.byKey(const ValueKey('timeZoneRow')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('پیشنهادی'), findsOneWidget);
        expect(find.text('سایر مناطق'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('tz-$iranUtcOffsetMinutes')),
          findsOneWidget,
        );

        final dubai = find.byKey(const ValueKey('tz-240'));
        await tester.scrollUntilVisible(
          dubai,
          100,
          scrollable: find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          find.descendant(of: dubai, matching: find.text('دبی، باکو، ایروان')),
          findsOneWidget,
        );
        await tester.tap(dubai);
        await tester.pumpAndSettle();

        expect(c.value.utcOffsetMinutes, 240);
        final row = find.byKey(const ValueKey('timeZoneRow'));
        expect(
          find.descendant(of: row, matching: find.text('دبی، باکو، ایروان')),
          findsOneWidget,
        );
        expect(find.textContaining('به وقت ایران منتشر شده'), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getString(SettingsController.prefsKey),
          contains('"utcOffsetMinutes":240'),
        );
      });
    }

    testWidgets('"device" can be chosen and is not confused with dismiss', (
      tester,
    ) async {
      final c = await pumpPage(tester, width: 375);
      await tester.tap(find.byKey(const ValueKey('timeZoneRow')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tz-device')));
      await tester.pumpAndSettle();
      expect(c.value.utcOffsetMinutes, isNull);
      expect(find.text('مطابق دستگاه'), findsOneWidget);

      // Dismissing keeps the current choice.
      await tester.tap(find.byKey(const ValueKey('timeZoneRow')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(c.value.utcOffsetMinutes, isNull);
    });

    testWidgets('adjustment rows stay on one line on mobile', (tester) async {
      await pumpPage(tester, width: 375);
      final label = tester.getCenter(find.text('اذان صبح'));
      final plus = tester.getCenter(find.byKey(const ValueKey('adj-fajr-plus')));
      expect((label.dy - plus.dy).abs(), lessThan(8));
    });

    test('timeZoneTitle names every offering', () {
      expect(timeZoneTitle(null), 'مطابق دستگاه');
      expect(timeZoneTitle(iranUtcOffsetMinutes), 'وقت ایران');
      for (final o in timeZoneOffsets) {
        expect(timeZonePlaces.containsKey(o), isTrue, reason: '$o');
      }
    });

    testWidgets('reset asks for confirmation, then restores defaults', (
      tester,
    ) async {
      final c = await pumpPage(
        tester,
        initial: AppSettings.defaults.copyWith(
          cityId: 20,
          adjustments: {'fajr': 4},
        ),
      );
      final reset = find.byKey(const ValueKey('resetSettings'));
      await tester.ensureVisible(reset);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      await tester.tap(find.text('انصراف'));
      await tester.pumpAndSettle();
      expect(c.value.cityId, 20);

      await tester.tap(reset);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirmReset')));
      await tester.pumpAndSettle();
      expect(c.value, AppSettings.defaults);
      expect(
        tester.widget<TextButton>(reset).onPressed,
        isNull,
        reason: 'disabled at defaults',
      );
    });
  });

  // ─────────────────────────────── End to end ───────────────────────────────
  testWidgets('app: changing city updates prayer times and weather location', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final repo = _FakeRepository();

    await tester.runAsync(() async {
      await tester.pumpWidget(PrayerApp(repository: repo));
      for (
        var i = 0;
        i < 20 && find.byType(Dashboard).evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(Dashboard), findsOneWidget);
    expect(find.text('هوای بوکان'), findsOneWidget);
    expect(repo.requests.last, (
      PrayerCity.bukan.latitude,
      PrayerCity.bukan.longitude,
    ));
    final bukanData = tester.widget<Dashboard>(find.byType(Dashboard)).data;
    expect(bukanData.times, hasLength(366));

    await tester.tap(find.byKey(const ValueKey('settingsBtn')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(
      const Duration(seconds: 1),
    ); // a new route's first frame is offstage
    expect(find.byType(SettingsPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cityPickerRow')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final mashhad = _catalog().findByName('مشهد')!;
    await tester.enterText(find.byKey(const ValueKey('citySearch')), 'مشهد');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(ValueKey('city-${mashhad.id}')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('استان خراسان رضوی'),
      findsOneWidget,
      reason: 'settings shows the new city',
    );
    await tester.tap(find.byKey(const ValueKey('settingsBack')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SettingsPage), findsNothing);

    expect(find.text('هوای مشهد'), findsOneWidget);
    expect(repo.requests.last, (mashhad.latitude, mashhad.longitude));
    final mashhadData = tester.widget<Dashboard>(find.byType(Dashboard)).data;
    expect(mashhadData.times, _times(mashhad.id));
    // Mashhad is ~13° east of Bukan, so its noon is ~54 min earlier; Bukan's
    // table also keeps a ~10 min precaution after solar noon.
    expect(
      _min(bukanData.times['9-18']['dhuhr']) -
          _min(mashhadData.times['9-18']['dhuhr']),
      inInclusiveRange(45, 75),
    );
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(SettingsController.prefsKey),
      contains('"cityId":${mashhad.id}'),
    );

    await tester.pumpWidget(const SizedBox()); // stop timers
    await tester.pump(const Duration(seconds: 1));
  });
}
