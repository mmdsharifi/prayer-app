// Spec 000 §5.2–5.3: Quran data (QDATA-*), index search (QRN-01) and the
// reading position (QRN-04).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/app/quran_session.dart';
import 'package:prayer_app/core/quran/quran.dart';
import 'package:prayer_app/core/quran/quran_search.dart';
import 'package:prayer_app/data/blob/blob_store.dart';
import 'package:prayer_app/data/kv_store.dart';
import 'package:prayer_app/data/quran_repository.dart';

import 'helpers/quran_fakes.dart';

final _xmlTanzil = File('tool/sources/tanzil/quran-uthmani.xml');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMeta meta;
  late QuranText text;
  setUpAll(() async {
    final repo = fakeQuranRepository();
    meta = (await repo.meta()).valueOrNull!;
    text = (await repo.text()).valueOrNull!;
  });

  group('QDATA-02 the Arabic text and metadata are bundled', () {
    test('QDATA-02 114 surahs, 6,236 ayahs, 604 pages, 30 juz', () {
      expect(meta.surahs, hasLength(114));
      expect(meta.ayahTotal, 6236);
      expect(text.surahs.fold<int>(0, (a, s) => a + s.length), 6236);
      expect(meta.pageStarts, hasLength(604));
      expect(meta.juzStarts, hasLength(30));
      expect(meta.sajdas, hasLength(15));
      for (final s in meta.surahs) {
        expect(text.surahs[s.number - 1], hasLength(s.ayahCount));
      }
    });

    test('QDATA-02 bismillah: ayah 1 of al-Fatiha, none for at-Tawba', () {
      expect(text.ayah(const AyahRef(1, 1)), startsWith('بِسْمِ'));
      expect(text.bismillah[0], isNull);
      expect(text.bismillah[8], isNull);
      expect(text.bismillah.where((b) => b != null), hasLength(112));
      // Surahs 95 and 97 keep Tanzil's own (shadda) form.
      expect(text.bismillah[94], isNot(text.bismillah[1]));
    });

    test('QDATA-02 the Tanzil copyright block is kept', () {
      expect(text.copyright, contains('PLEASE DO NOT REMOVE OR CHANGE'));
      expect(text.copyright, contains('tanzil.net'));
    });

    test(
      'QDATA-02 the text is unmodified from the Tanzil source',
      () {
        final xml = _xmlTanzil.readAsStringSync();
        final ayahs = RegExp(
          r'<aya index="\d+" text="([^"]*)"',
        ).allMatches(xml).map((m) => m.group(1)!).toList();
        expect(ayahs, [for (final s in text.surahs) ...s]);
      },
      skip: _xmlTanzil.existsSync() ? false : 'Tanzil source not downloaded',
    );

    test('QDATA-02 page and juz lookups', () {
      expect(meta.pageOf(const AyahRef(1, 1)), 1);
      expect(meta.pageOf(const AyahRef(2, 1)), 2);
      expect(meta.pageOf(const AyahRef(114, 6)), 604);
      expect(meta.juzOf(const AyahRef(2, 141)), 1);
      expect(meta.juzOf(const AyahRef(2, 142)), 2);
      expect(meta.juzOf(const AyahRef(78, 1)), 30);
    });
  });

  group('QDATA-04 QuranEnc contract', () {
    test('QDATA-04 a recorded translation and tafsir parse', () {
      for (final key in ['persian_ih', 'persian_mokhtasar']) {
        final ayahs = parseQuranEncSura(quranEncFixture(key, 108), 108);
        expect(ayahs, hasLength(3), reason: key);
        expect(ayahs.map((a) => a.aya), [1, 2, 3]);
        expect(ayahs.every((a) => a.text.isNotEmpty), isTrue);
      }
    });

    test('QDATA-04 a missing field fails loudly', () {
      final bad = jsonEncode({
        'result': [
          {'sura': '108', 'aya': '1'},
        ],
      });
      expect(() => parseQuranEncSura(bad, 108), throwsFormatException);
      expect(() => parseQuranEncSura('{}', 108), throwsFormatException);
      expect(
        () => parseQuranEncSura(quranEncFixture('persian_ih', 108), 107),
        throwsFormatException,
        reason: 'the wrong surah is rejected',
      );
    });
  });

  group('QDATA-05 packs download on demand', () {
    test(
      'QDATA-01 every request goes to QuranEnc through the repository',
      () async {
        final requests = <Uri>[];
        final repo = fakeQuranRepository(
          client: fakeQuranEnc(requests: requests),
        );
        final progress = <double>[];
        final r = await repo.download('persian_ih', onProgress: progress.add);
        expect(r.isOk, isTrue);
        expect(
          requests.where((u) => u.path.contains('/sura/')),
          hasLength(114),
        );
        expect(requests.every((u) => u.host == 'quranenc.com'), isTrue);
        expect(progress.last, 1.0);
      },
    );

    test(
      'QDATA-05 a downloaded pack is stored and read back unmodified',
      () async {
        final blobs = MemoryBlobStore();
        final repo = fakeQuranRepository(blobs: blobs);
        await repo.download('persian_ih');
        // A fresh repository over the same store, with no network.
        final offline = fakeQuranRepository(
          client: fakeQuranEnc(failSurah: 1),
          blobs: blobs,
        );
        expect(await offline.installed(), {'persian_ih'});
        final pack = (await offline.pack('persian_ih')).valueOrNull!;
        expect(pack.version, '1.1.3');
        expect(pack.texts, hasLength(114));
        expect(pack.texts.fold<int>(0, (a, s) => a + s.length), 6236);
        final recorded = parseQuranEncSura(
          quranEncFixture('persian_ih', 108),
          108,
        );
        expect(pack.text(const AyahRef(108, 1)), recorded.first.text);
      },
    );

    test('QDATA-05 nothing is stored unless every surah arrived', () async {
      final blobs = MemoryBlobStore();
      final repo = fakeQuranRepository(
        client: fakeQuranEnc(failSurah: 60),
        blobs: blobs,
      );
      final r = await repo.download('persian_mokhtasar');
      expect(r.isOk, isFalse);
      expect(await repo.installed(), isEmpty);
    });

    test(
      'QDATA-05 a download can be cancelled; delete removes a pack',
      () async {
        final repo = fakeQuranRepository();
        var calls = 0;
        final r = await repo.download(
          'persian_ih',
          isCancelled: () => ++calls > 5,
        );
        expect(r.isOk, isFalse);
        expect(await repo.installed(), isEmpty);
        await repo.download('persian_ih');
        await repo.delete('persian_ih');
        expect(await repo.installed(), isEmpty);
      },
    );

    test(
      'QDATA-05 the first pack of a kind becomes the selected one',
      () async {
        final store = MemoryKeyValueStore();
        final q = QuranSession(
          repository: fakeQuranRepository(),
          store: () async => store,
        );
        await q.load();
        expect(q.translation, isNull);
        await q.download('persian_ih');
        expect(q.prefs.translation, 'persian_ih');
        expect(q.translation?.text(const AyahRef(1, 1)), 'persian_ih 1:1');
        await q.download('persian_mokhtasar');
        expect(q.prefs.tafsir, 'persian_mokhtasar');
        expect(q.prefs.showTafsir, isTrue);
        await q.delete('persian_ih');
        expect(q.prefs.translation, isNull);
        expect(q.translation, isNull);
      },
    );
  });

  group('QDATA-06 the pack catalog', () {
    test('QDATA-06 every pack is credited, sized and from QuranEnc', () async {
      final packs = (await fakeQuranRepository().catalog()).valueOrNull!;
      expect(packs.map((p) => p.key).toSet(), hasLength(packs.length));
      for (final p in packs) {
        expect(p.title, isNotEmpty);
        expect(p.by, isNotEmpty, reason: '${p.key} credits its publisher');
        expect(p.approxMb, greaterThan(0));
        expect(p.sourceUrl, startsWith('https://quranenc.com/'));
        expect(RegExp(r'^[a-z_]+$').hasMatch(p.key), isTrue);
      }
      bool has(PackKind k, String lang) =>
          packs.any((p) => p.kind == k && p.lang == lang);
      expect(has(PackKind.translation, 'fa'), isTrue);
      expect(has(PackKind.tafsir, 'fa'), isTrue);
      expect(has(PackKind.tafsir, 'ckb'), isTrue);
    });
  });

  group('QRN-01 surah search', () {
    List<int> find(String q) => [for (final s in meta.search(q)) s.number];

    test('QRN-01 by Persian or Arabic name, ignoring letter variants', () {
      expect(find('بقره'), [2]);
      expect(find('البقرة'), [2]);
      expect(find('يس'), contains(36));
      expect(find('كهف'), [18]);
      expect(find('آل عمران'), [3]);
      expect(find('kahf'), [18]);
    });

    test('QRN-01 by number, the exact one first', () {
      expect(find('۲').first, 2);
      expect(find('114'), [114]);
      expect(find(''), hasLength(114));
    });
  });

  group('QRN-01 one search for surah, juz, page, address and words', () {
    late QuranSearch search;
    setUpAll(() async {
      final q = QuranSession(
        repository: fakeQuranRepository(),
        store: () async => MemoryKeyValueStore(),
      );
      await q.load();
      await q.download('persian_ih');
      search = QuranSearch(meta, text: text, translation: q.translation);
    });

    test('QRN-01 an ayah address, a juz and a page', () {
      expect(search.search('2:255').ayah, const AyahRef(2, 255));
      expect(search.search('۱۸:۱۰').ayah, const AyahRef(18, 10));
      expect(search.search('2:287').isEmpty, isTrue);
      expect(search.search('جزء ۳').juz, [3]);
      expect(search.search('جزء ۳۱').isEmpty, isTrue);
      expect(search.search('صفحه 604').pages, [604]);
      expect(search.search('ص ۲۵').pages, [25]);
    });

    test('QRN-01 a bare number lists the surah, juz and page', () {
      final r = search.search('30');
      expect(r.surahs.first.number, 30);
      expect(r.juz, [30]);
      expect(r.pages, [30]);
      final big = search.search('200');
      expect(big.juz, isEmpty);
      expect(big.pages, [200]);
    });

    test('QRN-01 words in the Arabic, without harakat or variants', () {
      final r = search.search('قل هو الله احد');
      expect(r.ayahs.map((h) => h.ref), [const AyahRef(112, 1)]);
      expect(r.ayahs.single.inTranslation, isFalse);
      final rahman = search.search('الرحمن الرحيم');
      final refs = rahman.ayahs.map((h) => h.ref);
      expect(refs, containsAll([const AyahRef(1, 1), const AyahRef(27, 30)]));
      expect(search.search('سوره کهف').surahs.map((s) => s.number), [18]);
    });

    test('QRN-01 words in the translation', () {
      final r = search.search('persian_ih 2:286');
      expect(r.ayahs.single.ref, const AyahRef(2, 286));
      expect(r.ayahs.single.inTranslation, isTrue);
    });

    test(
      'QRN-01 at most 50 ayah hits, with the total; no one-letter search',
      () {
        final r = search.search('الله');
        expect(r.ayahs, hasLength(QuranSearch.limit));
        expect(r.ayahTotal, greaterThan(1000));
        expect(search.search('ا').ayahTotal, 0);
      },
    );
  });

  group('HOME-02 the Home ayahs carry their address', () {
    test('HOME-02 every Home verse has a valid ref matching its label', () {
      final juz =
          jsonDecode(File('assets/quran_juz.json').readAsStringSync())
              as Map<String, dynamic>;
      var n = 0;
      for (final j in juz['juz_list'] as List) {
        for (final v in j['verses'] as List) {
          final ref = AyahRef.fromJson(v['ref']);
          expect(meta.isValid(ref), isTrue, reason: v['surah']);
          expect(
            meta.parseLabel(v['surah'] as String),
            ref,
            reason: v['surah'],
          );
          n++;
        }
      }
      expect(n, 40);
    });
  });

  group('QRN-04 reading position and preferences', () {
    test('QRN-04 position and Aa choices survive a restart', () async {
      final store = MemoryKeyValueStore();
      final blobs = MemoryBlobStore();
      final first = QuranSession(
        repository: fakeQuranRepository(blobs: blobs),
        store: () async => store,
      );
      await first.load();
      await first.savePosition(const AyahRef(18, 10));
      await first.setPrefs(first.prefs.copyWith(sizeStep: 3));

      final again = QuranSession(
        repository: fakeQuranRepository(blobs: blobs),
        store: () async => store,
      );
      await again.loadLight();
      expect(again.position, const AyahRef(18, 10));
      expect(again.prefs.scale, 1.4);
      expect(again.text, isNull, reason: 'Home loads no text');
    });
  });
}
