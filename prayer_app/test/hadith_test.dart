import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:prayer_app/app/hadith_session.dart';
import 'package:prayer_app/core/bookmarks.dart';
import 'package:prayer_app/core/hadith/hadith.dart';
import 'package:prayer_app/core/hadith/hadith_search.dart';
import 'package:prayer_app/data/blob/blob_store.dart';
import 'package:prayer_app/data/hadith_repository.dart';
import 'package:prayer_app/data/kv_store.dart';

import 'helpers/hadith_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Hadith data', () {
    test('HDT-01 the starter set is bundled, small, sahih and covers every '
        'category', () async {
      final repo = HadithRepository(
        store: () async => MemoryKeyValueStore(),
        bundle: rootBundle,
        client: fakeHadithServer(),
      );
      final starter = await repo.starter();
      expect(starter.length, inInclusiveRange(50, 70));
      expect(starter.every((h) => h.grade.startsWith('صحیح')), isTrue);
      expect(
        starter.map((h) => h.category).toSet(),
        HadithCategory.values.map((c) => c.name).toSet(),
      );
      expect(starter.map((h) => h.id).toSet().length, starter.length);
    });

    test('HDT-04 the daily hadith is fixed per Hijri day and prefers the '
        "day's topic", () async {
      final repo = HadithRepository(
        store: () async => MemoryKeyValueStore(),
        bundle: rootBundle,
      );
      final pool = await repo.starter();
      final friday = DateTime(2026, 12, 11); // a Friday
      final a = dailyHadith(pool, friday);
      final b = dailyHadith([...pool.reversed], friday);
      expect(a!.id, b!.id, reason: 'order of the pool must not matter');
      expect(hadithTopicFor(friday), 'jumuah');
      expect(a.sub, 'jumuah');
      // Ordinary days rotate.
      final week = {
        for (var d = 0; d < 7; d++)
          dailyHadith(pool, DateTime(2026, 11, 2 + d))!.id,
      };
      expect(week.length, greaterThan(3));
    });

    test('HDT-02 search folds Arabic/Persian letters, harakat and ZWNJ', () {
      final ix = HadithIndex()
        ..addSlice(const [
          Hadith(
            id: '1',
            category: 'fiqh',
            title: 'نمازِ جمعه',
            arabic: 'إِنَّمَا الأَعْمَالُ بِالنِّيَّاتِ',
            persian: 'همانا کارها به نیت‌هاست',
          ),
          Hadith(
            id: '2',
            category: 'fiqh',
            title: 'روزه',
            arabic: 'الصِّيَامُ جُنَّةٌ',
            persian: 'روزه سپر است',
          ),
        ]);
      expect(ix.search('الاعمال').hits.single.id, '1'); // no harakat, alef
      expect(ix.search('نيتهاست').hits, isEmpty); // whole words…
      expect(ix.search('نیت').hits.single.id, '1'); // …ZWNJ splits words
      expect(ix.search('جمعة').hits.single.id, '1'); // ة ↔ ه
      expect(ix.search('كارها').hits.single.id, '1'); // ك ↔ ک
      expect(ix.search('الصيام').hits.single.id, '2'); // ي ↔ ی
      expect(ix.search('سپ').hits.single.id, '2'); // last word is a prefix
      expect(ix.search('روزه سپر').hits.single.id, '2'); // AND
      expect(ix.search('روزه نیت').hits, isEmpty);
    });

    test('HDT-02 the full corpus answers in under 100 ms once indexed', () {
      final ix = HadithIndex();
      for (final f in Directory('web/packs/hadith').listSync()) {
        if (!f.path.endsWith('.gz')) continue;
        final j =
            jsonDecode(utf8.decode(gzip.decode(File(f.path).readAsBytesSync())))
                as Map;
        final items = [
          for (final m in j['items'] as List)
            Hadith.fromJson(m as Map<String, dynamic>),
        ];
        for (var i = 0; i < items.length; i += HadithIndex.sliceSize) {
          ix.addSlice(items.skip(i).take(HadithIndex.sliceSize));
        }
      }
      expect(ix.length, 2453);
      final sw = Stopwatch()..start();
      final r = ix.search('نماز');
      sw.stop();
      expect(r.total, greaterThan(50));
      expect(sw.elapsedMilliseconds, lessThan(100));
    });
  });

  group('Hadith pack', () {
    late MemoryBlobStore blobs;
    late MemoryKeyValueStore store;
    late List<Uri> requests;

    HadithRepository repo() => HadithRepository(
      store: () async => store,
      bundle: rootBundle,
      blobs: Future.value(blobs),
      client: fakeHadithServer(requests: requests),
    );

    setUp(() {
      blobs = MemoryBlobStore();
      store = MemoryKeyValueStore();
      requests = [];
    });

    test('HDT-06 nothing is parsed until a category is opened', () async {
      final r = repo();
      expect(await r.state(), HadithPackState.none);
      expect(await r.category('fiqh'), isNull);
      expect(requests, isEmpty);
    });

    test('HDT-05 downloads every file with progress and a checksum, then '
        'only changed files', () async {
      final r = repo();
      final seen = <(int, int)>[];
      await r.download(onProgress: (n, t) => seen.add((n, t)));
      expect(await r.state(), HadithPackState.complete);
      expect(seen.last.$1, seen.last.$2);
      expect(seen.first.$2, greaterThan(1800 * 1024));
      final fiqh = await r.category('fiqh');
      expect(fiqh!.length, 720);
      expect(fiqh.any((h) => h.explanation.isNotEmpty), isTrue);

      // Second run: nothing changed, only the manifest is fetched.
      requests.clear();
      await r.download();
      expect(requests.map((u) => u.pathSegments.last), ['manifest.json']);

      // A changed file is fetched again on its own.
      final m =
          (await store.getJson(HadithRepository.markerKey)).valueOrNull as Map;
      (m['dawah'] as Map)['sha256'] = 'old';
      await store.setJson(HadithRepository.markerKey, m);
      requests.clear();
      await r.download();
      expect(requests.map((u) => u.pathSegments.last), [
        'manifest.json',
        'dawah.json.gz',
      ]);
    });

    test(
      'HDT-05 a cancelled download keeps finished files and resumes',
      () async {
        final r = repo();
        final cancel = HadithCancelToken();
        // The first two files in manifest order (quran, hadith).
        final firstTwo = await packBytes(2);
        await expectLater(
          r.download(
            cancel: cancel,
            onProgress: (n, t) {
              if (n >= firstTwo) cancel.cancel();
            },
          ),
          throwsA(isA<HadithDownloadCancelled>()),
        );
        expect(await r.state(), HadithPackState.partial);
        final before = (await r.installed()).length;
        requests.clear();
        await r.download();
        expect(await r.state(), HadithPackState.complete);
        expect(
          requests.where((u) => u.path.endsWith('.gz')).length,
          HadithCategory.values.length - before,
        );
      },
    );

    test('HDT-05 a corrupt file is rejected by its checksum', () async {
      final r = HadithRepository(
        store: () async => store,
        bundle: rootBundle,
        blobs: Future.value(blobs),
        client: fakeHadithServer(corrupt: 'quran.json.gz'),
      );
      await expectLater(r.download(), throwsA(isA<http.ClientException>()));
      expect(await r.installed(), isEmpty);
    });

    test('HDT-06 evicted files show "download again", not an error', () async {
      final r = repo();
      await r.download();
      await blobs.delete(HadithRepository.blobKey('fadail'));
      expect(await r.state(), HadithPackState.evicted);
      expect(await r.downloadedAt(), isNotNull);
    });

    test('HDT-06 the session builds the index in slices', () async {
      final s = HadithSession(repo());
      await s.repository.download();
      final steps = <int>[];
      s.addListener(() {
        final i = s.indexing;
        if (i != null) steps.add(i.done);
      });
      final ix = await s.index();
      expect(ix.length, 2453);
      expect(steps.length, greaterThan(10));
      expect(
        steps.skip(1).every((d) => d % HadithIndex.sliceSize == 0 || d >= 2453),
        isTrue,
      );
      expect((await s.byId('10420'))!.category, 'dawah');
      s.dispose();
    });
  });

  group('Bookmarks', () {
    test('BMK-01 one store for every type, newest first, persisted', () async {
      final kv = MemoryKeyValueStore();
      var t = DateTime(2026, 1, 1);
      DateTime now() => t = t.add(const Duration(minutes: 1));
      final a = BookmarkStore(() async => kv, now: now);
      await a.add(BookmarkType.ayah, '2:255', label: 'آیة الکرسی');
      await a.add(BookmarkType.dhikr, 'm1', label: 'ذکر');
      await a.add(BookmarkType.hadith, '10420', label: 'حدیث');
      await a.add(BookmarkType.moment, 'friday', label: 'جمعه');
      await a.add(BookmarkType.ayah, '2:255', label: 'تکراری');
      expect(a.items().map((b) => b.type), [
        BookmarkType.moment,
        BookmarkType.hadith,
        BookmarkType.dhikr,
        BookmarkType.ayah,
      ]);
      expect(a.items(BookmarkType.ayah).single.label, 'آیة الکرسی');

      final b = BookmarkStore(() async => kv);
      await b.load();
      expect(b.items().length, 4);
      expect(b.contains(BookmarkType.hadith, '10420'), isTrue);

      final removed = await b.remove(BookmarkType.dhikr, 'm1');
      expect(b.items().length, 3);
      await b.restore(removed!);
      expect(b.items()[2].id, 'm1', reason: 'undo keeps the original date');
      expect(await b.toggle(BookmarkType.dhikr, 'm1', label: ''), isFalse);
    });

    test('BMK-01 unreadable entries are skipped, not fatal', () async {
      final kv = MemoryKeyValueStore();
      await kv.setJson(BookmarkStore.storageKey, [
        {'type': 'nope', 'id': 'x', 'createdAt': '2026-01-01'},
        {
          'type': 'ayah',
          'id': '1:1',
          'createdAt': '2026-01-01T00:00:00Z',
          'label': 'فاتحه',
        },
        42,
      ]);
      final s = BookmarkStore(() async => kv);
      await s.load();
      expect(s.items().single.id, '1:1');
    });
  });
}
