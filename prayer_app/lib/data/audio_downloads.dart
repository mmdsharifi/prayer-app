import 'dart:async';

import 'package:http/http.dart' as http;

import '../core/quran/recitation.dart';
import 'blob/blob_store.dart';

/// Thrown when a download is cancelled.
class DownloadCancelled implements Exception {
  const DownloadCancelled();
}

/// Recitation audio saved for offline listening (QRN-15). Files live in blob
/// storage as `audio.{reciter}.{SSS}{AAA}` (or `.{SSS}` for whole surahs); a
/// surah counts as downloaded once its `audio.{reciter}.{SSS}.done` marker is
/// written, after every file.
class AudioDownloads {
  static const _parallel = 4;
  static const _bismillah = '001001';

  final Future<BlobStore>? _given;
  final http.Client _client;

  /// Opened on first use, not at startup.
  late final Future<BlobStore> _blobs = _given ?? BlobStore.open();

  AudioDownloads({Future<BlobStore>? blobs, http.Client? client})
    : _given = blobs,
      _client = client ?? http.Client();

  static String _key(String reciter, Uri url) =>
      'audio.$reciter.${Reciter.fileId(url)}';
  static String _done(String reciter, int surah) =>
      'audio.$reciter.${surah.toString().padLeft(3, '0')}.done';

  /// Surahs fully downloaded for [reciter].
  Future<Set<int>> surahs(String reciter) async {
    final done = RegExp(
      '^audio\\.${RegExp.escape(reciter)}\\.(\\d{3})\\.done\$',
    );
    return {
      for (final k in await (await _blobs).keys())
        if (done.firstMatch(k) case final m?) int.parse(m.group(1)!),
    };
  }

  /// A local URI for [url] when it was downloaded, else null.
  Future<Uri?> local(String reciter, Uri url) async =>
      (await _blobs).playableUri(_key(reciter, url));

  /// Fetches [files] (skipping any already saved), reporting progress from
  /// 0 to 1. Throws on a network error, or [DownloadCancelled].
  Future<void> download(
    String reciter,
    int surah,
    List<Uri> files, {
    void Function(double progress)? onProgress,
    bool Function()? cancelled,
  }) async {
    final blobs = await _blobs;
    final have = await blobs.keys();
    final todo = [
      for (final f in files)
        if (!have.contains(_key(reciter, f))) f,
    ];
    var done = files.length - todo.length;
    onProgress?.call(files.isEmpty ? 1 : done / files.length);
    for (var i = 0; i < todo.length; i += _parallel) {
      if (cancelled?.call() ?? false) throw const DownloadCancelled();
      final batch = todo.skip(i).take(_parallel);
      await Future.wait([
        for (final url in batch)
          _client.get(url).then((res) async {
            if (res.statusCode != 200) {
              throw http.ClientException('HTTP ${res.statusCode}', url);
            }
            await blobs.writeBytes(_key(reciter, url), res.bodyBytes);
            done++;
            onProgress?.call(done / files.length);
          }),
      ]);
    }
    if (cancelled?.call() ?? false) throw const DownloadCancelled();
    await blobs.write(_done(reciter, surah), '1');
  }

  /// Removes [surah]'s files. The shared bismillah stays while another surah
  /// of the same reciter still needs it.
  Future<void> delete(String reciter, int surah, List<Uri> files) async {
    final blobs = await _blobs;
    await blobs.delete(_done(reciter, surah));
    final keepBismillah = (await surahs(reciter)).isNotEmpty;
    for (final f in files) {
      if (keepBismillah && Reciter.fileId(f) == _bismillah) continue;
      await blobs.delete(_key(reciter, f));
    }
  }
}
