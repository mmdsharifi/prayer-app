import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:http/http.dart' as http;

import '../core/quran/quran.dart';
import '../core/result.dart';
import 'blob/blob_store.dart';

/// Every Quran data access goes through here (QDATA-01). The Arabic text and
/// metadata are bundled; translations and tafsirs are packs the user
/// downloads (D-13).
abstract class QuranRepository {
  Future<Result<QuranMeta>> meta();
  Future<Result<QuranText>> text();
  Future<Result<List<PackInfo>>> catalog();

  /// Keys of packs stored on this device.
  Future<Set<String>> installed();

  /// A stored pack, or a failure if it isn't downloaded or is unreadable.
  Future<Result<PackContent>> pack(String key);

  /// Fetches all 114 surahs of [key], then stores the pack. [onProgress]
  /// gets 0..1. Nothing is stored unless every surah arrived.
  Future<Result<PackContent>> download(
    String key, {
    void Function(double progress)? onProgress,
    bool Function()? isCancelled,
  });

  Future<void> delete(String key);
}

/// Parses one QuranEnc `translation/sura` response (QDATA-04 contract):
/// `{"result": [{"sura", "aya", "translation", "footnotes"}…]}`. Throws a
/// [FormatException] on a missing required field.
List<({int aya, String text, String footnotes})> parseQuranEncSura(
  String body,
  int surah,
) {
  final j = jsonDecode(body);
  if (j is! Map || j['result'] is! List) {
    throw const FormatException('quranenc: missing "result"');
  }
  final out = <({int aya, String text, String footnotes})>[];
  for (final a in j['result'] as List) {
    if (a is! Map) throw const FormatException('quranenc: bad ayah');
    for (final k in const ['sura', 'aya', 'translation']) {
      if (a[k] == null) throw FormatException('quranenc: missing "$k"');
    }
    if (int.parse('${a['sura']}') != surah) {
      throw FormatException('quranenc: surah ${a['sura']} != $surah');
    }
    out.add((
      aya: int.parse('${a['aya']}'),
      text: (a['translation'] as String).trim(),
      footnotes: ((a['footnotes'] as String?) ?? '').trim(),
    ));
  }
  return out;
}

class AssetQuranRepository implements QuranRepository {
  static const _api = 'https://quranenc.com/api/v1';
  static const _blobPrefix = 'quran-pack-';

  /// Requests in flight while downloading a pack.
  static const _parallel = 4;

  final AssetBundle bundle;
  final http.Client client;
  final Future<BlobStore> _blobs;

  AssetQuranRepository({
    AssetBundle? bundle,
    http.Client? client,
    Future<BlobStore>? blobs,
  }) : bundle = bundle ?? rootBundle,
       client = client ?? http.Client(),
       _blobs = blobs ?? BlobStore.open();

  Future<Result<QuranMeta>>? _meta;
  Future<Result<QuranText>>? _text;

  Future<Result<T>> _asset<T>(
    String path,
    T Function(Map<String, dynamic>) parse,
  ) async {
    try {
      // Not loadString: it decodes large assets in another isolate, which
      // test clocks never finish. Decoding here costs a few ms.
      final bytes = await bundle.load(path);
      return Ok(parse(jsonDecode(utf8.decode(bytes.buffer.asUint8List()))));
    } catch (e) {
      return Failure('Could not read $path', e);
    }
  }

  @override
  Future<Result<QuranMeta>> meta() =>
      _meta ??= _asset('assets/quran/meta.json', QuranMeta.fromJson);

  @override
  Future<Result<QuranText>> text() =>
      _text ??= _asset('assets/quran/quran.json', QuranText.fromJson);

  @override
  Future<Result<List<PackInfo>>> catalog() => _asset(
    'assets/quran/packs.json',
    (j) => [
      for (final p in j['packs'] as List)
        PackInfo.fromJson(p as Map<String, dynamic>),
    ],
  );

  @override
  Future<Set<String>> installed() async {
    final keys = await (await _blobs).keys();
    return {
      for (final k in keys)
        if (k.startsWith(_blobPrefix)) k.substring(_blobPrefix.length),
    };
  }

  @override
  Future<Result<PackContent>> pack(String key) async {
    try {
      final raw = await (await _blobs).read('$_blobPrefix$key');
      if (raw == null) return Failure('Pack "$key" is not downloaded');
      return Ok(PackContent.fromJson(jsonDecode(raw) as Map<String, dynamic>));
    } catch (e) {
      return Failure('Pack "$key" could not be read', e);
    }
  }

  @override
  Future<Result<PackContent>> download(
    String key, {
    void Function(double progress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final metaResult = await meta();
    final m = metaResult.valueOrNull;
    if (m == null) return Failure('Quran metadata unavailable');
    final n = m.surahs.length;
    final texts = List<List<String>>.filled(n, const []);
    final notes = List<List<String>>.filled(n, const []);
    var next = 0, done = 0, cancelled = false;

    // A few surahs at a time, each written to its own slot (order kept).
    Future<void> worker() async {
      while (!cancelled) {
        if (isCancelled?.call() ?? false) {
          cancelled = true;
          return;
        }
        final i = next++;
        if (i >= n) return;
        final s = m.surahs[i];
        final res = await _get('$_api/translation/sura/$key/${s.number}');
        final t = List.filled(s.ayahCount, '');
        final f = List.filled(s.ayahCount, '');
        for (final a in parseQuranEncSura(res, s.number)) {
          if (a.aya >= 1 && a.aya <= s.ayahCount) {
            t[a.aya - 1] = a.text;
            f[a.aya - 1] = a.footnotes;
          }
        }
        texts[i] = t;
        notes[i] = f;
        onProgress?.call(++done / n);
      }
    }

    try {
      await Future.wait([
        for (var w = 0; w < _parallel; w++)
          worker().catchError((Object e) {
            cancelled = true; // stop the other workers too
            throw e;
          }),
      ]);
      if (cancelled) return const Failure('Cancelled');
      final content = PackContent(
        key: key,
        version: await _version(key),
        fetchedAt: DateTime.now(),
        texts: texts,
        footnotes: notes,
      );
      await (await _blobs).write(
        '$_blobPrefix$key',
        jsonEncode(content.toJson()),
      );
      return Ok(content);
    } catch (e) {
      return Failure('Download of "$key" failed', e);
    }
  }

  Future<String> _get(String url) async {
    Object? last;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final r = await client.get(Uri.parse(url));
        if (r.statusCode == 200) return utf8.decode(r.bodyBytes);
        last = 'HTTP ${r.statusCode}';
      } catch (e) {
        last = e;
      }
    }
    throw Exception('GET $url failed: $last');
  }

  /// QuranEnc lists versions for translations only; tafsirs report none.
  Future<String?> _version(String key) async {
    try {
      final body = await _get('$_api/translations/list');
      for (final t in (jsonDecode(body)['translations'] as List)) {
        if (t['key'] == key) return t['version'] as String?;
      }
    } catch (e) {
      // The version is informative; a pack without one still works.
      return null;
    }
    return null;
  }

  @override
  Future<void> delete(String key) async =>
      (await _blobs).delete('$_blobPrefix$key');
}
