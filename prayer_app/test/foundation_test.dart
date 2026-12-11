import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/core/result.dart';
import 'package:prayer_app/data/kv_store.dart';
import 'package:prayer_app/ui/design/design_system.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Spec 000, milestone M0: storage, motion and type foundations.
void main() {
  // ─────────────────────────── KeyValueStore ───────────────────────────
  final stores = <String, Future<KeyValueStore> Function()>{
    'memory': () async => MemoryKeyValueStore(),
    'shared_preferences': () async {
      SharedPreferences.setMockInitialValues({});
      return SharedPrefsKeyValueStore(await SharedPreferences.getInstance());
    },
  };

  for (final e in stores.entries) {
    group('${e.key} store', () {
      test('KV-01 round-trips JSON, removes, and lists keys by prefix', () async {
        final kv = await e.value();
        expect(await kv.getJson('bookmarks'), isA<Ok<Object?>>());
        expect((await kv.getJson('bookmarks')).valueOrNull, isNull);

        await kv.setJson('bookmarks', {'ayah': ['2:255']}, version: 1);
        await kv.setJson('muhasaba/2026-12-10', {'istighfar': 3}, version: 1);
        await kv.setJson('muhasaba/2026-12-11', {'hamd': 1}, version: 1);

        expect((await kv.getJson('bookmarks', version: 1)).valueOrNull, {
          'ayah': ['2:255'],
        });
        expect(await kv.keys('muhasaba/'), [
          'muhasaba/2026-12-10',
          'muhasaba/2026-12-11',
        ]);

        await kv.remove('muhasaba/2026-12-10');
        expect(await kv.keys('muhasaba/'), ['muhasaba/2026-12-11']);
      });

      test('KV-02 a value written with another version reads as null', () async {
        final kv = await e.value();
        await kv.setJson('habits', [1, 2], version: 1);
        expect((await kv.getJson('habits', version: 2)).valueOrNull, isNull);
        expect((await kv.getJson('habits', version: 1)).valueOrNull, [1, 2]);
      });

      test('KV-03 a corrupt value is a failure and is removed', () async {
        final kv = await e.value();
        await kv.debugWriteRaw('broken', '{not json');
        final r = await kv.getJson('broken');
        expect(r, isA<Failure<Object?>>());
        expect((r as Failure).reason, contains('broken'));
        expect(await kv.keys('broken'), isEmpty, reason: 'removed after failing');
      });
    });
  }

  test('KV-01 store keys are namespaced away from legacy settings', () async {
    SharedPreferences.setMockInitialValues({'app_settings_v2': '{}'});
    final kv = SharedPrefsKeyValueStore(await SharedPreferences.getInstance());
    expect(await kv.keys(''), isEmpty, reason: 'legacy keys are not ours');
    await kv.setJson('x', 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), containsAll(['app_settings_v2', 'kv.x']));
  });

  // ────────────────────────────── Motion ───────────────────────────────
  group('Motion patterns', () {
    test('MOT-04 every pattern from the spec exists with a duration, curve and reduced variant', () {
      final names = {for (final p in Motion.patterns) p.name};
      expect(names, {
        'fadeThrough',
        'sharedAxisX',
        'containerTransform',
        'hero',
        'sheet',
        'carousel',
        'listInsert',
        'press',
        'count',
        'toggle',
      });
      for (final p in Motion.patterns) {
        expect(p.duration, greaterThan(Duration.zero), reason: p.name);
        expect(p.reduced.duration, lessThanOrEqualTo(Motion.reducedDuration), reason: p.name);
      }
      expect(Motion.fadeThrough.duration, const Duration(milliseconds: 300));
      expect(Motion.sharedAxisX.curve, Motion.emphasized);
      expect(Motion.containerTransform.duration, const Duration(milliseconds: 400));
      expect(Motion.press.duration, Motion.pressDuration);
      expect(Motion.sheetSpring.stiffness, 400);
      expect(Motion.sheetSpring.damping, 38);
    });

    testWidgets('MOT-01 reduce-motion swaps every pattern for a short cross-fade', (tester) async {
      late MotionPattern normal, reduced;
      await tester.pumpWidget(
        Builder(builder: (context) {
          normal = Motion.of(context, Motion.sharedAxisX);
          return MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(builder: (context) {
              reduced = Motion.of(context, Motion.sharedAxisX);
              return const SizedBox();
            }),
          );
        }),
      );
      expect(normal, same(Motion.sharedAxisX));
      expect(reduced.duration, Motion.reducedDuration);
      expect(reduced.isCrossFade, isTrue);
    });

    test('MOT-04 legacy duration tokens keep their values', () {
      expect(Motion.fast, const Duration(milliseconds: 200));
      expect(Motion.base, const Duration(milliseconds: 300));
      expect(Motion.standard, Curves.easeOutCubic);
    });
  });

  // ─────────────────────────────── Type ────────────────────────────────
  group('Type and tokens', () {
    test('TYPE-01 Quran, Arabic and translation styles with generous line height', () {
      expect(AppText.quran(1).fontSize, 22);
      expect(AppText.quran(1).height, 2.1);
      expect(AppText.quran(1.5).fontSize, 33);
      expect(AppText.quran(9).fontSize, 22 * 1.6, reason: 'scale clamps at 1.6');
      expect(AppText.quran(0.1).fontSize, 22 * 0.8, reason: 'scale clamps at 0.8');
      expect(AppText.arabic.fontSize, 18);
      expect(AppText.arabic.height, 2.1);
      expect(AppText.reading.fontSize, 15);
      expect(AppText.reading.height, 1.9);
      expect(AppText.reading.fontWeight, FontWeight.w400);
    });

    test('TYPE-02 ayah highlight role in both themes, and nav bar height', () {
      for (final c in [AppColors.dark, AppColors.light]) {
        expect(c.ayahHighlight.a, closeTo(0.14, 0.01));
        expect(c.ayahHighlight.withValues(alpha: 1), c.accent.withValues(alpha: 1));
      }
      expect(Space.navBar, 64);
    });
  });
}
