import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../core/scene_phase.dart';
import '../../core/weather_codes.dart';
import '../design/design_system.dart';
import 'landscape_svg.dart';
import 'season.dart';
import 'weather_layer.dart';

/// Full-screen scene behind the dashboard:
///
/// 1. Landscape (sky, sun/moon, terrain, particles) with gentle scroll parallax.
/// 2. Atmosphere scrim — a phase-tinted vertical gradient that keeps the sky
///    clear at the top and gives cards a calm, legible base lower down.
///    It deepens slightly as you scroll so content takes focus.
/// 3. Soft edge vignette.
/// 4. Fine static grain to kill gradient banding.
class SceneBackdrop extends StatelessWidget {
  final ScenePhase phase;
  final bool isDark;
  final DateTime now;
  final Map<String, dynamic>? prayerTimes;
  final int? hijriDay;
  final ScrollController? scrollController;
  final Season season;
  final SkyCondition condition;

  /// Widget that rain and snow land on (the first card).
  final GlobalKey? weatherObstacleKey;

  const SceneBackdrop({
    super.key,
    required this.phase,
    required this.isDark,
    required this.now,
    this.prayerTimes,
    this.hijriDay,
    this.scrollController,
    this.season = Season.spring,
    this.condition = SkyCondition.clear,
    this.weatherObstacleKey,
  });

  /// Grey-out over the landscape for heavy skies.
  static Color _weatherDim(SkyCondition c) => switch (c) {
    SkyCondition.clear || SkyCondition.partlyCloudy => const Color(0x00000000),
    SkyCondition.overcast => const Color(0x2E64748B),
    SkyCondition.drizzle => const Color(0x3364748B),
    SkyCondition.rain => const Color(0x47475569),
    SkyCondition.storm => const Color(0x6B1E293B),
    SkyCondition.fog => const Color(0x40CBD5E1),
    SkyCondition.snow => const Color(0x2EE2E8F0),
  };

  /// Scroll distance over which parallax/scrim reach their max.
  static const double _scrollRange = 420;
  static const double _maxParallax = 40;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final c = AppColors.of(isDark);
    final tint = Color.lerp(c.scrim, SceneAtmosphere.tint(phase), isDark ? 0.45 : 0.18)!;

    final landscape = RepaintBoundary(
      child: LandscapeSvg(
        phase: phase,
        now: now,
        prayerTimes: prayerTimes,
        hijriDay: hijriDay,
        season: season,
        condition: condition,
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: isDark ? Palette.slate950 : Palette.slate100),
        if (scrollController == null || reduceMotion)
          landscape
        else
          ListenableBuilder(
            listenable: scrollController!,
            child: landscape,
            builder: (context, child) {
              final p = _progress(scrollController!);
              final h = MediaQuery.sizeOf(context).height;
              // Scale overhang (4% of height per side) always covers the shift.
              final shift = p * math.min(_maxParallax, 0.04 * h);
              return Transform.translate(
                offset: Offset(0, -shift),
                child: Transform.scale(scale: 1.0 + p * 0.08, child: child),
              );
            },
          ),
        IgnorePointer(
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: _weatherDim(condition)),
            duration: Motion.scene,
            builder: (context, color, _) => ColoredBox(color: color ?? Colors.transparent),
          ),
        ),
        // Atmosphere: animate tint across phase / theme changes.
        TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: tint),
          duration: Motion.scene,
          curve: Motion.emphasized,
          builder: (context, color, _) {
            final base = color ?? tint;
            if (scrollController == null) {
              return _Atmosphere(color: base, isDark: isDark, progress: 0);
            }
            return ListenableBuilder(
              listenable: scrollController!,
              builder: (context, _) => _Atmosphere(color: base, isDark: isDark, progress: _progress(scrollController!)),
            );
          },
        ),
        IgnorePointer(
          child: AnimatedContainer(
            duration: Motion.base,
            curve: Motion.standard,
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.2),
                radius: 1.15,
                colors: [
                  Colors.transparent,
                  (isDark ? Palette.black : Palette.slate900).withValues(alpha: isDark ? 0.42 : 0.10),
                ],
                stops: const [0.55, 1.0],
              ),
            ),
          ),
        ),
        WeatherLayer(condition: condition, obstacleKey: weatherObstacleKey, follow: scrollController),
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(painter: _GrainPainter(isDark: isDark)),
          ),
        ),
      ],
    );
  }

  static double _progress(ScrollController sc) {
    if (!sc.hasClients) return 0;
    return (sc.offset / _scrollRange).clamp(0.0, 1.0);
  }
}

class _Atmosphere extends StatelessWidget {
  final Color color;
  final bool isDark;
  final double progress;

  const _Atmosphere({required this.color, required this.isDark, required this.progress});

  @override
  Widget build(BuildContext context) {
    // Opacity at top / middle / bottom. Top stays nearly clear to show the sky.
    final top = (isDark ? 0.05 : 0.0) + progress * 0.30;
    final mid = (isDark ? 0.38 : 0.22) + progress * 0.22;
    final bottom = (isDark ? 0.72 : 0.55) + progress * 0.12;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.28, 0.55, 1.0],
            colors: [
              color.withValues(alpha: top),
              color.withValues(alpha: top + (mid - top) * 0.35),
              color.withValues(alpha: mid),
              color.withValues(alpha: bottom.clamp(0.0, 1.0)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Static film grain. Painted once per size; repaints only on theme change.
class _GrainPainter extends CustomPainter {
  final bool isDark;
  _GrainPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rnd = math.Random(7);
    final count = (size.width * size.height / 70).clamp(0, 60000).toInt();
    final light = Float32List(count);
    final dark = Float32List(count);
    var li = 0, di = 0;
    for (var i = 0; i < count ~/ 2; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height;
      if (rnd.nextBool()) {
        light[li++] = x;
        light[li++] = y;
      } else {
        dark[di++] = x;
        dark[di++] = y;
      }
    }
    final pLight = Paint()
      ..color = Colors.white.withValues(alpha: isDark ? 0.035 : 0.05)
      ..strokeWidth = 1;
    final pDark = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.06 : 0.025)
      ..strokeWidth = 1;
    canvas.drawRawPoints(ui.PointMode.points, Float32List.sublistView(light, 0, li), pLight);
    canvas.drawRawPoints(ui.PointMode.points, Float32List.sublistView(dark, 0, di), pDark);
  }

  @override
  bool shouldRepaint(_GrainPainter old) => old.isDark != isDark;
}
