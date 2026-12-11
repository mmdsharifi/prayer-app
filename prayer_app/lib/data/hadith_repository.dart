import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:http/http.dart' as http;

import '../core/hadith/hadith.dart';
import '../core/result.dart';
import 'blob/blob_store.dart';
import 'kv_store.dart';
import 'packs/pack_platform.dart';

/// One file of the hadith pack, as listed in `packs/hadith/manifest.json`.
class HadithPackFile {
  final String category;
  final String title;
  final String file;
  final int count;
  final int bytes;
  final String sha256;

  const HadithPackFile({
    required this.category,
    required this.title,
    required this.file,
    required this.count,
    required this.bytes,
    required this.sha256,
  });

  factory HadithPackFile.fromJson(Map<String, dynamic> j) => HadithPackFile(
    category: j['category'] as String,
    title: j['title'] as String,
    file: j['file'] as String,
    count: j['count'] as int,
    bytes: j['bytes'] as int,
    sha256: j['sha256'] as String,
  );
}

class HadithManifest {
  final int version;
  final int total;
  final List<HadithPackFile> files;
  const HadithManifest({
    required this.version,
    required this.total,
    required this.files,
  });

  int get bytes => files.fold(0, (s, f) => s + f.bytes);

  factory HadithManifest.fromJson(Map<String, dynamic> j) => HadithManifest(
    version: j['version'] as int,
    total: j['total'] as int,
    files: [
      for (final f in j['files'] as List)
        HadithPackFile.fromJson(f as Map<String, dynamic>),
    ],
  );
}

/// Where the downloaded pack stands (HDT-05/06).
enum HadithPackState {
  /// Only the bundled starter set.
  none,

  /// Some categories are stored (a download was cancelled or failed).
  partial,

  /// Every category is stored.
  complete,

  /// It was downloaded, but the browser evicted the files (Safari's 7-day
  /// rule): offer "Download again" instead of an error.
  evicted,
}

/// Raised when [HadithRepository.download] is cancelled.
class HadithDownloadCancelled implements Exception {
  const HadithDownloadCancelled();
}

/// Cancels a running download between chunks.
class HadithCancelToken {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

/// Hadith data: the bundled starter set (HDT-01) and the downloadable
/// per-category pack (HDT-05), stored as decompressed JSON in the
/// [BlobStore] (Cache API on web, files on native; HDT-06). Nothing is read
/// at startup; a category is parsed when first asked for.
class HadithRepository {
  static const starterAsset = 'assets/alamal/hadith_starter.json';
  static const markerKey = 'hadith.packs';
  static String blobKey(String category) => 'hadith.$category';

  final AssetBundle _bundle;
  final http.Client _client;
  final Future<BlobStore> _blobs;
  final Future<KeyValueStore> Function() _store;
  final Uri _base;
  final DateTime Function() _now;

  HadithRepository({
    required Future<KeyValueStore> Function() store,
    AssetBundle? bundle,
    http.Client? client,
    Future<BlobStore>? blobs,
    Uri? base,
    DateTime Function()? now,
  }) : _store = store,
       _bundle = bundle ?? rootBundle,
       _client = client ?? http.Client(),
       _blobs = blobs ?? BlobStore.open(),
       _base = base ?? packsBase().resolve('hadith/'),
       _now = now ?? DateTime.now;

  Future<List<Hadith>>? _starter;
  final Map<String, Future<List<Hadith>?>> _parsed = {};

  /// The bundled starter set (about 60 short sahih hadiths).
  Future<List<Hadith>> starter() => _starter ??= _bundle
      .loadString(starterAsset)
      .then(
        (s) => [
          for (final j in (jsonDecode(s) as Map)['items'] as List)
            Hadith.fromJson(j as Map<String, dynamic>),
        ],
      );

  /// The pack's manifest from the server.
  Future<Result<HadithManifest>> manifest() async {
    try {
      final r = await _client.get(_base.resolve('manifest.json'));
      if (r.statusCode != 200) {
        return Failure('Manifest answered HTTP ${r.statusCode}');
      }
      return Ok(
        HadithManifest.fromJson(
          jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>,
        ),
      );
    } catch (e) {
      return Failure('Could not load the hadith manifest', e);
    }
  }

  /// Stored categories: `{category: {sha256, at}}`.
  Future<Map<String, Map<String, Object?>>> _marker() async {
    final v = (await (await _store()).getJson(markerKey)).valueOrNull;
    if (v is! Map) return {};
    return {
      for (final e in v.entries)
        if (e.value is Map)
          '${e.key}': Map<String, Object?>.from(e.value as Map),
    };
  }

  Future<void> _writeMarker(Map<String, Map<String, Object?>> m) async =>
      (await _store()).setJson(markerKey, m);

  /// Categories whose file is in storage now.
  Future<Set<String>> installed() async {
    final keys = await (await _blobs).keys();
    return {
      for (final c in HadithCategory.values)
        if (keys.contains(blobKey(c.name))) c.name,
    };
  }

  /// When the pack was last fully downloaded, or null.
  Future<DateTime?> downloadedAt() async {
    final m = await _marker();
    final dates = [for (final v in m.values) ?DateTime.tryParse('${v['at']}')]
      ..sort();
    return dates.isEmpty ? null : dates.last;
  }

  Future<HadithPackState> state() async {
    final marker = await _marker();
    final have = await installed();
    final all = HadithCategory.values.length;
    if (marker.isNotEmpty && have.length < marker.length) {
      return HadithPackState.evicted;
    }
    if (have.length >= all) return HadithPackState.complete;
    return have.isEmpty ? HadithPackState.none : HadithPackState.partial;
  }

  /// The full items of [category] from the pack, or null when it isn't
  /// stored. Parsed once, off the UI thread on native.
  Future<List<Hadith>?> category(String category) =>
      _parsed[category] ??= _load(category).then((v) {
        if (v == null) _parsed.remove(category); // retry after a download
        return v;
      });

  Future<List<Hadith>?> _load(String category) async {
    final text = await (await _blobs).read(blobKey(category));
    if (text == null) return null;
    final maps = await compute(_decodeItems, text);
    return [for (final m in maps) Hadith.fromJson(m)];
  }

  /// Downloads every category whose stored copy is missing or differs from
  /// the manifest (only changed files are fetched again). [onProgress] gets
  /// bytes received and the total still to fetch. Throws
  /// [HadithDownloadCancelled] when [cancel] fires; the files finished so
  /// far stay, so the next call resumes.
  Future<void> download({
    void Function(int received, int total)? onProgress,
    HadithCancelToken? cancel,
  }) async {
    final m = await manifest();
    final manifestValue = switch (m) {
      Ok(:final value) => value,
      Failure(:final reason, :final error) => throw http.ClientException(
        '$reason${error == null ? '' : ': $error'}',
      ),
    };
    unawaited(requestPersistentStorage());
    final marker = await _marker();
    final have = await installed();
    final todo = [
      for (final f in manifestValue.files)
        if (!have.contains(f.category) ||
            marker[f.category]?['sha256'] != f.sha256)
          f,
    ];
    final total = todo.fold(0, (s, f) => s + f.bytes);
    var received = 0;
    onProgress?.call(0, total);
    final blobs = await _blobs;
    for (final f in todo) {
      if (cancel?.isCancelled ?? false) throw const HadithDownloadCancelled();
      final bytes = await _fetch(f, cancel, (n) {
        onProgress?.call(received + n, total);
      });
      if (sha256.convert(bytes).toString() != f.sha256) {
        throw http.ClientException('Checksum mismatch for ${f.file}');
      }
      final text = await gunzipText(bytes);
      await blobs.write(blobKey(f.category), text);
      _parsed.remove(f.category);
      marker[f.category] = {
        'sha256': f.sha256,
        'at': _now().toUtc().toIso8601String(),
      };
      await _writeMarker(marker);
      received += f.bytes;
      onProgress?.call(received, total);
    }
  }

  Future<Uint8List> _fetch(
    HadithPackFile f,
    HadithCancelToken? cancel,
    void Function(int) onBytes,
  ) async {
    final res = await _client.send(http.Request('GET', _base.resolve(f.file)));
    if (res.statusCode != 200) {
      throw http.ClientException('HTTP ${res.statusCode}', _base);
    }
    final out = BytesBuilder(copy: false);
    await for (final chunk in res.stream) {
      if (cancel?.isCancelled ?? false) throw const HadithDownloadCancelled();
      out.add(chunk);
      onBytes(out.length);
    }
    return out.takeBytes();
  }

  /// Removes the downloaded pack; the starter set stays.
  Future<void> delete() async {
    final blobs = await _blobs;
    for (final c in HadithCategory.values) {
      await blobs.delete(blobKey(c.name));
    }
    _parsed.clear();
    await (await _store()).remove(markerKey);
  }
}

List<Map<String, dynamic>> _decodeItems(String text) => [
  for (final j in (jsonDecode(text) as Map)['items'] as List)
    Map<String, dynamic>.from(j as Map),
];
