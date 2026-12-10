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

  @override
  Future<void> play(Uri url, {double speed = 1.0}) async {
    if (fail) throw Exception('offline');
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

  @override
  void dispose() => _completed.close();
}
