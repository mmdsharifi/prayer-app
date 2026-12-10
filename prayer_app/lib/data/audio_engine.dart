import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

/// Plays one clip at a time (QRN-05). Tests use a fake.
abstract class AudioEngine {
  /// Loads and plays [url], from [startAt] of its length (0..1); completes
  /// when playback has started. Throws if the clip can't be loaded.
  Future<void> play(Uri url, {double speed = 1.0, double startAt = 0});
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> setSpeed(double speed);

  /// Fires when the current clip reaches its end.
  Stream<void> get completed;

  /// Playback position of the current clip.
  Stream<Duration> get position;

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

  bool _sessionReady = false;

  /// Spoken audio that keeps playing in the background (QRN-13).
  Future<void> _configureSession() async {
    if (_sessionReady) return;
    _sessionReady = true;
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
  }

  @override
  Future<void> play(Uri url, {double speed = 1.0, double startAt = 0}) async {
    await _configureSession();
    // Leave the finished clip first: on the web, play() on a completed
    // player rewinds the old file, which could replay instead of [url].
    await _player.stop();
    final length = await _player.setUrl(url.toString());
    if (startAt > 0 && length != null) await _player.seek(length * startAt);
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
  Stream<Duration> get position => _player.positionStream;

  @override
  Duration? get duration => _player.duration;

  @override
  void dispose() {
    _sub.cancel();
    _completed.close();
    _player.dispose();
  }
}
