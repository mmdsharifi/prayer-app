// Spec 000 §5.2: the Quran index, reader, Aa sheet and packs (QRN-*),
// HOME-02, and journeys J2 and J8.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:go_router/go_router.dart';
import 'package:prayer_app/app/app_router.dart';
import 'package:prayer_app/app/app_session.dart';
import 'package:prayer_app/core/quran/quran.dart';
import 'package:prayer_app/data/audio_downloads.dart';
import 'package:prayer_app/data/blob/blob_store.dart';
import 'package:prayer_app/data/font_downloads.dart';
import 'package:prayer_app/data/islamic_data_repository.dart';
import 'package:prayer_app/data/kv_store.dart';
import 'package:prayer_app/data/quran_repository.dart';
import 'package:prayer_app/ui/design/design_system.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prayer_app/app/recitation_session.dart';

import 'helpers/fake_audio.dart';
import 'helpers/quran_fakes.dart';

late GoRouter _router;
late AppSession _session;
late FakeAudioEngine _audio;

String _path() => _router.state.uri.path;

/// Waits for [future], alternating real time (isolates, as in `compute`) with
/// frames (asset messages are delivered on pumps).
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

/// The app at [location] with bundled data, a fake QuranEnc and in-memory
/// stores. [home] loads the real Home (prayer data) first.
Future<void> pumpApp(
  WidgetTester tester, {
  String location = '/quran',
  bool home = false,
  bool offline = false,
  Duration? delay,
  MemoryBlobStore? blobs,
  MemoryKeyValueStore? store,
  Future<void> Function(AppSession s)? before,
  Size size = const Size(1280, 1600),
}) async {
  // Desktop width: Home's times bar only fits wide in the test font (§9.4
  // checks 375 px in the browser).
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  _audio = FakeAudioEngine();
  _session = AppSession(
    audioEngine: () => _audio,
    fontDownloads: FontDownloads(
      blobs: Future.value(MemoryBlobStore()),
      client: MockClient(
        (_) async => http.Response.bytes(const [0, 1, 0, 0], 200),
      ),
      register: (_, _) async {},
    ),
    audioDownloads: AudioDownloads(
      blobs: Future.value(MemoryBlobStore()),
      client: MockClient(
        (_) async => http.Response.bytes(const [1, 2, 3], 200),
      ),
    ),
    repository: const AssetIslamicDataRepository(),
    store: store ?? MemoryKeyValueStore(),
    quranRepository: fakeQuranRepository(
      client: fakeQuranEnc(offline: offline, delay: delay),
      blobs: blobs,
    ),
  );
  // Home's session runs a clock timer; that test disposes it itself.
  if (!home) addTearDown(_session.dispose);
  if (home) await _await(tester, _session.load());
  if (before != null) await _await(tester, before(_session));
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
  if (home) {
    // Home's sky animates forever; pump past the entrance instead of settling.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  } else {
    await tester.pumpAndSettle();
  }
}

Text _ayahText(WidgetTester tester, AyahRef r) => tester.widget<Text>(
  find.descendant(
    of: find.byKey(ValueKey('ayah-${r.surah}-${r.ayah}')),
    matching: find.byWidgetPredicate(
      (w) =>
          w is Text &&
          (w.data ?? w.textSpan?.toPlainText() ?? '').contains('۝'),
    ),
  ),
);

BoxDecoration _ayahDecoration(WidgetTester tester, AyahRef r) =>
    tester
            .widget<AnimatedContainer>(
              find.descendant(
                of: find.byKey(ValueKey('ayah-${r.surah}-${r.ayah}')),
                matching: find.byType(AnimatedContainer),
              ),
            )
            .decoration!
        as BoxDecoration;

void main() {
  group('QRN-01 index', () {
    testWidgets('QRN-01 one search: surah, juz, address and words', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.byKey(const ValueKey('surah-1')), findsOneWidget);
      expect(find.text('فاتحه'), findsOneWidget);
      expect(find.byKey(const ValueKey('quranSegments')), findsNothing);
      expect(find.byKey(const ValueKey('quranPacks')), findsOneWidget);

      final field = find.byKey(const ValueKey('quranSearch'));
      await tester.enterText(field, 'كهف');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('surah-18')), findsOneWidget);
      expect(find.byKey(const ValueKey('surah-1')), findsNothing);

      await tester.enterText(field, 'قل هو الله احد');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('hit-112-1')), findsOneWidget);

      await tester.enterText(field, '۲:۲۵۵');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('hit-ayah-2-255')), findsOneWidget);

      await tester.enterText(field, 'جزء ۲');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('juz-2')));
      await tester.pumpAndSettle();
      expect(_path(), '/quran/juz/2');
      expect(find.byKey(const ValueKey('ayah-2-142')), findsOneWidget);
    });

    testWidgets('QRN-01 the header link opens the packs', (tester) async {
      await pumpApp(
        tester,
        before: (s) async {
          await s.quran.load();
          await s.quran.download('persian_ih');
        },
      );
      await tester.tap(find.byKey(const ValueKey('quranPacks')));
      await tester.pumpAndSettle();
      expect(_path(), '/quran/packs');
    });

    testWidgets('QRN-01 sticky juz headers open the juz at its first ayah', (
      tester,
    ) async {
      await pumpApp(tester);
      final h1 = find.byKey(const ValueKey('juzHeader-1'));
      expect(h1, findsOneWidget);
      expect(find.byKey(const ValueKey('juzHeader-2')), findsOneWidget);
      // Surah 3 starts in juz 3, after the headers of juz 2 and 3.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('juzHeader-3'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('surah-3'))).dy),
      );

      // Past the search field the header pins; juz 1 (surahs 1–2) is still
      // on screen, so it stays at the top.
      final top = tester.getTopLeft(h1).dy;
      await tester.drag(
        find.byKey(const ValueKey('surah-1')),
        const Offset(0, -100),
      );
      await tester.pumpAndSettle();
      final pinned = tester.getTopLeft(h1).dy;
      expect(pinned, lessThan(top));
      await tester.drag(
        find.byKey(const ValueKey('surah-2')),
        const Offset(0, -40),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(h1).dy, pinned, reason: 'stays pinned');
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('surah-1'))).dy,
        lessThan(pinned + 1),
        reason: 'rows pass under it',
      );

      await tester.tap(find.byKey(const ValueKey('juzHeader-2')));
      await tester.pumpAndSettle();
      expect(_path(), '/quran/juz/2');
      final reader = tester.getTopLeft(
        find.byKey(const ValueKey('quranReader')),
      );
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('ayah-2-142'))).dy,
        closeTo(reader.dy, 1),
        reason: 'the first ayah of the juz is at the top',
      );
    });

    testWidgets('QRN-01 a page opens the reader at its first ayah', (
      tester,
    ) async {
      await pumpApp(tester, location: '/quran/page/604');
      expect(find.byKey(const ValueKey('ayah-112-1')), findsOneWidget);
    });
  });

  group('QRN-02 verses mode', () {
    testWidgets('QRN-02 a surah opens at its header with the bismillah', (
      tester,
    ) async {
      await pumpApp(tester, location: '/quran/surah/18');
      expect(find.byKey(const ValueKey('surahHeader-18')), findsOneWidget);
      expect(find.text('سورهٔ کهف'), findsWidgets);
      expect(find.byKey(const ValueKey('ayah-18-1')), findsOneWidget);
    });

    testWidgets('QRN-06 Quran font, line height ≥ 2 and Arabic-Indic markers', (
      tester,
    ) async {
      await pumpApp(tester, location: '/quran/surah/18');
      final t = _ayahText(tester, const AyahRef(18, 1));
      expect(t.style!.fontFamily, 'AmiriQuran');
      expect(t.style!.height, greaterThanOrEqualTo(2.0));
      expect(t.textSpan!.toPlainText(), endsWith('۝١'));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('ayah-18-10')),
        300,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('quranReader')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(
        _ayahText(tester, const AyahRef(18, 10)).textSpan!.toPlainText(),
        endsWith('۝١٠'),
      );
    });
  });

  group('QRN-03 the Aa sheet', () {
    testWidgets('QRN-03 the size applies live and is remembered', (
      tester,
    ) async {
      final store = MemoryKeyValueStore();
      await pumpApp(tester, location: '/quran/surah/1', store: store);
      await tester.tap(find.byKey(const ValueKey('quranAa')));
      await tester.pumpAndSettle();
      tester.widget<Slider>(find.byKey(const ValueKey('aaSize'))).onChanged!(4);
      await tester.pumpAndSettle();
      expect(
        _ayahText(tester, const AyahRef(1, 2)).style!.fontSize,
        AppText.quran(1.6).fontSize,
      );
      final saved = (await store.getJson('quran.prefs')).valueOrNull as Map;
      expect(saved['size'], 4);
      // Without packs the sheet offers the download.
      expect(
        find.byKey(const ValueKey('aaDownload-translation')),
        findsOneWidget,
      );
    });

    testWidgets('QRN-03 translation and tafsir show once downloaded', (
      tester,
    ) async {
      await pumpApp(
        tester,
        location: '/quran/surah/108',
        before: (s) async {
          await s.quran.load();
          await s.quran.download('persian_ih');
          await s.quran.download('persian_mokhtasar');
        },
      );
      final recorded = parseFixture('persian_ih');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('translation-108-1')))
            .data,
        recorded,
      );
      expect(find.byKey(const ValueKey('tafsir-108-1')), findsOneWidget);

      // Switching the translation off hides it.
      await tester.tap(find.byKey(const ValueKey('quranAa')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('aaShow-translation')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('translation-108-1')), findsNothing);
    });

    testWidgets('QRN-16 a script is downloaded on first choice and applies', (
      tester,
    ) async {
      await pumpApp(tester, location: '/quran/surah/1');
      await tester.tap(find.byKey(const ValueKey('quranAa')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('aaFont-sahel')));
      await tester.tap(find.byKey(const ValueKey('aaFont-sahel')));
      for (var i = 0; i < 20 && _session.quran.prefs.font != 'sahel'; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(_session.quran.prefs.font, 'sahel');
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('aaPreview')))
            .style!
            .fontFamily,
        'QuranSahel',
      );
      expect(
        _ayahText(tester, const AyahRef(1, 2)).style!.fontFamily,
        'QuranSahel',
      );
      expect(find.byKey(const ValueKey('aaFontDelete')), findsOneWidget);
    });
  });

  group('QRN-04 reading position', () {
    testWidgets('QRN-04 saved when scrolling settles', (tester) async {
      await pumpApp(tester, location: '/quran/surah/2');
      await tester.drag(
        find.byKey(const ValueKey('quranReader')),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      final p = _session.quran.position!;
      expect(p.surah, 2);
      expect(p.ayah, greaterThan(5));
    });

    testWidgets('MHS-02 opening the reader counts no page; scrolling does', (
      tester,
    ) async {
      await pumpApp(tester, location: '/quran/18/10');
      await tester.pumpAndSettle();
      final reading = _session.quran.reading;
      expect(reading.pagesToday, 0, reason: 'sent there, not read yet');
      await tester.drag(
        find.byKey(const ValueKey('quranReader')),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(reading.pagesToday, greaterThan(0));
    });

    testWidgets('QRN-04 Continue reading opens the saved ayah', (tester) async {
      await pumpApp(
        tester,
        before: (s) async {
          await s.quran.load();
          await s.quran.savePosition(const AyahRef(18, 10));
        },
      );
      await tester.tap(find.byKey(const ValueKey('continueReading')));
      await tester.pumpAndSettle();
      expect(_path(), '/quran/18/10');
      expect(find.byKey(const ValueKey('ayah-18-10')), findsOneWidget);
    });
  });

  group('QDATA-05 the packs page', () {
    testWidgets('QDATA-05 download with progress, then delete', (tester) async {
      await pumpApp(
        tester,
        location: '/quran/packs',
        delay: const Duration(milliseconds: 10),
      );
      expect(find.byKey(const ValueKey('pack-persian_saadi')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('packDownload-persian_ih')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.byKey(const ValueKey('packProgress-persian_ih')),
        findsOneWidget,
      );
      // 114 requests at 10 ms each, then the store write.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('packDelete-persian_ih')),
        findsOneWidget,
      );
      expect(_session.quran.prefs.translation, 'persian_ih');

      await tester.tap(find.byKey(const ValueKey('packDelete-persian_ih')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('packDeleteConfirm')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('packDownload-persian_ih')),
        findsOneWidget,
      );
      expect(_session.quran.installed, isEmpty);
    });
  });

  group('J8 offline', () {
    testWidgets(
      'QRN-07 J8 a downloaded pack still reads offline; a new one offers retry',
      (tester) async {
        final blobs = MemoryBlobStore();
        await _await(
          tester,
          fakeQuranRepository(blobs: blobs).download('persian_ih'),
        );
        await pumpApp(
          tester,
          location: '/quran/surah/108',
          offline: true,
          blobs: blobs,
          before: (s) async {
            await s.quran.load();
            await s.quran.setPrefs(
              s.quran.prefs.copyWith(translation: () => 'persian_ih'),
            );
          },
        );
        // QRN-07: Arabic and the downloaded translation, with no network.
        expect(find.byKey(const ValueKey('ayah-108-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('translation-108-1')), findsOneWidget);

        _router.push('/quran/packs');
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('packDownload-persian_mokhtasar')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('دانلود ناموفق'), findsOneWidget);
        expect(find.text('تلاش دوباره'), findsOneWidget);
      },
    );
  });

  group('HOME-02 the daily ayah opens the reader', () {
    testWidgets(
      'J2 tap the ayah, it is highlighted, read on into the next surah',
      (tester) async {
        await pumpApp(tester, location: '/', home: true);
        final ayah = find.byKey(const ValueKey('dailyAyah'));
        await tester.ensureVisible(ayah);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(ayah);
        // The text loads, then the reader is pushed and the ayah flies in.
        var sawHero = false;
        for (var i = 0; i < 60 && !_path().startsWith('/quran/'); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          sawHero |=
              find
                  .byWidgetPredicate(
                    (w) => w is Hero && '${w.tag}'.startsWith('ayah:'),
                  )
                  .evaluate()
                  .length >
              1;
        }
        expect(sawHero, isTrue, reason: 'the ayah text is a shared Hero');

        final parts = _path().split('/');
        expect(parts.length, 4, reason: _path());
        final ref = AyahRef(int.parse(parts[2]), int.parse(parts[3]));
        final c = AppColors.of(
          _session.isDark(tester.element(find.byType(Scaffold).last)),
        );
        expect(_ayahDecoration(tester, ref).color, c.ayahHighlight);
        await tester.pump(Motion.highlightPulse);
        await tester.pumpAndSettle();
        expect(_ayahDecoration(tester, ref).color, Colors.transparent);

        // Keep reading forward into the next surah.
        await tester.scrollUntilVisible(
          find.byKey(ValueKey('surahHeader-${ref.surah + 1}')),
          600,
          scrollable: find.descendant(
            of: find.byKey(const ValueKey('quranReader')),
            matching: find.byType(Scrollable),
          ),
          maxScrolls: 400,
        );
        expect(
          find.byKey(ValueKey('surahHeader-${ref.surah + 1}')),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox());
        _session.dispose();
      },
    );
  });

  group('QRN-11 recitation in the reader', () {
    Color hl(WidgetTester tester, AyahRef r) =>
        _ayahDecoration(tester, r).color!;

    testWidgets('QRN-11 play highlights the recited ayah and follows it', (
      tester,
    ) async {
      await pumpApp(tester, location: '/quran/surah/18');
      final c = AppColors.of(
        _session.isDark(tester.element(find.byType(Scaffold).last)),
      );
      expect(find.byKey(const ValueKey('quranPlayer')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('quranPlay')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('quranPlayer')), findsOneWidget);
      expect(_audio.last.path, endsWith('/001001.mp3'), reason: 'bismillah');

      _audio.finish();
      await tester.pumpAndSettle();
      expect(_audio.last.path, endsWith('/018001.mp3'));
      expect(hl(tester, const AyahRef(18, 1)), c.ayahHighlight);

      _audio.finish();
      await tester.pumpAndSettle();
      expect(hl(tester, const AyahRef(18, 2)), c.ayahHighlight);
      expect(hl(tester, const AyahRef(18, 1)), Colors.transparent);

      // A far ayah is brought into view.
      await _session.recitation.play(
        _session.quran.meta!,
        const AyahRef(18, 100),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('ayah-18-100')).hitTestable(),
        findsOneWidget,
      );
      expect(hl(tester, const AyahRef(18, 100)), c.ayahHighlight);
    });

    testWidgets('QRN-05 play from an ayah in its sheet', (tester) async {
      await pumpApp(tester, location: '/quran/18/10');
      await tester.longPress(find.byKey(const ValueKey('ayah-18-10')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ayahPlay')));
      await tester.pumpAndSettle();
      expect(_audio.last.path, endsWith('/018010.mp3'));
      expect(find.byKey(const ValueKey('quranPlayer')), findsOneWidget);
    });

    testWidgets(
      'QRN-11 each ayah plays from its button; the card plays the surah',
      (tester) async {
        await pumpApp(tester, location: '/quran/surah/108');
        await tester.tap(find.byKey(const ValueKey('ayahPlay-108-2')));
        await tester.pumpAndSettle();
        expect(_audio.last.path, endsWith('/108002.mp3'));
        await tester.tap(find.byKey(const ValueKey('ayahPlay-108-2')));
        await tester.pumpAndSettle();
        expect(_audio.paused, isTrue, reason: 'the playing ayah pauses');

        await tester.tap(find.byKey(const ValueKey('surahPlay-108')));
        await tester.pumpAndSettle();
        expect(_audio.last.path, endsWith('/001001.mp3'));
        expect(_session.recitation.onlySurah, 108);
      },
    );

    testWidgets(
      'QRN-12 the player: speed, reciter, stop; leaving keeps it playing',
      (tester) async {
        await pumpApp(tester, location: '/quran/18/10');
        await tester.tap(find.byKey(const ValueKey('quranPlay')));
        await tester.pumpAndSettle();
        expect(_audio.last.path, endsWith('/018010.mp3'));

        expect(
          tester.widget<Text>(find.byKey(const ValueKey('playerWhere'))).data,
          'سورهٔ کهف · آیهٔ ۱۰',
        );
        // Speed lives in the more sheet.
        await tester.tap(find.byKey(const ValueKey('playerSettings')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('recitationSheet')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('speed-1.25')));
        await tester.pumpAndSettle();
        expect(_audio.speed, 1.25);
        await tester.tap(
          find.byKey(const ValueKey('reciter-minshawi_children')),
        );
        await tester.pumpAndSettle();
        expect(
          _audio.last.toString(),
          'https://cdn.mp3quran.net/audio/muhammad-minshawi/r3/018.mp3',
        );
        // A whole surah resumes near 18:10, an estimate.
        expect(_audio.startAt, greaterThan(0));
        expect(_session.recitation.playingAyah, const AyahRef(18, 10));
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('playerStop')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('quranPlayer')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('quranPlay')));
        await tester.pumpAndSettle();
        final stops = _audio.stops;
        _router.pop();
        await tester.pumpAndSettle();
        expect(_session.recitation.isPlaying, isTrue);
        expect(_audio.stops, stops, reason: 'leaving the reader keeps playing');
        expect(find.byKey(const ValueKey('miniPlayer')), findsOneWidget);
      },
    );

    testWidgets(
      'J3 QRN-12 play al-Fatiha, switch to Hadith, keep playing, pause from the mini-player',
      (tester) async {
        // A phone: the mini-player sits above the bottom bar.
        await pumpApp(
          tester,
          location: '/quran/1/1',
          size: const Size(390, 844),
        );
        await tester.tap(find.byKey(const ValueKey('quranPlay')));
        await tester.pumpAndSettle();
        expect(_audio.last.path, endsWith('/001001.mp3'));
        _audio.finish();
        await tester.pumpAndSettle();
        expect(_audio.last.path, endsWith('/001002.mp3'));

        _router.pop();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('nav-3')));
        await tester.pumpAndSettle();
        expect(_path(), '/hadith');
        expect(_session.recitation.isPlaying, isTrue);
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('miniPlayerWhere')))
              .data,
          'سورهٔ فاتحه · آیهٔ ۲',
        );

        await tester.tap(find.byKey(const ValueKey('miniPlayerToggle')));
        await tester.pumpAndSettle();
        expect(_audio.paused, isTrue);
        expect(_session.recitation.state, PlayerState.paused);

        await tester.tap(find.byKey(const ValueKey('miniPlayerNext')));
        await tester.pumpAndSettle();
        expect(_audio.last.path, endsWith('/001003.mp3'));

        // Tapping it opens the reader at the recited ayah.
        await tester.tap(find.byKey(const ValueKey('miniPlayerWhere')));
        await tester.pumpAndSettle();
        expect(_path(), '/quran/1/3');
        expect(find.byKey(const ValueKey('quranPlayer')), findsOneWidget);

        _router.pop();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('miniPlayerClose')));
        await tester.pumpAndSettle();
        expect(_session.recitation.active, isFalse);
        expect(find.byKey(const ValueKey('miniPlayer')), findsNothing);
      },
    );
    testWidgets(
      'QRN-15 the more sheet downloads the surah, then plays it offline',
      (tester) async {
        await pumpApp(tester, location: '/quran/108/1');
        await tester.tap(find.byKey(const ValueKey('ayahPlay-108-2')));
        await tester.pumpAndSettle();
        expect(_audio.last.scheme, 'https');
        await tester.tap(find.byKey(const ValueKey('playerSettings')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('audioDownload')),
          200,
          scrollable: find.descendant(
            of: find.byKey(const ValueKey('recitationSheet')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('audioDownload')));
        for (
          var i = 0;
          i < 50 && _session.recitation.progressOf(108) != null;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('audioDelete')), findsOneWidget);
        expect(_session.recitation.isDownloaded(108), isTrue);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('playerNext')));
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(_audio.last.toString(), 'memory:audio.ayman_suwaid.108003');
      },
    );
  });
}

/// The recorded translation of 108:1, as the reader shows it.
String parseFixture(String key) =>
    parseQuranEncSura(quranEncFixture(key, 108), 108).first.text.trim();
