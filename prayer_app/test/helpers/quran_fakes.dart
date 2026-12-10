import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:prayer_app/data/blob/blob_store.dart';
import 'package:prayer_app/data/quran_repository.dart';

/// A recorded QuranEnc `translation/sura` response (test/fixtures/quran/).
String quranEncFixture(String key, int surah) =>
    File('test/fixtures/quran/quranenc_${key}_$surah.json').readAsStringSync();

/// Count of ayahs per surah, from the bundled metadata.
final List<int> ayahCounts = [
  for (final s
      in (jsonDecode(File('assets/quran/meta.json').readAsStringSync())
              as Map)['suras']
          as List)
    (s as Map)['ayahs'] as int,
];

/// QuranEnc stand-in (QDATA-01: tests never hit the network). Surah 108 of
/// a pack with a recorded fixture comes from it; other surahs are
/// synthesised as «{key} s:a». [failSurah] answers 500 for that surah.
/// [requests] collects every requested URL. [offline] fails every request
/// like a dropped connection.
http.Client fakeQuranEnc({
  int? failSurah,
  List<Uri>? requests,
  bool offline = false,
  Duration? delay,
}) => MockClient((req) async {
  requests?.add(req.url);
  if (delay != null) await Future<void>.delayed(delay);
  if (offline) throw http.ClientException('offline', req.url);
  final seg = req.url.pathSegments;
  if (seg.contains('list')) {
    return http.Response(
      jsonEncode({
        'translations': [
          {'key': 'persian_ih', 'version': '1.1.3'},
        ],
      }),
      200,
    );
  }
  final key = seg[seg.length - 2];
  final surah = int.parse(seg.last);
  if (surah == failSurah) return http.Response('error', 500);
  final fixture = File('test/fixtures/quran/quranenc_${key}_$surah.json');
  if (fixture.existsSync()) {
    return http.Response.bytes(fixture.readAsBytesSync(), 200);
  }
  return http.Response.bytes(
    utf8.encode(
      jsonEncode({
        'result': [
          for (var a = 1; a <= ayahCounts[surah - 1]; a++)
            {
              'sura': '$surah',
              'aya': '$a',
              'translation': '$key $surah:$a',
              'footnotes': null,
            },
        ],
      }),
    ),
    200,
  );
});

/// The real repository over bundled assets, with a fake network and an
/// in-memory pack store.
AssetQuranRepository fakeQuranRepository({
  http.Client? client,
  BlobStore? blobs,
}) => AssetQuranRepository(
  client: client ?? fakeQuranEnc(),
  blobs: Future.value(blobs ?? MemoryBlobStore()),
);
