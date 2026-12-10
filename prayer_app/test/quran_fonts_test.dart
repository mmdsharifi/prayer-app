// Spec 000 §5.2: downloadable Quran scripts (QRN-16).
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:prayer_app/app/quran_session.dart';
import 'package:prayer_app/core/quran/quran.dart';
import 'package:prayer_app/core/quran/quran_fonts.dart';
import 'package:prayer_app/data/blob/blob_store.dart';
import 'package:prayer_app/data/font_downloads.dart';
import 'package:prayer_app/data/kv_store.dart';

import 'helpers/quran_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> registered;
  late bool failing;
  FontDownloads fonts(MemoryBlobStore blobs) => FontDownloads(
    blobs: Future.value(blobs),
    client: MockClient(
      (_) async => failing
          ? http.Response('', 503)
          : http.Response.bytes(Uint8List.fromList([0, 1, 0, 0]), 200),
    ),
    register: (_, family) async => registered.add(family),
  );
  setUp(() {
    registered = [];
    failing = false;
  });

  test('QRN-16 the catalog: one bundled default, the rest OFL downloads', () {
    expect(QuranFont.standard.bundled, isTrue);
    expect(QuranFont.standard.family, 'AmiriQuran');
    final keys = QuranFont.all.map((f) => f.key).toSet();
    expect(keys, hasLength(QuranFont.all.length));
    expect(keys, containsAll(['vazirmatn', 'sahel', 'scheherazade']));
    for (final f in QuranFont.all.skip(1)) {
      expect(f.url!.scheme, 'https');
      expect(f.family, isNot('AmiriQuran'));
    }
    expect(QuranFont.byKey('nope'), QuranFont.standard);
    expect(QuranPrefs.fromJson(const {}).font, 'amiri_quran');
    expect(
      QuranPrefs.fromJson(const QuranPrefs(font: 'sahel').toJson()).font,
      'sahel',
    );
  });

  test('QRN-16 choose, download, remember, reload, delete', () async {
    final blobs = MemoryBlobStore();
    final store = MemoryKeyValueStore();
    final q = QuranSession(
      repository: fakeQuranRepository(),
      store: () async => store,
      fonts: fonts(blobs),
    );
    await q.loadLight();
    final vazir = QuranFont.byKey('vazirmatn');
    expect(q.hasFont(vazir), isFalse);
    expect(q.fontFamily, 'AmiriQuran');

    failing = true;
    await q.selectFont(vazir);
    expect(q.fontError, isNotNull);
    expect(q.prefs.font, 'amiri_quran');

    failing = false;
    await q.selectFont(vazir);
    expect(q.fontError, isNull);
    expect(q.prefs.font, 'vazirmatn');
    expect(q.fontFamily, 'QuranVazirmatn');
    expect(registered, ['QuranVazirmatn']);

    // A new session loads the saved font from storage, not the network.
    registered.clear();
    failing = true;
    final again = QuranSession(
      repository: fakeQuranRepository(),
      store: () async => store,
      fonts: fonts(blobs),
    );
    await again.loadLight();
    await Future<void>.delayed(Duration.zero);
    expect(again.prefs.font, 'vazirmatn');
    expect(again.fontFamily, 'QuranVazirmatn');
    expect(registered, ['QuranVazirmatn']);

    await again.deleteFont(vazir);
    expect(again.prefs.font, 'amiri_quran');
    expect(again.hasFont(vazir), isFalse);
    expect(await blobs.keys(), isEmpty);
  });
}
