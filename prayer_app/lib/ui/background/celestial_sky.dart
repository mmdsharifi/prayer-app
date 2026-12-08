import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/celestial_math.dart';
import '../../core/scene_phase.dart';

class DynamicCelestialSky extends StatefulWidget {
  final ScenePhase phase;
  final DateTime now;
  final Map<String, dynamic> prayerTimes;
  final int hijriDay;

  const DynamicCelestialSky({
    super.key,
    required this.phase,
    required this.now,
    required this.prayerTimes,
    required this.hijriDay,
  });

  @override
  State<DynamicCelestialSky> createState() => _DynamicCelestialSkyState();
}

class _DynamicCelestialSkyState extends State<DynamicCelestialSky>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    // 6-second slow breathing sine pulse for atmospheric corona
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final position = CelestialTrajectoryCalculator.calculate(
      now: widget.now,
      prayerTimes: widget.prayerTimes,
      hijriDay: widget.hijriDay,
    );

    final moonPhase = MoonPhaseCalculator.calculate(widget.hijriDay);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, child) {
          return CustomPaint(
            size: Size.infinite,
            painter: CelestialPainter(
              position: position,
              moonPhase: moonPhase,
              pulse: _pulseController.value,
              phase: widget.phase,
            ),
          );
        },
      ),
    );
  }
}

class CelestialPainter extends CustomPainter {
  final CelestialPosition position;
  final MoonPhaseInfo moonPhase;
  final double pulse;
  final ScenePhase phase;

  CelestialPainter({
    required this.position,
    required this.moonPhase,
    required this.pulse,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!position.isVisible || size.width <= 0 || size.height <= 0) return;

    final cx = size.width * position.x;
    final cy = size.height * position.y;
    final center = Offset(cx, cy);
    final r = position.radius;

    // Breathing pulse calculation: smoothly interpolates size and opacity
    final pulseScale = 1.0 + (0.08 * sin(pulse * pi));
    final pulseOpacity = 0.85 + (0.15 * cos(pulse * pi));

    if (position.isSun) {
      _paintSun(canvas, center, r, pulseScale, pulseOpacity);
    } else {
      _paintMoon(canvas, center, r, pulseScale, pulseOpacity);
    }
  }

  void _paintSun(Canvas canvas, Offset center, double r, double pulseScale, double pulseOpacity) {
    // 1. Layer 1: Broad Atmospheric Corona Glow
    final broadGlowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          position.glowColor.withValues(alpha: (0.28 * pulseOpacity).clamp(0.0, 1.0)),
          position.glowColor.withValues(alpha: (0.12 * pulseOpacity).clamp(0.0, 1.0)),
          position.glowColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: r * 2.8 * pulseScale));

    canvas.drawCircle(center, r * 2.8 * pulseScale, broadGlowPaint);

    // 2. Layer 2: Radiant Inner Corona Ring
    final innerCoronaPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          position.primaryColor.withValues(alpha: (0.45 * pulseOpacity).clamp(0.0, 1.0)),
          position.primaryColor.withValues(alpha: (0.18 * pulseOpacity).clamp(0.0, 1.0)),
          position.primaryColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.65, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: r * 1.85 * pulseScale));

    canvas.drawCircle(center, r * 1.85 * pulseScale, innerCoronaPaint);

    // 3. Layer 3: Solid Solar Disc with Radiant Shading
    final sunDiscPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.2, -0.2),
        colors: [
          Colors.white,
          position.primaryColor,
          position.glowColor,
        ],
        stops: const [0.0, 0.60, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: r));

    canvas.drawCircle(center, r, sunDiscPaint);

    // 4. Layer 4: Brilliant White-Hot Solar Core
    final corePaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.95),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: r * 0.60));

    canvas.drawCircle(center, r * 0.60, corePaint);
  }

  void _paintMoon(Canvas canvas, Offset center, double r, double pulseScale, double pulseOpacity) {
    // 1. Layer 1: Soft Silver-Blue Moonlight Aura
    final moonlightPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          position.glowColor.withValues(alpha: (0.24 * pulseOpacity).clamp(0.0, 1.0)),
          position.glowColor.withValues(alpha: (0.08 * pulseOpacity).clamp(0.0, 1.0)),
          position.glowColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.50, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: r * 2.5 * pulseScale));

    canvas.drawCircle(center, r * 2.5 * pulseScale, moonlightPaint);

    // 2. Layer 2: Moon Base Disc
    final moonBasePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.25, -0.25),
        colors: [
          const Color(0xFFFFFFFF),
          const Color(0xFFE2E8F0),
          const Color(0xFFCBD5E1),
        ],
        stops: const [0.0, 0.65, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: r));

    if (moonPhase.isFullMoon) {
      // Full Moon: Draw Complete Disc with subtle maria (craters)
      canvas.drawCircle(center, r, moonBasePaint);

      // Subtle Crater Textures
      final craterPaint = Paint()
        ..color = const Color(0xFF94A3B8).withValues(alpha: 0.22)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(center + Offset(-r * 0.25, -r * 0.15), r * 0.22, craterPaint);
      canvas.drawCircle(center + Offset(r * 0.28, r * 0.20), r * 0.18, craterPaint);
      canvas.drawCircle(center + Offset(r * 0.05, r * 0.35), r * 0.14, craterPaint);
    } else {
      // Crescent or Quarter: Mask with dark shadow based on Hijri Day
      canvas.save();
      final moonClipPath = Path()
        ..addOval(Rect.fromCircle(center: center, radius: r));
      canvas.clipPath(moonClipPath);

      // Draw Illuminated base
      canvas.drawCircle(center, r, moonBasePaint);

      // Draw Shadow Disc to create Crescent/Quarter shape
      final shadowOffsetFactor = moonPhase.shadowOffset; // -1 to 1
      final shadowCenterX = center.dx + (r * 1.15 * shadowOffsetFactor);
      final shadowCenter = Offset(shadowCenterX, center.dy);

      final shadowPaint = Paint()
        ..color = const Color(0xFF0F172A).withValues(alpha: 0.88)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(shadowCenter, r * 0.95, shadowPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CelestialPainter oldDelegate) {
    return oldDelegate.pulse != pulse ||
        oldDelegate.position.x != position.x ||
        oldDelegate.position.y != position.y ||
        oldDelegate.position.isSun != position.isSun ||
        oldDelegate.moonPhase.hijriDay != moonPhase.hijriDay;
  }
}
