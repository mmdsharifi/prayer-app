import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:prayer_app/app/app_router.dart';
import 'package:prayer_app/app/app_session.dart';
import 'package:prayer_app/core/app_settings.dart';
import 'package:prayer_app/core/muhasaba/muhasaba_journal.dart';
import 'package:prayer_app/core/reminders/reminder_plan.dart';
import 'package:prayer_app/data/audio_downloads.dart';
import 'package:prayer_app/data/blob/blob_store.dart';
import 'package:prayer_app/data/font_downloads.dart';
import 'package:prayer_app/data/hadith_repository.dart';
import 'package:prayer_app/data/islamic_data_repository.dart';
import 'package:prayer_app/data/kv_store.dart';
import 'package:prayer_app/data/notify/local_notifier.dart';
import 'package:prayer_app/features/me/me_tab.dart';
import 'package:prayer_app/features/me/muhasaba_page.dart' show DeedRow;
import 'package:shared_preferences/shared_preferences.dart';
import 'helpers/fake_audio.dart';
import 'helpers/hadith_fakes.dart';
import 'helpers/quran_fakes.dart';

late GoRouter _router;
late AppSession _session;
late NoLocalNotifier _notifier;

Future<void> _await(WidgetTester tester, Future<void> future) async {
  var done = false;
  Object? error;
  future.then(
    (_) => done = true,
    onError: (Object e) {
      error = e;
      done = true;
    },
  );
  for (var i = 0; i < 1000 && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump();
  }
  if (error != null) throw error!;
  expect(done, isTrue, reason: 'setup did not finish');
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 400 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(finder, findsWidgets);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpApp(
  WidgetTester tester, {
  String location = '/me/muhasaba',
  Size size = const Size(1280, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  rootBundle.clear();
  final store = MemoryKeyValueStore();
  _notifier = NoLocalNotifier();
  _session = AppSession(
    notifier: _notifier,
    audioEngine: FakeAudioEngine.new,
    fontDownloads: FontDownloads(
      blobs: Future.value(MemoryBlobStore()),
      client: MockClient((_) async => http.Response.bytes(const [0], 200)),
      register: (_, _) async {},
    ),
    audioDownloads: AudioDownloads(
      blobs: Future.value(MemoryBlobStore()),
      client: MockClient((_) async => http.Response.bytes(const [1], 200)),
    ),
    repository: const AssetIslamicDataRepository(),
    store: store,
    quranRepository: fakeQuranRepository(client: fakeQuranEnc()),
    hadithRepository: HadithRepository(
      store: () async => store,
      blobs: Future.value(MemoryBlobStore()),
      client: fakeHadithServer(),
    ),
  );
  await _await(tester, _session.load());
  _router = buildAppRouter(initialLocation: location);
  addTearDown(_router.dispose);
  await tester.pumpWidget(
    AppScope(
      session: _session,
      child: MaterialApp.router(
        routerConfig: _router,
        builder: appDirectionBuilder,
      ),
    ),
  );
  await _settle(tester);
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
  group('NTF reminders', () {
    test('NTF-01 all off by default; each kind at its anchor', () {
      expect(AppSettings.defaults.reminders, isEmpty);
      expect(
        planReminders(
          settings: AppSettings.defaults,
          now: DateTime(2026, 12, 10, 10),
          timesOn: _times,
        ),
        isEmpty,
      );
      // 2026-12-10 is a Thursday.
      final plan = planReminders(
        settings: const AppSettings(
          reminders: {
            ReminderKind.muhasaba,
            ReminderKind.morning,
            ReminderKind.evening,
            ReminderKind.kahf,
            ReminderKind.duha,
          },
          reviewMinutesAfterIsha: 45,
        ),
        now: DateTime(2026, 12, 10, 10),
        timesOn: _times,
      );
      final first = {
        for (final k in ReminderKind.values)
          k: plan.firstWhere((s) => s.kind == k),
      };
      expect(first[ReminderKind.morning]!.at, DateTime(2026, 12, 11, 5, 45));
      expect(first[ReminderKind.duha]!.at, DateTime(2026, 12, 11, 7, 20));
      expect(first[ReminderKind.evening]!.at, DateTime(2026, 12, 10, 15, 15));
      expect(first[ReminderKind.muhasaba]!.at, DateTime(2026, 12, 10, 19, 15));
      expect(first[ReminderKind.muhasaba]!.route, '/me/muhasaba/review');
      expect(first[ReminderKind.morning]!.route, '/dhikr/morning');
      final kahf = plan.where((s) => s.kind == ReminderKind.kahf).toList();
      expect(kahf.map((s) => s.at), [
        DateTime(2026, 12, 10, 17),
        DateTime(2026, 12, 17, 17),
      ]);
      expect(
        plan.every((s) => s.at.isAfter(DateTime(2026, 12, 10, 10))),
        isTrue,
      );
      expect(plan.map((s) => s.id).toSet(), hasLength(plan.length));
    });

    test('NTF-02 a rolling 7-day window, under the iOS limit of 64', () {
      final plan = planReminders(
        settings: AppSettings(reminders: ReminderKind.values.toSet()),
        now: DateTime(2026, 12, 10, 0, 1),
        timesOn: _times,
      );
      expect(plan.last.at.isBefore(DateTime(2026, 12, 18, 23, 59)), isTrue);
      expect(plan.length, lessThan(64));
    });

    testWidgets(
      'NTF-02 changing adjustments reschedules; nothing asked at launch',
      (tester) async {
        await _pumpApp(tester, location: '/me');
        expect(_notifier.permissionRequests, 0, reason: 'never at launch');
        final s = _session.settings;
        await _await(
          tester,
          s.update(s.value.copyWith(reminders: {ReminderKind.morning})),
        );
        await _settle(tester);
        final before = _notifier.scheduled.first.at;
        await _await(
          tester,
          s.update(s.value.copyWith(adjustments: {'fajr': 10})),
        );
        await _settle(tester);
        expect(
          _notifier.scheduled.first.at,
          before.add(const Duration(minutes: 10)),
        );
        _session.dispose();
      },
    );

    testWidgets(
      'NTF-01 Muhasaba offers the evening reminder once, in context',
      (tester) async {
        await _pumpApp(tester);
        await _until(tester, find.byKey(const ValueKey('reminderOffer')));
        await tester.tap(find.byKey(const ValueKey('reminderOfferYes')));
        await _settle(tester);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await _settle(tester);
        expect(_notifier.permissionRequests, 1);
        expect(
          _session.settings.value.reminders,
          contains(ReminderKind.muhasaba),
        );
        expect(
          _notifier.scheduled.any((r) => r.kind == ReminderKind.muhasaba),
          isTrue,
        );
        expect(find.byKey(const ValueKey('reminderOffer')), findsNothing);
        expect(await tester.runAsync(_session.reminders.wasOffered), isTrue);
        _session.dispose();
      },
    );

    testWidgets(
      'NTF-03 where reminders only arrive while open, the UI says so',
      (tester) async {
        await _pumpApp(tester, location: '/me/settings');
        expect(find.byKey(const ValueKey('reminder-muhasaba')), findsOneWidget);
        expect(find.textContaining('تا وقتی برنامه باز است'), findsNothing);
        _session.dispose();
      },
    );
  });

  group('MHS screens', () {
    testWidgets('MHS-07 the privacy line is always visible', (tester) async {
      await _pumpApp(tester);
      await _until(tester, find.byKey(const ValueKey('muhasabaPrivacy')));
      expect(find.byKey(const ValueKey('deed-jamaat')), findsOneWidget);
      expect(find.byKey(const ValueKey('deed-gheebat')), findsOneWidget);
      expect(find.textContaining('امتیاز'), findsNothing, reason: 'D-1');
      _session.dispose();
    });

    testWidgets('MHS-03 a deed opens to its ayah or hadith', (tester) async {
      await _pumpApp(tester);
      await _until(tester, find.byKey(const ValueKey('deedInfo-jamaat')));
      await tester.tap(find.byKey(const ValueKey('deedInfo-jamaat')));
      await _settle(tester);
      expect(find.byKey(const ValueKey('deedSource-jamaat')), findsOneWidget);
      expect(find.text('بقره، آیه ۴۳'), findsOneWidget);
      _session.dispose();
    });

    testWidgets(
      'J6 MHS-02 MHS-05 morning adhkar tick the review; +3 istighfar shows in the chart',
      (tester) async {
        await _pumpApp(tester);
        await _until(tester, find.byKey(const ValueKey('deedCheck-morning')));
        final azkar = _session.dhikr.azkar(_session.data!);
        for (final item in azkar.morningList) {
          azkar.toggleCompletedDirect(item);
        }
        await _settle(tester);
        expect(
          tester
              .widget<Checkbox>(find.byKey(const ValueKey('deedCheck-morning')))
              .value,
          isTrue,
        );
        final plus = find.byKey(const ValueKey('deedPlus-istighfar'));
        await tester.ensureVisible(plus);
        for (var i = 0; i < 3; i++) {
          await tester.tap(plus);
          await tester.pump();
        }
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('deedCount-istighfar')))
              .data,
          '۳',
        );
        final today = _session.muhasaba.today;
        expect(_session.muhasaba.journal.day(today), {
          'morning': 1,
          'istighfar': 3,
        });
        final bar = find.byKey(ValueKey('bar-good-$today'));
        await tester.ensureVisible(bar);
        expect(tester.getSize(bar).height, greaterThan(50));
        expect(find.byKey(const ValueKey('mostConsistent')), findsOneWidget);
        _session.dispose();
      },
    );

    testWidgets('MHS-04 the evening review ends calmly with istighfar', (
      tester,
    ) async {
      await _pumpApp(tester, location: '/me/muhasaba/review');
      await _until(tester, find.byKey(const ValueKey('reviewStep-0')));
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(const ValueKey('reviewNext')));
        await _settle(tester);
      }
      expect(find.byKey(const ValueKey('reviewSummary')), findsOneWidget);
      expect(find.byKey(const ValueKey('istighfarDua')), findsOneWidget);
      expect(
        _session.muhasaba.journal.isReviewed(_session.muhasaba.today),
        isTrue,
      );
      _session.dispose();
    });

    testWidgets('MHS-05 a past day opens from the week strip', (tester) async {
      await _pumpApp(tester);
      await _until(tester, find.byKey(const ValueKey('muhasabaPrivacy')));
      final yesterday = isoDate(
        parseIsoDate(_session.muhasaba.today).subtract(const Duration(days: 1)),
      );
      await tester.tap(find.byKey(ValueKey('weekDay-$yesterday')));
      await _settle(tester);
      expect(_router.state.uri.path, '/me/muhasaba/$yesterday');
      _session.dispose();
    });

    testWidgets('MHS-01 a phone shows the review without overflow', (
      tester,
    ) async {
      await _pumpApp(tester, size: const Size(375, 812));
      await _until(tester, find.byKey(const ValueKey('deed-jamaat')));
      expect(tester.takeException(), isNull);
      _session.dispose();
    });

    testWidgets('MHS-01 a wide screen keeps each counter beside its title', (
      tester,
    ) async {
      double columns(WidgetTester t) => t
          .widgetList<DeedRow>(find.byType(DeedRow))
          .map((w) => t.getTopRight(find.byWidget(w)).dx.roundToDouble())
          .toSet()
          .length
          .toDouble();
      await _pumpApp(tester, size: const Size(1280, 800));
      await _until(tester, find.byKey(const ValueKey('deed-jamaat')));
      expect(columns(tester), 2, reason: 'deeds split into two columns');
      final row = tester.getSize(find.byKey(const ValueKey('deed-jamaat')));
      expect(row.width, lessThan(360));
      expect(tester.takeException(), isNull);
      _session.dispose();
    });
  });

  group('ME and SET', () {
    testWidgets('SET-01 the existing settings stay at /me/settings', (
      tester,
    ) async {
      await _pumpApp(tester, location: '/me/settings');
      await _until(tester, find.byKey(const ValueKey('themeModeSegments')));
      expect(find.byKey(const ValueKey('resetSettings')), findsOneWidget);
      _session.dispose();
    });
    test('ME-01 greeting by time of day', () {
      expect(greetingFor(DateTime(2026, 1, 1, 7)), 'صبح بخیر');
      expect(greetingFor(DateTime(2026, 1, 1, 14)), 'روز بخیر');
      expect(greetingFor(DateTime(2026, 1, 1, 18)), 'عصر بخیر');
      expect(greetingFor(DateTime(2026, 1, 1, 23)), 'شب بخیر');
    });

    testWidgets('ME-01 the Me header shows a greeting and small stats', (
      tester,
    ) async {
      await _pumpApp(tester, location: '/me');
      await _until(tester, find.byKey(const ValueKey('meGreeting')));
      expect(find.byKey(const ValueKey('meReadingStreak')), findsOneWidget);
      expect(find.byKey(const ValueKey('meDaysReviewed')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('meMuhasaba')));
      await _settle(tester);
      expect(_router.state.uri.path, '/me/muhasaba');
      _session.dispose();
    });

    testWidgets('SET-02 settings live under Me with the new sections', (
      tester,
    ) async {
      await _pumpApp(tester, location: '/me/settings');
      await _until(tester, find.byKey(const ValueKey('dayBoundary')));
      for (final k in [
        'themeModeSegments',
        'reminder-morning',
        'reviewTime',
        'settingsReciter',
        'settingsQuranSize',
        'muhasabaExport',
        'muhasabaDeleteAll',
      ]) {
        expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
      }
      final journal = _session.muhasaba.journal;
      await _await(tester, journal.load());
      journal.markReviewed('2026-12-01');
      final del = find.byKey(const ValueKey('muhasabaDeleteAll'));
      await tester.ensureVisible(del);
      await tester.tap(del);
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('muhasabaDeleteConfirm')));
      await _settle(tester);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await _settle(tester);
      expect(journal.dates, isEmpty);
      _session.dispose();
    });

    testWidgets('SET-02 import asks before replacing and says what it did', (
      tester,
    ) async {
      await _pumpApp(tester, location: '/me/settings');
      await _until(tester, find.byKey(const ValueKey('muhasabaImport')));
      final m = _session.muhasaba;
      await _await(tester, m.load(_session.data!));
      final journal = m.journal;
      journal.markReviewed('2026-12-01');
      Future<void> paste(String text) async {
        final b = find.byKey(const ValueKey('muhasabaImport'));
        await tester.ensureVisible(b);
        await tester.tap(b);
        await _settle(tester);
        await tester.enterText(
          find.byKey(const ValueKey('muhasabaImportField')),
          text,
        );
        await tester.tap(find.byKey(const ValueKey('muhasabaImportConfirm')));
        await _settle(tester);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await _settle(tester);
      }

      await paste('{"days": ');
      expect(find.textContaining('خوانا نیست'), findsOneWidget);
      expect(journal.isReviewed('2026-12-01'), isTrue);
      await tester.pump(const Duration(seconds: 5));
      await _settle(tester);

      await paste('{"days": {"2026-12-10": {"quran": 2}}}');
      expect(find.byKey(const ValueKey('muhasabaImportReplace')), findsOne);
      await tester.tap(find.byKey(const ValueKey('muhasabaImportReplace')));
      await _settle(tester);
      expect(journal.count('2026-12-10', 'quran'), 2);
      expect(journal.isReviewed('2026-12-01'), isFalse);
      expect(find.textContaining('بازگردانده شد'), findsOneWidget);
      _session.dispose();
    });
  });
}
