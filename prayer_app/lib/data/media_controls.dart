import 'dart:async';

import 'package:audio_service/audio_service.dart' as svc;
import 'package:flutter/foundation.dart';

/// A command from the lock screen, notification, headset or media keys.
enum MediaCommand { play, pause, next, previous, stop }

/// What the system's now-playing surfaces show (QRN-13).
@immutable
class NowPlaying {
  final String id;
  final String title;
  final String artist;
  final bool playing;
  final bool loading;

  const NowPlaying({
    required this.id,
    required this.title,
    required this.artist,
    required this.playing,
    this.loading = false,
  });

  @override
  bool operator ==(Object other) =>
      other is NowPlaying &&
      other.id == id &&
      other.title == title &&
      other.artist == artist &&
      other.playing == playing &&
      other.loading == loading;

  @override
  int get hashCode => Object.hash(id, title, artist, playing, loading);
}

/// Lock-screen / notification / Media Session controls (QRN-13). Tests and
/// platforms without them use [NoMediaControls].
abstract class MediaControls {
  /// Routes system commands to [onCommand].
  void attach(void Function(MediaCommand) onCommand);

  /// Shows [now], or clears the controls when null.
  void show(NowPlaying? now);
}

class NoMediaControls implements MediaControls {
  const NoMediaControls();

  @override
  void attach(void Function(MediaCommand) onCommand) {}

  @override
  void show(NowPlaying? now) {}
}

/// `audio_service`: iOS/Android lock screen and notification, macOS
/// now-playing and media keys, and the Media Session API on the web.
/// Started on the first recitation, not at launch.
class AudioServiceControls implements MediaControls {
  void Function(MediaCommand)? _onCommand;
  Future<_Handler?>? _handler;
  NowPlaying? _last;

  @override
  void attach(void Function(MediaCommand) onCommand) => _onCommand = onCommand;

  Future<_Handler?> _init() async {
    try {
      return await svc.AudioService.init(
        builder: () => _Handler((c) => _onCommand?.call(c)),
        config: const svc.AudioServiceConfig(
          androidNotificationChannelId: 'app.prayer.recitation',
          androidNotificationChannelName: 'تلاوت قرآن',
          androidStopForegroundOnPause: true,
        ),
      );
    } catch (e) {
      // No system controls here (e.g. an unsupported desktop); playback
      // still works in the app.
      debugPrint('Media controls unavailable: $e');
      return null;
    }
  }

  @override
  void show(NowPlaying? now) {
    if (now == _last || (now == null && _handler == null)) return;
    _last = now;
    final pending = _handler ??= _init();
    unawaited(pending.then((h) => h?.show(now)));
  }
}

class _Handler extends svc.BaseAudioHandler {
  final void Function(MediaCommand) _on;
  _Handler(this._on);

  void show(NowPlaying? now) {
    if (now == null) {
      playbackState.add(
        playbackState.value.copyWith(
          controls: const [],
          playing: false,
          processingState: svc.AudioProcessingState.idle,
        ),
      );
      mediaItem.add(null);
      return;
    }
    mediaItem.add(
      svc.MediaItem(
        id: now.id,
        title: now.title,
        artist: now.artist,
        album: 'قرآن کریم',
      ),
    );
    playbackState.add(
      svc.PlaybackState(
        controls: [
          svc.MediaControl.skipToPrevious,
          if (now.playing) svc.MediaControl.pause else svc.MediaControl.play,
          svc.MediaControl.skipToNext,
          svc.MediaControl.stop,
        ],
        systemActions: const {
          svc.MediaAction.play,
          svc.MediaAction.pause,
          svc.MediaAction.playPause,
          svc.MediaAction.skipToNext,
          svc.MediaAction.skipToPrevious,
          svc.MediaAction.stop,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: now.loading
            ? svc.AudioProcessingState.loading
            : svc.AudioProcessingState.ready,
        playing: now.playing,
      ),
    );
  }

  @override
  Future<void> play() async => _on(MediaCommand.play);

  @override
  Future<void> pause() async => _on(MediaCommand.pause);

  @override
  Future<void> skipToNext() async => _on(MediaCommand.next);

  @override
  Future<void> skipToPrevious() async => _on(MediaCommand.previous);

  @override
  Future<void> stop() async => _on(MediaCommand.stop);
}
