// Spec 000 §5.2 Listening: reciters (QRN-10), playback order (QRN-11),
// speed, repeat and pause (QRN-12), and errors (QRN-14).
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/app/recitation_session.dart';
import 'package:prayer_app/core/quran/quran.dart';
import 'package:prayer_app/core/quran/recitation.dart';
import 'package:prayer_app/data/kv_store.dart';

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
}
