import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/quran/quran.dart';
import '../core/quran/recitation.dart';
import '../data/audio_downloads.dart';
import '../data/audio_engine.dart';
import '../data/kv_store.dart';
import '../data/media_controls.dart';

enum PlayerState { idle, loading, playing, paused, waiting }

/// Recitation playback (QRN-05): runs a [RecitationPlan] on an
/// [AudioEngine], with speed, per-ayah repeat and a pause to recite back.
class RecitationSession extends ChangeNotifier {
  static const _prefsKey = 'quran.audio';

  final AudioEngine Function() _engineFactory;
  final Future<KeyValueStore> Function() _store;
  final MediaControls _media;
  final AudioDownloads? _downloads;
  final QuranText? Function()? _text;

  RecitationSession({
    required AudioEngine Function() engine,
    required Future<KeyValueStore> Function() store,
    MediaControls media = const NoMediaControls(),
    AudioDownloads? downloads,
    QuranText? Function()? text,
  }) : _text = text,
       _engineFactory = engine,
       _store = store,
       _media = media,
       _downloads = downloads {
    _media.attach(_onCommand);
  }

  /// The lock screen and Media Session follow every change (QRN-13).
  @override
  void notifyListeners() {
    super.notifyListeners();
    final c = clip, meta = _meta;
    _media.show(
      !active || c == null || meta == null
          ? null
          : NowPlaying(
              id: c.url.toString(),
              title: label!,
              artist: reciter.name,
              playing: isPlaying,
              loading: state == PlayerState.loading,
            ),
    );
  }

  void _onCommand(MediaCommand c) {
    switch (c) {
      case MediaCommand.play:
        if (state == PlayerState.paused) togglePause();
      case MediaCommand.pause:
        if (isPlaying) togglePause();
      case MediaCommand.next:
        skip(1);
      case MediaCommand.previous:
        skip(-1);
      case MediaCommand.stop:
        stop();
    }
  }

  AudioEngine? _engine;
  StreamSubscription<void>? _sub;
  StreamSubscription<Duration>? _positionSub;
  AudioEngine get _audio {
    final e = _engine ??= _engineFactory();
    _sub ??= e.completed.listen((_) => _onCompleted());
    _positionSub ??= e.position.listen(_onPosition);
    return e;
  }

  /// For a whole-surah recording: the ayah estimated from the position.
  int? estimatedAyah;
  SurahTimeline? _timeline;
  int? _timelineSurah;

  void _onPosition(Duration at) {
    final c = clip, total = _engine?.duration;
    if (c == null || !c.wholeSurah || total == null || total == Duration.zero) {
      return;
    }
    final timeline = _timelineFor(c.ref.surah);
    if (timeline == null) return;
    final ayah = timeline.ayahAt(at.inMilliseconds / total.inMilliseconds);
    if (ayah == estimatedAyah) return;
    estimatedAyah = ayah;
    notifyListeners();
  }

  SurahTimeline? _timelineFor(int surah) {
    if (_timelineSurah != surah) {
      final text = _text?.call();
      if (text == null) return null;
      _timeline = SurahTimeline.of(text, surah);
      _timelineSurah = surah;
    }
    return _timeline;
  }

  /// «سورهٔ X · آیهٔ n» for what is playing, or null when idle.
  String? get label {
    final c = clip, meta = _meta;
    if (c == null || meta == null) return null;
    return clipLabel(meta, c, estimated: estimatedAyah);
  }

  RecitationPrefs prefs = const RecitationPrefs();
  PlayerState state = PlayerState.idle;
  String? error;

  QuranMeta? _meta;

  /// The Quran metadata of the current recitation (surah names).
  QuranMeta? get meta => _meta;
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
  AyahRef? get playingAyah {
    final c = clip;
    if (!active || c == null || c.isBismillah) return null;
    if (c.wholeSurah) {
      final a = estimatedAyah;
      return a == null ? null : AyahRef(c.ref.surah, a);
    }
    return c.ref;
  }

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
    final first = RecitationPlan(meta, reciter).start(from);
    // A whole-surah recording starts near the tapped ayah (estimated).
    var startAt = 0.0;
    if (first.wholeSurah && from.ayah > 1) {
      final t = _timelineFor(from.surah);
      if (t != null) startAt = t.starts[from.ayah - 1];
    }
    await _playClip(first, times: 0, startAt: startAt);
    if (startAt > 0 && clip == first) {
      estimatedAyah = from.ayah;
      notifyListeners();
    }
  }

  Future<void> _playClip(
    Clip c, {
    required int times,
    double startAt = 0,
  }) async {
    final run = _run;
    clip = c;
    estimatedAyah = null;
    _times = times;
    error = null;
    state = PlayerState.loading;
    notifyListeners();
    try {
      // A downloaded file plays before the network (QRN-15).
      final local = await _downloads?.local(reciter.key, c.url);
      if (run != _run) return;
      await _audio.play(local ?? c.url, speed: prefs.speed, startAt: startAt);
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

  // Offline surahs (QRN-15) -------------------------------------------------

  /// Surahs downloaded per reciter key, once [loadDownloads] ran.
  final Map<String, Set<int>> _saved = {};

  /// Downloads running, by `reciter:surah`, with their progress (0..1).
  final Map<String, double> downloading = {};
  final Set<String> _cancel = {};
  String? downloadError;

  bool get canDownload => _downloads != null;

  bool isDownloaded(int surah) => _saved[reciter.key]?.contains(surah) ?? false;
  double? progressOf(int surah) => downloading['${reciter.key}:$surah'];

  Future<void> loadDownloads() async {
    final d = _downloads;
    if (d == null || _saved.containsKey(reciter.key)) return;
    _saved[reciter.key] = await d.surahs(reciter.key);
    notifyListeners();
  }

  /// Saves [surah] for the current reciter.
  Future<void> download(QuranMeta meta, int surah) async {
    final d = _downloads;
    final r = reciter;
    final id = '${r.key}:$surah';
    if (d == null || downloading.containsKey(id)) return;
    downloadError = null;
    downloading[id] = 0;
    notifyListeners();
    try {
      await d.download(
        r.key,
        surah,
        RecitationPlan(meta, r).files(surah),
        onProgress: (p) {
          if (!downloading.containsKey(id)) return;
          downloading[id] = p;
          notifyListeners();
        },
        cancelled: () => _cancel.contains(id),
      );
      (_saved[r.key] ??= {}).add(surah);
    } on DownloadCancelled {
      await d.delete(r.key, surah, RecitationPlan(meta, r).files(surah));
    } catch (e) {
      downloadError = 'دانلود کامل نشد. اتصال اینترنت را بررسی کنید.';
    } finally {
      _cancel.remove(id);
      downloading.remove(id);
      notifyListeners();
    }
  }

  void cancelDownload(int surah) => _cancel.add('${reciter.key}:$surah');

  Future<void> deleteDownload(QuranMeta meta, int surah) async {
    final d = _downloads;
    if (d == null) return;
    final r = reciter;
    await d.delete(r.key, surah, RecitationPlan(meta, r).files(surah));
    _saved[r.key]?.remove(surah);
    notifyListeners();
  }

  @override
  void dispose() {
    _gap?.cancel();
    _sub?.cancel();
    _positionSub?.cancel();
    _engine?.dispose();
    super.dispose();
  }
}
