import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/quran/quran.dart';
import '../core/quran/recitation.dart';
import '../data/audio_engine.dart';
import '../data/kv_store.dart';

enum PlayerState { idle, loading, playing, paused, waiting }

/// Recitation playback (QRN-05): runs a [RecitationPlan] on an
/// [AudioEngine], with speed, per-ayah repeat and a pause to recite back.
class RecitationSession extends ChangeNotifier {
  static const _prefsKey = 'quran.audio';

  final AudioEngine Function() _engineFactory;
  final Future<KeyValueStore> Function() _store;

  RecitationSession({
    required AudioEngine Function() engine,
    required Future<KeyValueStore> Function() store,
  }) : _engineFactory = engine,
       _store = store;

  AudioEngine? _engine;
  StreamSubscription<void>? _sub;
  AudioEngine get _audio {
    final e = _engine ??= _engineFactory();
    _sub ??= e.completed.listen((_) => _onCompleted());
    return e;
  }

  RecitationPrefs prefs = const RecitationPrefs();
  PlayerState state = PlayerState.idle;
  String? error;

  QuranMeta? _meta;
  Clip? clip;
  int _times = 0;
  Timer? _gap;
  bool _loaded = false;

  /// Set when playing a single surah: playback stops at its end.
  int? onlySurah;

  /// Bumped on every start/stop so stale completions are ignored.
  int _run = 0;

  Reciter get reciter => Reciter.byKey(prefs.reciter);
  bool get active => state != PlayerState.idle;
  bool get isPlaying =>
      state == PlayerState.playing ||
      state == PlayerState.loading ||
      state == PlayerState.waiting;

  /// The ayah to highlight, when the reciter's audio follows ayahs.
  AyahRef? get playingAyah =>
      active && reciter.followsAyahs && clip != null && !clip!.isBismillah
      ? clip!.ref
      : null;

  Future<void> loadPrefs() async {
    if (_loaded) return;
    _loaded = true;
    final j = (await (await _store()).getJson(_prefsKey)).valueOrNull;
    if (j is Map<String, dynamic>) {
      prefs = RecitationPrefs.fromJson(j);
      notifyListeners();
    }
  }

  Future<void> setPrefs(RecitationPrefs next) async {
    final reciterChanged = next.reciter != prefs.reciter;
    final speedChanged = next.speed != prefs.speed;
    prefs = next;
    notifyListeners();
    await (await _store()).setJson(_prefsKey, next.toJson());
    if (!active) return;
    if (reciterChanged && clip != null) {
      await play(_meta!, clip!.ref, surahOnly: onlySurah != null);
    } else if (speedChanged) {
      await _audio.setSpeed(next.speed);
    }
  }

  /// Starts from [from] (QRN-05 *Play from here*) and goes on through the
  /// Quran, or, with [surahOnly], to the end of that surah (QRN-11).
  Future<void> play(
    QuranMeta meta,
    AyahRef from, {
    bool surahOnly = false,
  }) async {
    await loadPrefs();
    _meta = meta;
    onlySurah = surahOnly ? from.surah : null;
    _gap?.cancel();
    _run++;
    await _playClip(RecitationPlan(meta, reciter).start(from), times: 0);
  }

  Future<void> _playClip(Clip c, {required int times}) async {
    final run = _run;
    clip = c;
    _times = times;
    error = null;
    state = PlayerState.loading;
    notifyListeners();
    try {
      await _audio.play(c.url, speed: prefs.speed);
      if (run != _run) return;
      state = PlayerState.playing;
    } catch (e) {
      if (run != _run) return;
      state = PlayerState.paused;
      error = 'پخش ممکن نشد. اتصال اینترنت را بررسی کنید.';
    }
    notifyListeners();
  }

  void _onCompleted() {
    final c = clip, meta = _meta;
    if (c == null || meta == null || state != PlayerState.playing) return;
    final times = c.isBismillah ? 0 : _times + 1;
    final next = RecitationPlan(
      meta,
      reciter,
    ).next(c, times: times, repeat: prefs.repeat);
    void go() {
      if (next == null || (onlySurah != null && next.ref.surah != onlySurah)) {
        stop();
      } else {
        _playClip(next, times: identical(next, c) ? times : 0);
      }
    }

    final wait = prefs.pauseToRepeat && !c.isBismillah && !c.wholeSurah
        ? _audio.duration
        : null;
    if (wait == null || wait == Duration.zero) return go();
    // Give the listener as long as the ayah took, at the chosen speed.
    state = PlayerState.waiting;
    notifyListeners();
    final run = _run;
    _gap = Timer(wait * (1 / prefs.speed), () {
      if (run == _run && state == PlayerState.waiting) go();
    });
  }

  Future<void> togglePause() async {
    switch (state) {
      case PlayerState.playing || PlayerState.loading:
        state = PlayerState.paused;
        notifyListeners();
        await _audio.pause();
      case PlayerState.waiting:
        _gap?.cancel();
        state = PlayerState.paused;
        notifyListeners();
      case PlayerState.paused:
        if (error != null && clip != null) {
          _run++;
          await _playClip(clip!, times: _times);
        } else {
          state = PlayerState.playing;
          notifyListeners();
          await _audio.resume();
        }
      case PlayerState.idle:
        break;
    }
  }

  Future<void> skip(int direction) async {
    final c = clip, meta = _meta;
    if (c == null || meta == null) return;
    final plan = RecitationPlan(meta, reciter);
    final target = direction < 0 ? plan.previous(c.ref) : plan.following(c.ref);
    if (target == null) return;
    final keep = onlySurah != null && target.surah == onlySurah;
    await play(meta, target, surahOnly: keep);
  }

  Future<void> stop() async {
    _run++;
    _gap?.cancel();
    clip = null;
    onlySurah = null;
    error = null;
    state = PlayerState.idle;
    notifyListeners();
    await _engine?.stop();
  }

  @override
  void dispose() {
    _gap?.cancel();
    _sub?.cancel();
    _engine?.dispose();
    super.dispose();
  }
}
