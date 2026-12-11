import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:prayer_app/app/app_router.dart';
import 'package:prayer_app/app/app_session.dart';
import 'package:prayer_app/core/azkar_controller.dart';
import 'package:prayer_app/core/bookmarks.dart';
import 'package:prayer_app/core/dhikr_model.dart';
import 'package:prayer_app/core/hadith/hadith.dart';
import 'package:prayer_app/data/audio_downloads.dart';
import 'package:prayer_app/data/blob/blob_store.dart';
import 'package:prayer_app/data/font_downloads.dart';
import 'package:prayer_app/data/hadith_repository.dart';
import 'package:prayer_app/data/islamic_data_repository.dart';
import 'package:prayer_app/data/kv_store.dart';
import 'package:prayer_app/ui/azkar/azkar_list_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio.dart';
import 'helpers/hadith_fakes.dart';
import 'helpers/quran_fakes.dart';

late GoRouter _router;
late AppSession _session;
late MemoryKeyValueStore _store;

String _path() => _router.state.uri.path;

/// Waits for [future], alternating real time (isolates, asset loads) with
/// frames.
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

/// Pumps until [finder] shows, letting real async work (isolates) finish.
Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 400 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(finder, findsWidgets);
}

Future<void> _pumpApp(
  WidgetTester tester, {
  String location = '/hadith',
  bool home = false,
  bool downloaded = false,
  bool evicted = false,
  bool settle = true,
  Size size = const Size(1280, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  // The bundle caches asset futures; one from an earlier test's zone never
  // completes in this one.
  rootBundle.clear();
  _store = MemoryKeyValueStore();
  final blobs = MemoryBlobStore();
  final hadithRepo = HadithRepository(
    store: () async => _store,
    blobs: Future.value(blobs),
    client: fakeHadithServer(),
  );
  if (downloaded) await _await(tester, hadithRepo.download());
  if (evicted) await blobs.delete(HadithRepository.blobKey('fadail'));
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
    store: _store,
    quranRepository: fakeQuranRepository(client: fakeQuranEnc()),
    hadithRepository: hadithRepo,
  );
  if (!home) addTearDown(_session.dispose);
  if (home) await _await(tester, _session.load());
  await _await(tester, _session.hadith.loadLight());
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
  if (home || !settle) {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  } else {
    await tester.pumpAndSettle();
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('HDT-07 the hadith feature is a deferred import', (_) async {
    final router = File('lib/app/app_router.dart').readAsStringSync();
    expect(
      router,
      contains("import '../features/hadith/hadith_feature.dart' deferred as"),
    );
    // Nothing else in the main bundle imports it directly.
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('app_router.dart')) continue;
      expect(
        f.readAsStringSync(),
        isNot(contains('hadith_feature.dart')),
        reason: f.path,
      );
    }
  });

  testWidgets('HDT-02 the tab lists the seven categories with starter counts '
      'and a category opens with sub-topic chips', (tester) async {
    await _pumpApp(tester);
    for (final c in HadithCategory.values) {
      expect(find.byKey(ValueKey('hadithCat-${c.name}')), findsOneWidget);
    }
    expect(find.textContaining('از ۷۲۰'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hadithCat-fiqh')));
    await _until(tester, find.byKey(const ValueKey('hadithSub-all')));
    expect(_path(), '/hadith/c/fiqh');
    final before = find.byType(Card).evaluate().length;
    expect(before, 0); // glass cards, not Material cards
    await tester.tap(find.byKey(const ValueKey('hadithSub-jumuah')));
    await tester.pumpAndSettle();
    final starterFriday = _session.hadith.starter.where(
      (h) => h.category == 'fiqh' && h.sub == 'jumuah',
    );
    for (final h in starterFriday) {
      expect(find.byKey(ValueKey('hadith-${h.id}')), findsOneWidget);
    }
  });

  testWidgets('HDT-02 search finds Persian and Arabic, folded', (tester) async {
    await _pumpApp(tester);
    final h = _session.hadith.starter.firstWhere((h) => h.arabic.length > 20);
    // An Arabic word with its harakat removed and ي written as ی.
    final word = h.arabic
        .replaceAll(RegExp('[ً-ْ]'), '')
        .split(' ')
        .firstWhere((w) => w.length >= 4);
    await tester.enterText(find.byKey(const ValueKey('hadithSearch')), word);
    await tester.pump(const Duration(milliseconds: 400));
    await _until(tester, find.byKey(ValueKey('hadith-${h.id}')));
    expect(find.byKey(const ValueKey('hadithSearchCount')), findsOneWidget);
  });

  testWidgets('HDT-05 the pack card downloads with progress, then the '
      'category shows every hadith', (tester) async {
    await _pumpApp(tester);
    expect(find.textContaining('دانلود همهٔ احادیث'), findsOneWidget);
    final progress = <double>[];
    var sawBar = false;
    void listen() {
      final p = _session.hadith.progress;
      if (p != null) progress.add(p);
    }

    _session.hadith.addListener(listen);
    await tester.tap(find.byKey(const ValueKey('hadithPackDownload')));
    await tester.pump();
    sawBar = find
        .byKey(const ValueKey('hadithPackProgress'))
        .evaluate()
        .isNotEmpty;
    await _until(tester, find.byKey(const ValueKey('hadithPackDelete')));
    _session.hadith.removeListener(listen);
    expect(sawBar || progress.length > 2, isTrue);
    expect(progress.first, 0);
    expect(progress.last, 1);
    expect(progress, orderedEquals([...progress]..sort()));
    expect(find.textContaining('۲۴۵۳'), findsOneWidget);
    expect(find.text('۷۲۰ حدیث'), findsOneWidget);
  });

  testWidgets('HDT-06 evicted files offer "download again", which restores '
      'them', (tester) async {
    await _pumpApp(tester, downloaded: true, evicted: true);
    expect(find.text('فایل‌های حدیث پاک شده‌اند'), findsOneWidget);
    expect(find.text('دانلود دوباره'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hadithPackDownload')));
    await _until(tester, find.byKey(const ValueKey('hadithPackDelete')));
  });

  testWidgets('HDT-03 the detail page shows the full hadith with collapsible '
      'explanation, grade, bookmark and copy', (tester) async {
    await _pumpApp(
      tester,
      location: '/hadith/10420',
      downloaded: true,
      settle: false,
    );
    await _until(tester, find.byKey(const ValueKey('hadithDetail-10420')));
    final h = (await _session.hadith.byId('10420'))!;
    expect(find.text(h.persian), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('hadithExplanation')),
      400,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('hadithDetail-10420')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text(h.grade), findsOneWidget);
    expect(find.text(h.explanation.split(RegExp(r"\n+")).first.trim()), findsNothing);
    await tester.tap(find.byKey(const ValueKey('hadithExplanation')));
    await tester.pumpAndSettle();
    expect(find.text(h.explanation.split(RegExp(r"\n+")).first.trim()), findsOneWidget);
    expect(find.byKey(const ValueKey('bookmark-hadith-10420')), findsOneWidget);
    expect(find.byKey(const ValueKey('hadithCopy')), findsOneWidget);
  });

  testWidgets('HDT-03 a hadith that is not stored explains how to get it', (
    tester,
  ) async {
    await _pumpApp(tester, location: '/hadith/10420');
    await _until(tester, find.byKey(const ValueKey('hadithMissing')));
  });

  testWidgets('HOME-03 the daily hadith opens /hadith/:id with its Arabic '
      'as a Hero', (tester) async {
    await _pumpApp(tester, location: '/', home: true);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('dailyHadith')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    final daily = _session.hadith.daily(DateTime.now())!;
    expect(find.byType(Hero), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('dailyHadith')));
    await _until(tester, find.byKey(ValueKey('hadithDetail-${daily.id}')));
    expect(_path(), '/hadith/${daily.id}');
    _session.dispose();
  });

  testWidgets('BMK-03 the toggle cross-fades with a scale', (tester) async {
    await _pumpApp(tester, location: '/hadith/${_firstStarterId()}');
    await _until(tester, find.byType(AnimatedSwitcher));
    final id = _firstStarterId();
    await tester.tap(find.byKey(ValueKey('bookmark-hadith-$id')));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(ScaleTransition), findsWidgets);
    await tester.pumpAndSettle();
    expect(_session.bookmarks.contains(BookmarkType.hadith, id), isTrue);
  });

  testWidgets('J4 bookmark an ayah, a dhikr and a hadith → all appear in '
      'Me → Bookmarks → remove one → undo', (tester) async {
    await _pumpApp(tester, location: '/quran/surah/1');
    await _await(tester, _session.quran.load());
    await tester.pumpAndSettle();

    // Ayah, from the reader's action sheet.
    await tester.longPress(find.byKey(const ValueKey('ayah-1-2')));
    await _until(tester, find.byKey(const ValueKey('ayahBookmark')));
    await tester.pumpAndSettle(); // the sheet finishes sliding in
    await tester.tap(find.byKey(const ValueKey('ayahBookmark')));
    await tester.pumpAndSettle();
    expect(_session.bookmarks.contains(BookmarkType.ayah, '1:2'), isTrue);

    // Dhikr, from its card.
    const dhikr = DhikrItem(
      id: 'm_test',
      category: 'morning',
      order: 1,
      count: 3,
      title: 'سبحان الله',
      arabic: 'سُبْحَانَ اللَّهِ',
      translationFa: '',
      translationKu: '',
      virtue: '',
      source: '',
    );
    final nav = Navigator.of(
      tester.element(find.byKey(const ValueKey('ayah-1-2'))),
      rootNavigator: true,
    );
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: AzkarListItemCard(
            dhikr: dhikr,
            index: 0,
            controller: AzkarController(
              morningList: const [dhikr],
              eveningList: const [],
            ),
            isDark: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bookmark-dhikr-m_test')));
    await tester.pumpAndSettle();
    nav.pop();
    await tester.pumpAndSettle();

    // Hadith, from its page.
    final id = _firstStarterId();
    _router.go('/hadith/$id');
    await _until(tester, find.byKey(ValueKey('bookmark-hadith-$id')));
    await tester.tap(find.byKey(ValueKey('bookmark-hadith-$id')));
    await tester.pumpAndSettle();

    // All three in Me → Bookmarks.
    _router.go('/me');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('meBookmarks')));
    await tester.pumpAndSettle();
    expect(_path(), '/me/bookmarks');
    for (final k in ['ayah:1:2', 'dhikr:m_test', 'hadith:$id']) {
      expect(find.byKey(ValueKey('bookmark-$k')), findsOneWidget, reason: k);
    }
    // Newest first.
    final order = [
      for (final k in ['hadith:$id', 'dhikr:m_test', 'ayah:1:2'])
        tester.getTopLeft(find.byKey(ValueKey('bookmark-$k'))).dy,
    ];
    expect(order, [...order]..sort());

    // Filter chips.
    await tester.tap(find.byKey(const ValueKey('bookmarkFilter-ayah')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('bookmark-hadith:$id')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('bookmarkFilter-all')));
    await tester.pumpAndSettle();

    // Remove with "…", then undo.
    await tester.tap(find.byKey(const ValueKey('bookmarkMenu-dhikr:m_test')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bookmarkRemove')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bookmark-dhikr:m_test')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('bookmarkUndo')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bookmark-dhikr:m_test')), findsOneWidget);

    // Swipe removes too.
    await tester.drag(
      find.byKey(const ValueKey('bookmark-ayah:1:2')),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bookmark-ayah:1:2')), findsNothing);
    expect(_session.bookmarks.items().length, 2);

    // Persisted.
    final reloaded = BookmarkStore(() async => _store);
    await _await(tester, reloaded.load());
    expect(reloaded.items().length, 2);
    await _settle(tester);
  });
}

String _firstStarterId() => _session.hadith.starter.first.id;
