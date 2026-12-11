import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:prayer_app/app/app_router.dart';
import 'package:prayer_app/app/app_session.dart';
import 'package:prayer_app/app/dhikr_audio.dart';
import 'package:prayer_app/app/dhikr_session.dart';
import 'package:prayer_app/core/app_settings.dart';
import 'package:prayer_app/core/azkar_controller.dart';
import 'package:prayer_app/core/dhikr/dhikr_library.dart';
import 'package:prayer_app/core/dhikr_model.dart';
import 'package:prayer_app/core/quran/quran_fonts.dart';
import 'package:prayer_app/data/audio_downloads.dart';
import 'package:prayer_app/data/blob/blob_store.dart';
import 'package:prayer_app/data/font_downloads.dart';
import 'package:prayer_app/data/hadith_repository.dart';
import 'package:prayer_app/data/islamic_data_repository.dart';
import 'package:prayer_app/data/kv_store.dart';
import 'package:prayer_app/features/dhikr/dhikr_tab.dart';
import 'package:prayer_app/features/dhikr/tasbih_page.dart';
import 'package:prayer_app/ui/azkar/widgets/dhikr_arabic_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio.dart';
import 'helpers/hadith_fakes.dart';
import 'helpers/quran_fakes.dart';

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

DhikrItem _item(
  String id,
  String category, {
  int count = 1,
  String ar = 'سبحان الله',
}) => DhikrItem(
  id: id,
  category: category,
  order: 1,
  count: count,
  title: 't',
  arabic: ar,
  translationFa: '',
  translationKu: '',
  virtue: '',
  source: '',
);

DhikrLibrary _library() => DhikrLibrary.parse(
  morning: const DhikrSet(id: 'morning', title: 'اذکار صبح', items: []),
  evening: const DhikrSet(id: 'evening', title: 'اذکار شام', items: []),
  hisn: _json('assets/dhikr/hisn.json'),
  groups: _json('assets/category_mapping.json'),
  tiles: _json('assets/alamal/dhikr_tiles.json'),
  tasbih: _json('assets/dhikr/tasbih.json'),
);

late GoRouter _router;
late AppSession _session;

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
  String location = '/dhikr',
  Size size = const Size(1280, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  rootBundle.clear();
  final store = MemoryKeyValueStore();
  _session = AppSession(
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

void main() {
  group('DHK-01 library', () {
    test('DHK-01 Hisn al-Muslim: 132 chapters, every dhikr has Persian', () {
      final hisn = _json('assets/dhikr/hisn.json');
      final chapters = (hisn['chapters'] as List).cast<Map<String, dynamic>>();
      expect(chapters, hasLength(132));
      for (final ch in chapters) {
        expect(ch['titleFa'], isNotEmpty, reason: 'chapter ${ch['id']}');
        for (final z in (ch['items'] as List).cast<Map<String, dynamic>>()) {
          expect(z['ar'], isNotEmpty, reason: 'dhikr ${z['id']}');
          expect(z['fa'], isNotEmpty, reason: 'dhikr ${z['id']}');
          expect(z['repeat'], greaterThan(0));
        }
      }
    });

    test('DHK-01 six groups cover Hisn chapters by 1-based id', () {
      final lib = _library();
      expect(lib.groups, hasLength(6));
      final inGroups = {for (final g in lib.groups) ...g.setIds};
      expect(inGroups.length, greaterThan(120));
      for (final id in inGroups) {
        expect(lib.sets[id]!.items, isNotEmpty);
      }
      // Chapter 1 is the waking-up chapter; mapping index 0 must point at it.
      expect(lib.sets[DhikrLibrary.hisnSetId(1)]!.items.first.id, 'h1');
    });

    test('DHK-01 16 situation tiles, each opening a non-empty set', () {
      final lib = _library();
      expect(lib.situations, hasLength(16));
      final ids = lib.situations.map((s) => s.id).toSet();
      expect(
        ids,
        containsAll(['morning', 'evening', 'rain', 'travel', 'sickness']),
      );
      for (final s in lib.situations) {
        if (s.id == 'morning' || s.id == 'evening') {
          expect(s.setId, s.id);
          continue;
        }
        final set = lib.sets[s.setId]!;
        expect(set.items, isNotEmpty, reason: s.id);
        expect(set.items.every((z) => z.category == s.setId), isTrue);
      }
    });

    test('DHK-01 tiles drop duplicate Arabic and keep Hisn ids', () {
      final lib = _library();
      final travel = lib.sets['tile-travel']!;
      final keys = travel.items
          .map((z) => DhikrLibrary.arabicKey(z.arabic))
          .toList();
      expect(keys.toSet().length, keys.length);
      // A Hisn dhikr keeps its id inside a tile, so its count is shared.
      final hisnTravel = lib.sets[DhikrLibrary.hisnSetId(96)]!.items;
      final shared = travel.items.where(
        (z) => hisnTravel.any((h) => h.id == z.id),
      );
      expect(shared, isNotEmpty);
    });

    test('DHK-01 arabicKey ignores harakat and letter variants', () {
      expect(
        DhikrLibrary.arabicKey('سُبْحَانَ اللَّهِ'),
        DhikrLibrary.arabicKey('سبحان الله'),
      );
      expect(DhikrLibrary.arabicKey('إلى'), DhikrLibrary.arabicKey('الي'));
    });

    test('DHK-03 Hisn items carry Persian, repeat and source', () {
      final lib = _library();
      final z = lib.sets[DhikrLibrary.hisnSetId(1)]!.items.first;
      expect(z.translationFa, isNotEmpty);
      expect(z.count, greaterThan(0));
      expect(z.source, startsWith('حصن المسلم'));
    });
  });

  group('DHK-02 progress', () {
    test('DHK-02 registered sets count and survive a save/restore today', () {
      var now = DateTime(2026, 12, 11, 9);
      AzkarController make() => AzkarController(
        morningList: const [],
        eveningList: const [],
        clock: () => now,
      );
      final a = make()
        ..registerSet('hisn-1', [_item('h1', 'hisn-1', count: 2)]);
      final z = a.itemsOf('hisn-1').single;
      a.incrementCount(z);
      a.incrementCount(z);
      expect(a.getProgressCounts('hisn-1'), (completed: 1, total: 1));

      final saved = jsonDecode(jsonEncode(a.toJson()));
      final b = make()
        ..registerSet('hisn-1', [_item('h1', 'hisn-1', count: 2)])
        ..restore(saved);
      expect(b.getCount('h1'), 2);
      expect(b.getProgressCounts('hisn-1').completed, 1);

      now = DateTime(2026, 12, 12, 9);
      final c = make()
        ..registerSet('hisn-1', [_item('h1', 'hisn-1', count: 2)])
        ..restore(saved);
      expect(c.getCount('h1'), 0, reason: 'yesterday is not restored');
      a.dispose();
      b.dispose();
      c.dispose();
    });

    test('DHK-02 a dhikr counted in a tile is counted in its Hisn chapter', () {
      final a = AzkarController(morningList: const [], eveningList: const []);
      final z = _item('h200', 'hisn-96');
      a.registerSet('hisn-96', [z]);
      a.registerSet('tile-travel', [_item('h200', 'tile-travel')]);
      a.incrementCount(a.itemsOf('tile-travel').single);
      expect(a.getProgressCounts('hisn-96').completed, 1);
      a.dispose();
    });
  });

  group('DHK-04 tasbih', () {
    test(
      'DHK-04 counts per phrase, rounds, target, and a new day starts at 0',
      () async {
        var now = DateTime(2026, 12, 11, 9);
        final store = MemoryKeyValueStore();
        final t = TasbihCounter(() async => store, clock: () => now);
        await t.load(['سبحان الله', 'الحمد لله']);
        expect(t.phrase, 'سبحان الله');
        expect(t.target, 33);
        var rounds = 0;
        for (var i = 0; i < 34; i++) {
          if (t.increment()) rounds++;
        }
        expect(t.count, 34);
        expect(rounds, 1);
        expect(t.rounds, 1);

        t.select('الحمد لله');
        expect(t.count, 0);
        t.increment();
        t.setTarget(99);
        await Future<void>.delayed(Duration.zero);

        final again = TasbihCounter(() async => store, clock: () => now);
        await again.load(['سبحان الله', 'الحمد لله']);
        expect(again.phrase, 'الحمد لله');
        expect(again.target, 99);
        expect(again.count, 1);
        expect(again.countOf('سبحان الله'), 34);

        now = DateTime(2026, 12, 12, 9);
        final tomorrow = TasbihCounter(() async => store, clock: () => now);
        await tomorrow.load(['سبحان الله']);
        expect(tomorrow.count, 0);
        expect(tomorrow.target, 99, reason: 'the target is a preference');
      },
    );

    test('DHK-04 presets each carry a virtue line and a hadith source', () {
      final lib = _library();
      expect(lib.tasbihPhrases.length, greaterThanOrEqualTo(10));
      expect(lib.tasbihPhrases.toSet(), hasLength(lib.tasbihPhrases.length));
      for (final p in lib.tasbihPhrases) {
        final v = lib.tasbihVirtues[p]!;
        expect(v.virtue, isNotEmpty, reason: p);
        expect(v.source, matches(RegExp('بخاری|مسلم|ترمذی')), reason: p);
      }
    });
  });

  group('DHK widgets', () {
    testWidgets(
      'DHK-01 tab shows daily, tasbih, 16 situations, 6 groups and the credit',
      (tester) async {
        await _pumpApp(tester);
        await _until(tester, find.byKey(const ValueKey('dhikrCredit')));
        expect(
          find.byKey(const ValueKey('dhikrDaily-morning')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('dhikrTasbihCard')), findsOneWidget);
        final lib = _session.dhikr.library!;
        for (final s in lib.situations) {
          await tester.scrollUntilVisible(
            find.byKey(ValueKey('dhikrSituation-${s.id}')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
        }
        for (final g in lib.groups) {
          await tester.scrollUntilVisible(
            find.byKey(ValueKey('dhikrGroup-${g.id}')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
        }
        expect(tester.takeException(), isNull);
        _session.dispose();
      },
    );

    testWidgets(
      'DHK-02 group → chapter opens the story counter over the shell',
      (tester) async {
        await _pumpApp(tester);
        await _until(tester, find.byKey(const ValueKey('dhikrCredit')));
        final g = _session.dhikr.library!.groups.first;
        _router.push('/dhikr/c/${g.id}');
        await _settle(tester);
        expect(find.byKey(ValueKey('dhikrGroupList-${g.id}')), findsOneWidget);
        await tester.tap(find.byKey(ValueKey('dhikrSet-${g.setIds.first}')));
        await _settle(tester);
        expect(_router.state.uri.path, '/dhikr/${g.setIds.first}');
        expect(
          find.byKey(ValueKey('dhikrSetView-${g.setIds.first}')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        _session.dispose();
      },
    );

    testWidgets('DHK-02 a situation opens on a phone without overflow', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        location: '/dhikr/tile-rain',
        size: const Size(375, 812),
      );
      await _until(
        tester,
        find.byKey(const ValueKey('dhikrSetView-tile-rain')),
      );
      expect(tester.takeException(), isNull);
      _session.dispose();
    });

    testWidgets('DHK-04 tap and space count; target chip changes the round', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        location: '/dhikr/tasbih',
        size: const Size(375, 812),
      );
      await _until(tester, find.byKey(const ValueKey('tasbihTap')));
      expect(find.byType(TasbihPage), findsOneWidget);
      final t = _session.dhikr.tasbih;
      final start = t.count;
      await tester.tap(find.byKey(const ValueKey('tasbihTap')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(t.count, start + 2);
      await tester.tap(find.byKey(const ValueKey('tasbihTarget-100')));
      await tester.pump();
      expect(t.target, 100);
      await tester.tap(find.byKey(const ValueKey('tasbihReset')));
      await _settle(tester);
      expect(t.count, 0);
      expect(tester.takeException(), isNull);
      _session.dispose();
    });
  });

  test('DHK-01 the tab is wired at /dhikr', () {
    expect(DhikrTab, isNotNull);
    final router = File('lib/app/app_router.dart').readAsStringSync();
    for (final p in ["'tasbih'", "'c/:group'", "':set'"]) {
      expect(router, contains(p));
    }
  });
  group('DHK-03/05/06 text, audio and Quran font', () {
    final hisn = _json('assets/dhikr/hisn.json');
    Map<String, dynamic> item(int id) => [
      for (final c in (hisn['chapters'] as List).cast<Map<String, dynamic>>())
        ...(c['items'] as List).cast<Map<String, dynamic>>(),
    ].firstWhere((z) => z['id'] == id);

    test('DHK-03 no (( )) quote marks are left in the Hisn Arabic', () {
      for (final c in (hisn['chapters'] as List).cast<Map>()) {
        for (final z in (c['items'] as List).cast<Map>()) {
          expect(z['ar'], isNot(contains('((')), reason: '${z['id']}');
          expect(z['ar'], isNot(contains('))')), reason: '${z['id']}');
        }
      }
    });

    test('DHK-03 the three Quls each get a paragraph, ayahs marked ۝', () {
      for (final id in [70, 76, 99]) {
        final ar = item(id)['ar'] as String;
        final surahs = ar
            .split('\n\n')
            .where((p) => p.startsWith('بسم الله الرحمن الرحيم ﴿'))
            .toList();
        expect(surahs, hasLength(3), reason: '$id');
        expect(ar, isNot(contains('*')));
        expect(ar, contains('۝'));
      }
      // The sleep dhikr's instructions stay apart from the surahs, and
      // the Persian no longer repeats the Quran Arabic.
      final sleep = item(99);
      expect((sleep['ar'] as String).split('\n\n').first, contains('يَجْمَعُ'));
      expect(sleep['fa'], isNot(contains('﴿')));
      expect((item(76)['fa'] as String).split('\n\n'), hasLength(3));
    });

    test(
      'DHK-01 night is witr only; sleep and waking are one tile after it',
      () {
        final lib = _library();
        final ids = lib.situations.map((x) => x.id).toList();
        expect(ids.indexOf('sleep'), ids.indexOf('night') + 1);
        final night = lib.sets['tile-night']!;
        final witr = {
          for (final c in [32, 33])
            ...lib.sets[DhikrLibrary.hisnSetId(c)]!.items.map((z) => z.id),
        };
        expect(night.items.map((z) => z.id).toSet(), witr);
        final sleepSet = lib.sets['tile-sleep']!.items;
        expect(sleepSet.map((z) => z.id).toSet().intersection(witr), isEmpty);
        // Same words count once, so compare by Arabic, not by id.
        final sleep = {
          for (final z in sleepSet) DhikrLibrary.arabicKey(z.arabic),
        };
        for (final c in [28, 1]) {
          for (final z in lib.sets[DhikrLibrary.hisnSetId(c)]!.items) {
            expect(sleep, contains(DhikrLibrary.arabicKey(z.arabic)));
          }
        }
        final titles = {for (final x in lib.situations) x.id: x.title};
        expect(titles['night'], 'نماز شب و وتر');
        expect(titles['sleep'], 'خواب و بیداری');
      },
    );

    test('DHK-03 the witr set joins Hisn chapters 32 and 33', () {
      final lib = _library();
      final witr = lib.sets['witr']!;
      expect(witr.items.map((z) => z.id), [
        for (final c in [32, 33])
          ...lib.sets[DhikrLibrary.hisnSetId(c)]!.items.map((z) => z.id),
      ]);
      expect(witr.items, hasLength(4));
    });

    test('DHK-05 recordings by Hisn id and by matching Arabic', () {
      final lib = _library();
      final sleep = lib.sets['hisn-28']!.items.first;
      expect(
        lib.audioFor(sleep).toString(),
        'https://www.hisnmuslim.com/audio/ar/99.mp3',
      );
      final full = _json('assets/azkar_full.json');
      DhikrItem daily(String part, String id) => DhikrItem.fromJson(
        (full[part] as List).cast<Map<String, dynamic>>().firstWhere(
          (z) => z['id'] == id,
        ),
      );
      // Ayat al-Kursi: Hisn opens with the isti'adha, the daily set doesn't.
      expect(lib.audioFor(daily('morning', 'm_ayat_kursi')), isNotNull);
      // The evening wording has no recording of its own.
      expect(lib.audioFor(daily('evening', 'e_amsayna_mulk')), isNull);
    });

    test('DHK-05 a saved copy plays first; a played one is saved', () async {
      final engine = FakeAudioEngine();
      final blobs = MemoryBlobStore();
      var save = true;
      var fetched = 0;
      final audio = DhikrAudio(
        engine: () => engine,
        blobs: () async => blobs,
        saveAfterPlay: () => save,
        client: MockClient((_) async {
          fetched++;
          return http.Response.bytes(const [7], 200);
        }),
      );
      final url = DhikrLibrary.audioUrl(99);
      await audio.play(url);
      expect(engine.last, url);
      expect(audio.isPlaying(url), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(fetched, 1);
      expect(await blobs.readBytes(DhikrAudio.key(url)), [7]);

      await audio.play(url);
      expect(engine.last, isNot(url), reason: 'the saved copy plays');
      expect(fetched, 1);

      engine.finish();
      expect(audio.current, isNull);

      save = false;
      final other = DhikrLibrary.audioUrl(100);
      await audio.play(other);
      await Future<void>.delayed(Duration.zero);
      expect(fetched, 1, reason: 'saving is off');
      await audio.toggle(other);
      expect(audio.current, isNull);
      audio.dispose();
    });

    test('DHK-05 the save setting is on by default and kept', () {
      expect(AppSettings.defaults.saveDhikrAudio, isTrue);
      final off = AppSettings.defaults.copyWith(saveDhikrAudio: false);
      expect(AppSettings.fromJson(off.toJson()).saveDhikrAudio, isFalse);
      expect(AppSettings.fromJson(const {}).saveDhikrAudio, isTrue);
    });

    test('DHK-06 Quran runs are cut out of a dhikr', () {
      expect(DhikrArabicText.segments('أعوذ بالله ﴿اللَّهُ لا إله﴾. ثم'), [
        ('أعوذ بالله ', false),
        ('﴿اللَّهُ لا إله﴾', true),
        ('. ثم', false),
      ]);
      expect(DhikrArabicText.segments('سبحان الله'), [('سبحان الله', false)]);
      final full = _json('assets/azkar_full.json');
      for (final part in ['morning', 'evening']) {
        expect((full[part] as List).first['arabic'], startsWith('﴿'));
      }
    });

    testWidgets('DHK-06 the story view sets Quran Arabic in the Quran script', (
      tester,
    ) async {
      await _pumpApp(tester, location: '/dhikr/hisn-28');
      await _until(tester, find.byKey(const ValueKey('dhikrSetView-hisn-28')));
      await _settle(tester);
      final rich = tester.widget<SelectableText>(
        find.descendant(
          of: find.byType(DhikrArabicText),
          matching: find.byType(SelectableText),
        ),
      );
      final spans = rich.textSpan!.children!.cast<TextSpan>();
      final quran = spans.where((t) => t.text!.startsWith('﴿'));
      expect(quran, hasLength(3));
      expect(quran.first.style!.fontFamily, QuranFont.standard.family);
      expect(spans.first.style, isNull);
      expect(find.byKey(const ValueKey('dhikrAudio-h99')), findsOneWidget);
      expect(tester.takeException(), isNull);
      _session.dispose();
    });

    testWidgets('DHK-03 the copy action puts the dhikr on the clipboard', (
      tester,
    ) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await _pumpApp(tester, location: '/dhikr/hisn-28');
      await _until(tester, find.byKey(const ValueKey('dhikrSetView-hisn-28')));
      await _settle(tester);
      final copy = find.byKey(const ValueKey('dhikrCopy-h99'));
      expect(copy, findsOneWidget);
      await tester.tap(copy);
      await tester.pump();
      final item = _session.dhikr.library!.sets['hisn-28']!.items.firstWhere(
        (d) => d.id == 'h99',
      );
      expect(copied, startsWith(item.arabic));
      expect(copied, contains(item.translationFa));
      expect(copied, contains(item.source));
      expect(find.text('کپی شد'), findsOneWidget);
      _session.dispose();
    });
  });
}
