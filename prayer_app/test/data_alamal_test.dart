// Spec 000 §2.3 — data extracted from the Alamal HTML (DATA-01 … DATA-05).
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _asset(String name) =>
    jsonDecode(File('assets/alamal/$name').readAsStringSync())
        as Map<String, dynamic>;

List<Map<String, dynamic>> _list(Map<String, dynamic> m, String key) =>
    (m[key] as List).cast<Map<String, dynamic>>();

final _arabicLetter = RegExp(r'[ء-ي]');

Map<String, dynamic> get _manifest =>
    jsonDecode(File('web/packs/hadith/manifest.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test(
    'DATA-01 extraction is reproducible and writes only its own folders',
    () {
      final script = File('tool/extract_alamal.py').readAsStringSync();
      // Every output path is built from one of the two declared roots.
      final roots = RegExp(
        r"os\.path\.join\((\w+)",
      ).allMatches(script).map((m) => m[1]).toSet();
      expect(roots, {'ROOT', 'ASSETS', 'PACKS'});
      expect(
        script,
        contains("ASSETS = os.path.join(ROOT, 'assets', 'alamal')"),
      );
      expect(
        script,
        contains("PACKS = os.path.join(ROOT, 'web', 'packs', 'hadith')"),
      );
      // gzip headers carry no timestamp, so re-running gives identical bytes.
      for (final f in _list(_manifest, 'files')) {
        final bytes = File('web/packs/hadith/${f['file']}').readAsBytesSync();
        expect(bytes.sublist(4, 8), [0, 0, 0, 0], reason: '${f['file']} mtime');
      }
      for (final name in [
        'deeds',
        'reciters',
        'asma',
        'kabaer',
        'dhikr_categories',
        'hadith_starter',
      ]) {
        expect(_asset('$name.json')['version'], 1, reason: name);
      }
    },
  );

  test('DATA-02 deeds: 20 good deeds and 15 sins with every field', () {
    final deeds = _asset('deeds.json');
    final good = _list(deeds, 'good');
    final sins = _list(deeds, 'sins');
    expect(good, hasLength(20));
    expect(sins, hasLength(15));
    expect(sins.where((s) => s['extra'] == true), hasLength(8));
    for (final d in [...good, ...sins]) {
      for (final k in ['id', 'title', 'arabic', 'fa', 'ref']) {
        expect(
          d[k],
          isA<String>().having((s) => s.isNotEmpty, 'non-empty', isTrue),
          reason: '${d['id']}.$k',
        );
      }
      expect(d['points'], isA<int>());
      expect(d['arabic'], matches(_arabicLetter));
    }
    expect(good.every((d) => (d['points'] as int) > 0), isTrue);
    for (final s in sins) {
      expect(s['points'] as int, lessThan(0), reason: s['id']);
      expect(s['harm'], isNotEmpty, reason: s['id']);
    }
    final ids = [...good, ...sins].map((d) => d['id']).toList();
    expect(ids.toSet(), hasLength(ids.length), reason: 'unique ids');
  });

  test(
    'DATA-03 reciters: 5 with an everyayah folder and an https surah server',
    () {
      final reciters = _list(_asset('reciters.json'), 'reciters');
      expect(reciters.map((r) => r['key']), [
        'ayman_suwaid',
        'yasser_dossary',
        'alafasy',
        'al_ghamdi',
        'abu_bakr_shatri',
      ]);
      for (final r in reciters) {
        expect(r['name'], isNotEmpty);
        expect(r['ayahFolder'], matches(RegExp(r'^[\w-]+$')));
        expect(Uri.parse(r['surahServer'] as String).scheme, 'https');
      }
    },
  );

  test('DATA-04 the 99 Names and the major sins', () {
    final names = _list(_asset('asma.json'), 'names');
    expect(names, hasLength(99));
    for (final n in names) {
      expect(n['arabic'], matches(_arabicLetter));
      expect(n['name'], isNotEmpty);
      expect(n['meaning'], isNotEmpty);
    }
    final kabaer = _list(_asset('kabaer.json'), 'items');
    expect(kabaer, hasLength(25));
    for (final k in kabaer) {
      expect(k['arabic'], matches(_arabicLetter));
      expect(k['ref'], isNotEmpty);
      expect(
        k['title'],
        isNot(matches(RegExp(r'^[0-9۰-۹]'))),
        reason: 'numbering stripped',
      );
    }
  });

  group('DATA-05 hadith packs', () {
    test('DATA-05 manifest matches the files and adds up to 2,453', () {
      final m = _manifest;
      final files = _list(m, 'files');
      expect(files.map((f) => f['category']), [
        'quran',
        'hadith',
        'aqidah',
        'fiqh',
        'dawah',
        'sirah',
        'fadail',
      ]);
      expect(m['total'], 2453);
      expect(files.fold<int>(0, (a, f) => a + (f['count'] as int)), 2453);

      final ids = <String>{};
      for (final f in files) {
        final bytes = File('web/packs/hadith/${f['file']}').readAsBytesSync();
        expect(bytes.length, f['bytes'], reason: f['file']);
        expect(
          sha256.convert(bytes).toString(),
          f['sha256'],
          reason: f['file'],
        );
        final pack =
            jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
        final items = _list(pack, 'items');
        expect(pack['category'], f['category']);
        expect(items, hasLength(f['count'] as int));
        for (final h in items) {
          expect(h['cat'], f['category']);
          expect(
            ids.add(h['id'] as String),
            isTrue,
            reason: 'duplicate id ${h['id']}',
          );
          expect(
            (h['ar'] as String).isNotEmpty || (h['fa'] as String).isNotEmpty,
            isTrue,
          );
        }
      }
      expect(ids.where((i) => i.startsWith('l')), hasLength(178));
    });

    test('DATA-05 no hadith pack ships in the app bundle or the precache', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final assets = RegExp(
        r'^\s+- (assets/\S+)',
        multiLine: true,
      ).allMatches(pubspec).map((m) => m[1]!).toList();
      expect(assets.any((a) => a.contains('packs')), isFalse);
      // Only the starter set is bundled: small and a few per category.
      final starterFile = File('assets/alamal/hadith_starter.json');
      expect(
        gzip.encode(starterFile.readAsBytesSync()).length,
        lessThan(60 * 1024),
      );
      final starter = _list(_asset('hadith_starter.json'), 'items');
      expect(starter.length, inInclusiveRange(50, 70));
      expect(
        starter.every((h) => (h['grade'] as String).startsWith('صحیح')),
        isTrue,
      );
      expect(
        File('tool/postbuild_web.mjs').readAsStringSync(),
        contains("p.startsWith('packs/')"),
      );
    });
  });
}
