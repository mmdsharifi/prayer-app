import 'dart:async';

import 'package:prayer_app/data/audio_engine.dart';

/// Records what would play; [finish] ends the current clip.
class FakeAudioEngine implements AudioEngine {
  final played = <Uri>[];
  double speed = 1.0;
  bool paused = false;
  bool fail = false;
  int stops = 0;

  @override
  Duration? duration = const Duration(seconds: 2);

  final _completed = StreamController<void>.broadcast(sync: true);

  Uri get last => played.last;

  double startAt = 0;

  @override
  Future<void> play(Uri url, {double speed = 1.0, double startAt = 0}) async {
    if (fail) throw Exception('offline');
    this.startAt = startAt;
    played.add(url);
    this.speed = speed;
    paused = false;
  }

  @override
  Future<void> pause() async => paused = true;

  @override
  Future<void> resume() async => paused = false;

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> setSpeed(double speed) async => this.speed = speed;

  @override
  Stream<void> get completed => _completed.stream;

  void finish() => _completed.add(null);

  final _position = StreamController<Duration>.broadcast(sync: true);

  @override
  Stream<Duration> get position => _position.stream;

  /// Moves the playback position to [at].
  void at(Duration at) => _position.add(at);

  @override
  void dispose() {
    _completed.close();
    _position.close();
  }
}
