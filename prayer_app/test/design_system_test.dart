import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/core/scene_phase.dart';
import 'package:prayer_app/ui/background/scene_backdrop.dart';
import 'package:prayer_app/ui/design/design_system.dart';

void main() {
  test('AppColors.of picks the right scheme and lerps', () {
    expect(AppColors.of(true), same(AppColors.dark));
    expect(AppColors.of(false), same(AppColors.light));
    final mid = AppColors.dark.lerp(AppColors.light, 1.0);
    expect(mid.textPrimary, AppColors.light.textPrimary);
  });

  test('every scene phase has an atmosphere tint', () {
    for (final p in ScenePhase.values) {
      expect(SceneAtmosphere.tint(p).a, 1.0);
    }
  });

  testWidgets('AppTheme exposes colours via context.colors', (tester) async {
    late AppColors seen;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(isDark: false),
      home: Builder(builder: (context) {
        seen = context.colors;
        return const SizedBox();
      }),
    ));
    expect(seen.textPrimary, AppColors.light.textPrimary);
  });

  for (final isDark in [true, false]) {
    testWidgets('SceneBackdrop renders and reacts to scroll (isDark=$isDark)', (tester) async {
      final sc = ScrollController();
      await tester.pumpWidget(MaterialApp(
        home: Stack(children: [
          Positioned.fill(
            child: SceneBackdrop(
              phase: ScenePhase.sunset,
              isDark: isDark,
              now: DateTime(2026, 1, 1, 18),
              scrollController: sc,
            ),
          ),
          ListView(controller: sc, children: const [SizedBox(height: 3000)]),
        ]),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      sc.jumpTo(400);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(SceneBackdrop), findsOneWidget);
      expect(tester.takeException(), isNull);
      sc.dispose();
    });
  }
}
