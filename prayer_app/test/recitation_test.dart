// Spec 000 §5.2 Listening: reciters (QRN-10), playback order (QRN-11),
// speed, repeat and pause (QRN-12), lock-screen controls (QRN-13),
// errors (QRN-14) and offline surahs (QRN-15).
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:prayer_app/app/recitation_session.dart';
import 'package:prayer_app/core/quran/quran.dart';
import 'package:prayer_app/core/quran/recitation.dart';
import 'package:prayer_app/data/audio_downloads.dart';
import 'package:prayer_app/data/blob/blob_store.dart';
import 'package:prayer_app/data/kv_store.dart';
import 'package:prayer_app/data/media_controls.dart';

import 'helpers/fake_audio.dart';
import 'helpers/quran_fakes.dart';

const _ea = 'https://everyayah.com/data/';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMeta meta;
  setUpAll(() async {
    meta = (await fakeQuranRepository().meta()).valueOrNull!;
  });

  final ayman = Reciter.byKey('ayman_suwaid');
  final children = Reciter.byKey('minshawi_children');

  group('QRN-10 reciters', () {
    test('QRN-10 the catalog: learners first, unique, one with children', () {
      expect(Reciter.all.first.key, 'ayman_suwaid');
      expect(
        Reciter.all.map((r) => r.key).toSet(),
        hasLength(Reciter.all.length),
      );
      expect(children.followsAyahs, isFalse);
      expect(children.forLearning, isTrue);
      expect(children.style, contains('کودکان'));
      for (final r in Reciter.all) {
        expect(r.base, startsWith('https://'));
        expect(r.base, endsWith('/'));
      }
      expect(Reciter.byKey('unknown').key, 'ayman_suwaid');
    });

    test('QRN-10 URLs: SSSAAA per ayah, SSS per surah', () {
      expect(
        ayman.ayahUrl(const AyahRef(2, 255)).toString(),
        '${_ea}Ayman_Sowaid_64kbps/002255.mp3',
      );
      expect(
        children.surahUrl(112).toString(),
        'https://cdn.mp3quran.net/audio/muhammad-minshawi/r3/112.mp3',
      );
    });

    test('QRN-10 a surah opens with the bismillah, except 1 and 9', () {
      final plan = RecitationPlan(meta, ayman);
      final b = plan.start(const AyahRef(2, 1));
      expect(b.isBismillah, isTrue);
      expect(b.url.path, endsWith('/001001.mp3'));
      expect(plan.start(const AyahRef(1, 1)).isBismillah, isFalse);
      expect(plan.start(const AyahRef(9, 1)).isBismillah, isFalse);
      expect(plan.start(const AyahRef(2, 5)).isBismillah, isFalse);
      final first = plan.next(b, times: 0, repeat: 1)!;
      expect(first.ref, const AyahRef(2, 1));
      expect(first.url.path, endsWith('/002001.mp3'));
    });
  });

  group('QRN-11 playback order', () {
    test('QRN-11 ayah by ayah, into the next surah, ending after 114', () {
      final plan = RecitationPlan(meta, ayman);
      Clip at(int s, int a) =>
          Clip(AyahRef(s, a), ayman.ayahUrl(AyahRef(s, a)));
      expect(
        plan.next(at(2, 1), times: 1, repeat: 1)!.ref,
        const AyahRef(2, 2),
      );
      final into3 = plan.next(at(2, 286), times: 1, repeat: 1)!;
      expect(into3.isBismillah, isTrue);
      expect(into3.ref, const AyahRef(3, 1));
      expect(plan.next(at(114, 6), times: 1, repeat: 1), isNull);
      expect(plan.previous(const AyahRef(3, 1)), const AyahRef(2, 286));
      expect(plan.previous(const AyahRef(1, 1)), const AyahRef(1, 1));
    });

    test('QRN-11 a whole-surah reciter plays surah after surah', () {
      final plan = RecitationPlan(meta, children);
      final c = plan.start(const AyahRef(18, 10));
      expect(c.wholeSurah, isTrue);
      expect(c.ref, const AyahRef(18, 1));
      expect(c.url.path, endsWith('/018.mp3'));
      final n = plan.next(c, times: 1, repeat: 5)!;
      expect(n.url.path, endsWith('/019.mp3'), reason: 'no per-ayah repeat');
      expect(plan.following(const AyahRef(18, 1)), const AyahRef(19, 1));
    });
  });

  group('QRN-12 speed, repeat and pause to repeat', () {
    testWidgets('QRN-12 each ayah repeats, then waits as long as it took', (
      tester,
    ) async {
      final audio = FakeAudioEngine()..duration = const Duration(seconds: 4);
      final store = MemoryKeyValueStore();
      final s = RecitationSession(
        engine: () => audio,
        store: () async => store,
      );
      addTearDown(s.dispose);
      await s.setPrefs(
        const RecitationPrefs(repeat: 3, pauseToRepeat: true, speed: 0.5),
      );
      await s.play(meta, const AyahRef(1, 2));
      expect(audio.last.path, endsWith('/001002.mp3'));
      expect(audio.speed, 0.5);
      expect(s.playingAyah, const AyahRef(1, 2));

      audio.finish();
      expect(s.state, PlayerState.waiting);
      // 4 s of audio at half speed took 8 s.
      await tester.pump(const Duration(seconds: 7));
      expect(audio.played, hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(audio.played, hasLength(2));
      expect(audio.last.path, endsWith('/001002.mp3'), reason: 'repeat');

      for (var i = 0; i < 2; i++) {
        audio.finish();
        await tester.pump(const Duration(seconds: 8));
        await tester.pump();
      }
      expect(audio.played, hasLength(4));
      expect(audio.last.path, endsWith('/001003.mp3'));
      expect(s.playingAyah, const AyahRef(1, 3));

      // Settings are kept.
      final again = RecitationSession(
        engine: () => audio,
        store: () async => store,
      );
      addTearDown(again.dispose);
      await again.loadPrefs();
      expect(again.prefs.repeat, 3);
      expect(again.prefs.pauseToRepeat, isTrue);
      expect(again.prefs.speed, 0.5);
    });

    testWidgets('QRN-12 speed, pause, skip and stop', (tester) async {
      final audio = FakeAudioEngine();
      final s = RecitationSession(
        engine: () => audio,
        store: () async => MemoryKeyValueStore(),
      );
      addTearDown(s.dispose);
      await s.play(meta, const AyahRef(18, 10));
      await s.setPrefs(s.prefs.copyWith(speed: 1.25));
      expect(audio.speed, 1.25);
      await s.togglePause();
      expect(audio.paused, isTrue);
      expect(s.isPlaying, isFalse);
      await s.togglePause();
      expect(audio.paused, isFalse);
      await s.skip(1);
      expect(audio.last.path, endsWith('/018011.mp3'));
      await s.skip(-1);
      expect(audio.last.path, endsWith('/018010.mp3'));
      // Switching reciter restarts the same ayah with the new voice.
      await s.setPrefs(s.prefs.copyWith(reciter: 'husary'));
      expect(audio.last.toString(), '${_ea}Husary_128kbps/018010.mp3');
      await s.stop();
      expect(s.active, isFalse);
      expect(s.playingAyah, isNull);
      expect(audio.stops, 1);
    });
  });

  group('QRN-11 one surah', () {
    testWidgets('QRN-11 a surah played alone stops at its end', (tester) async {
      final audio = FakeAudioEngine();
      final s = RecitationSession(
        engine: () => audio,
        store: () async => MemoryKeyValueStore(),
      );
      addTearDown(s.dispose);
      await s.play(meta, const AyahRef(108, 1), surahOnly: true);
      expect(audio.last.path, endsWith('/001001.mp3'), reason: 'bismillah');
      for (var a = 1; a <= 3; a++) {
        audio.finish();
        await tester.pump();
        expect(audio.last.path, endsWith('/10800$a.mp3'));
      }
      audio.finish();
      await tester.pump();
      expect(s.active, isFalse);
      expect(audio.played, hasLength(4), reason: 'nothing from surah 109');
    });
  });

  group('QRN-14 network errors', () {
    testWidgets('QRN-14 a failed clip shows a message; play retries', (
      tester,
    ) async {
      final audio = FakeAudioEngine()..fail = true;
      final s = RecitationSession(
        engine: () => audio,
        store: () async => MemoryKeyValueStore(),
      );
      addTearDown(s.dispose);
      await s.play(meta, const AyahRef(1, 1));
      expect(s.error, isNotNull);
      expect(s.state, PlayerState.paused);
      audio.fail = false;
      await s.togglePause();
      expect(s.error, isNull);
      expect(s.state, PlayerState.playing);
      expect(audio.last.path, endsWith('/001001.mp3'));
    });
  });
  group('QRN-13 lock-screen controls', () {
    test(
      'QRN-13 shows the surah, ayah and reciter; system commands drive it',
      () async {
        final audio = FakeAudioEngine();
        final media = _FakeMedia();
        final s = RecitationSession(
          engine: () => audio,
          store: () async => MemoryKeyValueStore(),
          media: media,
        );
        addTearDown(s.dispose);
        await s.play(meta, const AyahRef(1, 2));
        expect(media.now?.title, 'سورهٔ فاتحه · آیهٔ ۲');
        expect(media.now?.artist, ayman.name);
        expect(media.now?.playing, isTrue);

        media.send(MediaCommand.pause);
        await Future<void>.delayed(Duration.zero);
        expect(audio.paused, isTrue);
        expect(media.now?.playing, isFalse);
        media.send(MediaCommand.play);
        await Future<void>.delayed(Duration.zero);
        expect(audio.paused, isFalse);

        media.send(MediaCommand.next);
        await Future<void>.delayed(Duration.zero);
        expect(audio.last.path, endsWith('/001003.mp3'));
        expect(media.now?.title, 'سورهٔ فاتحه · آیهٔ ۳');
        media.send(MediaCommand.previous);
        await Future<void>.delayed(Duration.zero);
        expect(audio.last.path, endsWith('/001002.mp3'));

        media.send(MediaCommand.stop);
        await Future<void>.delayed(Duration.zero);
        expect(s.active, isFalse);
        expect(media.now, isNull, reason: 'controls cleared');
      },
    );
  });

  group('QRN-15 offline surahs', () {
    late List<Uri> fetched;
    late bool failing;
    late MemoryBlobStore blobs;
    AudioDownloads downloads() => AudioDownloads(
      blobs: Future.value(blobs),
      client: MockClient((req) async {
        fetched.add(req.url);
        return failing
            ? http.Response('', 404)
            : http.Response.bytes(Uint8List.fromList([1, 2, 3]), 200);
      }),
    );
    setUp(() {
      fetched = [];
      failing = false;
      blobs = MemoryBlobStore();
    });

    test('QRN-15 a surah is its bismillah and ayahs, or one file', () {
      final files = RecitationPlan(meta, ayman).files(108);
      expect(files.map(Reciter.fileId), [
        '001001',
        '108001',
        '108002',
        '108003',
      ]);
      expect(RecitationPlan(meta, ayman).files(1), hasLength(7));
      expect(
        RecitationPlan(meta, ayman).files(9).first.path,
        endsWith('/009001.mp3'),
      );
      expect(
        RecitationPlan(meta, children).files(18).single.path,
        endsWith('/018.mp3'),
      );
    });

    test(
      'QRN-15 download, play locally, delete; the bismillah stays while shared',
      () async {
        final d = downloads();
        final progress = <double>[];
        final r = ayman.key;
        await d.download(
          r,
          108,
          RecitationPlan(meta, ayman).files(108),
          onProgress: progress.add,
        );
        expect(fetched, hasLength(4));
        expect(progress.last, 1.0);
        expect(await d.surahs(r), {108});
        expect(
          await d.local(r, ayman.ayahUrl(const AyahRef(108, 2))),
          isNotNull,
        );
        expect(await d.local(r, ayman.ayahUrl(const AyahRef(2, 1))), isNull);

        await d.download(r, 112, RecitationPlan(meta, ayman).files(112));
        expect(
          fetched,
          hasLength(4 + 4),
          reason: 'the bismillah is saved once',
        );
        await d.delete(r, 108, RecitationPlan(meta, ayman).files(108));
        expect(await d.surahs(r), {112});
        expect(await d.local(r, ayman.ayahUrl(const AyahRef(108, 2))), isNull);
        expect(await d.local(r, ayman.ayahUrl(const AyahRef(1, 1))), isNotNull);
        await d.delete(r, 112, RecitationPlan(meta, ayman).files(112));
        expect(await blobs.keys(), isEmpty);
      },
    );

    test('QRN-15 errors and cancel leave nothing marked downloaded', () async {
      final d = downloads();
      failing = true;
      await expectLater(
        d.download(ayman.key, 108, RecitationPlan(meta, ayman).files(108)),
        throwsA(isA<http.ClientException>()),
      );
      expect(await d.surahs(ayman.key), isEmpty);
      failing = false;
      await expectLater(
        d.download(
          ayman.key,
          2,
          RecitationPlan(meta, ayman).files(2),
          cancelled: () => fetched.length >= 8,
        ),
        throwsA(isA<DownloadCancelled>()),
      );
      expect(await d.surahs(ayman.key), isEmpty);
      expect(fetched.length, lessThan(20));
    });

    test(
      'QRN-15 the session downloads with progress and plays offline',
      () async {
        final audio = FakeAudioEngine();
        final s = RecitationSession(
          engine: () => audio,
          store: () async => MemoryKeyValueStore(),
          downloads: downloads(),
        );
        addTearDown(s.dispose);
        await s.loadDownloads();
        expect(s.isDownloaded(108), isFalse);
        final run = s.download(meta, 108);
        expect(s.progressOf(108), isNotNull);
        await run;
        expect(s.progressOf(108), isNull);
        expect(s.isDownloaded(108), isTrue);
        await s.play(meta, const AyahRef(108, 1), surahOnly: true);
        expect(audio.last.scheme, 'memory', reason: 'the saved bismillah');
        audio.finish();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        expect(audio.last.toString(), 'memory:audio.ayman_suwaid.108001');

        failing = true;
        await s.download(meta, 2);
        expect(s.downloadError, isNotNull);
        expect(s.isDownloaded(2), isFalse);

        await s.deleteDownload(meta, 108);
        expect(s.isDownloaded(108), isFalse);
        await s.play(meta, const AyahRef(108, 2));
        expect(audio.last.scheme, 'https');
      },
    );
  });
  group('QRN-11 whole-surah follow', () {
    test(
      'QRN-11 a whole surah follows an estimated ayah by text length',
      () async {
        final text = (await fakeQuranRepository().text()).valueOrNull!;
        final t = SurahTimeline.of(text, 108);
        expect(t.starts, hasLength(3));
        expect(t.starts.first, greaterThan(0), reason: 'the opening first');
        expect(t.ayahAt(0), 1);
        expect(t.ayahAt(0.99), 3);

        final audio = FakeAudioEngine()
          ..duration = const Duration(seconds: 100);
        final s = RecitationSession(
          engine: () => audio,
          store: () async => MemoryKeyValueStore(),
          text: () => text,
        );
        addTearDown(s.dispose);
        await s.setPrefs(const RecitationPrefs(reciter: 'minshawi_children'));
        await s.play(meta, const AyahRef(108, 1));
        expect(s.playingAyah, isNull, reason: 'nothing estimated yet');
        expect(s.label, 'سورهٔ کوثر');
        audio.at(const Duration(seconds: 99));
        expect(s.playingAyah, const AyahRef(108, 3));
        expect(s.label, 'سورهٔ کوثر · حدود آیهٔ ۳');
        audio.at(const Duration(seconds: 1));
        expect(s.playingAyah, const AyahRef(108, 1));

        // Tapping an ayah starts the recording near it.
        await s.play(meta, const AyahRef(108, 3));
        expect(audio.startAt, t.starts[2]);
        expect(s.playingAyah, const AyahRef(108, 3));
      },
    );
  });
}

class _FakeMedia implements MediaControls {
  void Function(MediaCommand)? _on;
  NowPlaying? now;

  void send(MediaCommand c) => _on!(c);

  @override
  void attach(void Function(MediaCommand) onCommand) => _on = onCommand;

  @override
  void show(NowPlaying? now) => this.now = now;
}
