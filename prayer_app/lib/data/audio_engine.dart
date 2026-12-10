import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// Plays one clip at a time (QRN-05). Tests use a fake.
abstract class AudioEngine {
  /// Loads and plays [url]; completes when playback has started. Throws if
  /// the clip can't be loaded.
  Future<void> play(Uri url, {double speed = 1.0});
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> setSpeed(double speed);

  /// Fires when the current clip reaches its end.
  Stream<void> get completed;

  /// Length of the current clip, once known.
  Duration? get duration;
  void dispose();
}

class JustAudioEngine implements AudioEngine {
  final _player = AudioPlayer();
  final _completed = StreamController<void>.broadcast();
  late final StreamSubscription<ProcessingState> _sub;

  JustAudioEngine() {
    _sub = _player.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) _completed.add(null);
    });
  }

  @override
  Future<void> play(Uri url, {double speed = 1.0}) async {
    await _player.setUrl(url.toString());
    await _player.setSpeed(speed);
    // play() completes when playback stops, so don't await it.
    unawaited(_player.play());
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> resume() async => unawaited(_player.play());

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Duration? get duration => _player.duration;

  @override
  void dispose() {
    _sub.cancel();
    _completed.close();
    _player.dispose();
  }
}
