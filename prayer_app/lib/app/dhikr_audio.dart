import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/audio_engine.dart';
import '../data/blob/blob_store.dart';

/// A dhikr's recitation from hisnmuslim.com (DHK-05): one plays at a time;
/// a saved copy plays first, and with [saveAfterPlay] on, a recitation
/// that played from the network is saved for offline use.
class DhikrAudio extends ChangeNotifier {
  final AudioEngine Function() _engineFactory;
  final Future<BlobStore> Function() _blobs;
  final http.Client _client;
  final bool Function() saveAfterPlay;

  /// Called before playing, so the Quran recitation stops first.
  final VoidCallback? onStart;

  DhikrAudio({
    required AudioEngine Function() engine,
    required this.saveAfterPlay,
    Future<BlobStore> Function()? blobs,
    http.Client? client,
    this.onStart,
  }) : _engineFactory = engine,
       _blobs = blobs ?? BlobStore.open,
       _client = client ?? http.Client();

  AudioEngine? _engine;
  StreamSubscription<void>? _done;
  AudioEngine get _audio {
    final e = _engine ??= _engineFactory();
    _done ??= e.completed.listen((_) => _finish());
    return e;
  }

  /// The recitation playing (or loading) now.
  Uri? current;
  bool loading = false;
  String? error;

  bool isPlaying(Uri url) => current == url;

  static String key(Uri url) => 'dhikr-audio.${url.pathSegments.last}';

  Future<void> toggle(Uri url) => isPlaying(url) ? stop() : play(url);

  Future<void> play(Uri url) async {
    onStart?.call();
    current = url;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final blobs = await _blobs();
      final local = await blobs.playableUri(key(url));
      if (current != url) return;
      await _audio.play(local ?? url);
      if (local == null && saveAfterPlay()) unawaited(_save(blobs, url));
    } catch (_) {
      if (current == url) {
        error = 'پخش نشد. اتصال اینترنت را بررسی کنید.';
        current = null;
      }
    }
    loading = false;
    notifyListeners();
  }

  Future<void> _save(BlobStore blobs, Uri url) async {
    try {
      final res = await _client.get(url);
      if (res.statusCode == 200) {
        await blobs.writeBytes(key(url), res.bodyBytes, type: 'audio/mpeg');
      }
    } catch (_) {
      // Saving is a bonus; the next play tries again.
    }
  }

  Future<void> stop() async {
    current = null;
    loading = false;
    notifyListeners();
    await _engine?.stop();
  }

  void _finish() {
    current = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _done?.cancel();
    _engine?.dispose();
    super.dispose();
  }
}
