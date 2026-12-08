import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/scene_phase.dart';

class AmbientParticles extends StatefulWidget {
  final ScenePhase phase;
  const AmbientParticles({super.key, this.phase = ScenePhase.noon});

  @override
  State<AmbientParticles> createState() => AmbientParticlesState();
}

class AmbientParticlesState extends State<AmbientParticles>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) => CustomPaint(
        painter: _ParticlesPainter(
          t: _ctrl.value,
          phase: widget.phase,
        ),
      ),
    );
  }
}

class _ParticlesPainter extends CustomPainter {
  final double t;
  final ScenePhase phase;

  _ParticlesPainter({required this.t, required this.phase});

  // Cloud seeds: (baseX, baseY, width, height, speedFactor, yBobFreq)
  static const _clouds = [
    (0.08, 0.06, 220.0, 48.0, 1.0, 1),
    (0.38, 0.09, 280.0, 56.0, 0.8, 2),
    (0.72, 0.05, 200.0, 44.0, 1.2, 1),
    (0.22, 0.14, 180.0, 40.0, 0.9, 2),
    (0.58, 0.12, 240.0, 50.0, 1.1, 1),
    (0.88, 0.08, 210.0, 46.0, 0.7, 2),
  ];

  // Water ripple lines: (xRatio, yRatio, widthRatio, freq, phaseOffset)
  // Confined to the open lake region behind trees and foreground hills
  static const _ripples = [
    (0.26, 0.740, 0.22, 1, 0.0),
    (0.44, 0.750, 0.28, 2, 1.5),
    (0.60, 0.745, 0.22, 1, 3.1),
    (0.32, 0.760, 0.25, 2, 0.8),
    (0.52, 0.755, 0.28, 1, 4.2),
    (0.22, 0.770, 0.20, 1, 5.0),
    (0.42, 0.765, 0.26, 2, 3.7),
    (0.58, 0.770, 0.24, 1, 1.2),
  ];

  // Specular sparkles on water: (xRatio, yRatio, scale, freq, phaseOffset)
  // Kept within open lake surface (x: 0.18 to 0.70, y: 0.73 to 0.78)
  static const _sparkles = [
    (0.62, 0.740, 1.2, 2, 0.0),
    (0.56, 0.750, 1.1, 3, 1.8),
    (0.66, 0.745, 1.3, 2, 3.2),
    (0.48, 0.755, 1.2, 3, 4.6),
    (0.54, 0.765, 1.4, 2, 0.9),
    (0.38, 0.745, 1.0, 4, 2.5),
    (0.44, 0.760, 1.3, 3, 5.3),
    (0.30, 0.755, 1.1, 2, 3.9),
    (0.50, 0.770, 1.2, 3, 1.2),
    (0.24, 0.760, 1.0, 4, 4.1),
    (0.35, 0.768, 1.2, 2, 0.6),
    (0.64, 0.760, 1.1, 3, 2.2),
  ];

  // Floating ambient motes / fireflies: (xBase, yBase, radius, xFreq, yFreq, phase)
  static const _ambientMotes = [
    (0.12, 0.40, 2.5, 1, 2, 0.4),
    (0.28, 0.35, 3.0, 2, 1, 1.8),
    (0.45, 0.48, 2.2, 1, 3, 3.2),
    (0.62, 0.38, 3.5, 2, 2, 4.6),
    (0.78, 0.44, 2.8, 1, 1, 0.9),
    (0.90, 0.32, 2.0, 3, 2, 2.5),
    (0.20, 0.60, 2.4, 2, 1, 5.1),
    (0.35, 0.68, 3.2, 1, 2, 3.6),
    (0.50, 0.62, 2.6, 3, 1, 1.2),
    (0.68, 0.65, 3.0, 1, 3, 4.8),
    (0.85, 0.58, 2.2, 2, 2, 0.3),
  ];

  ({Color main, Color accent, Color glow, Color mote, double brightness}) _phaseColors() {
    switch (phase) {
      case ScenePhase.morning:
        return (
          main: const Color(0xFFFFFFFF),
          accent: const Color(0xFFFFE082),
          glow: const Color(0xFFFFD54F),
          mote: const Color(0xFFFFF9C4),
          brightness: 0.95,
        );
      case ScenePhase.noon:
        return (
          main: const Color(0xFFFFFFFF),
          accent: const Color(0xFFFFF59D),
          glow: const Color(0xFFFFEE58),
          mote: const Color(0xFFFFFDE7),
          brightness: 1.0,
        );
      case ScenePhase.afternoon:
        return (
          main: const Color(0xFFFFF8E1),
          accent: const Color(0xFFFFD54F),
          glow: const Color(0xFFFFB74D),
          mote: const Color(0xFFFFE082),
          brightness: 0.9,
        );
      case ScenePhase.sunset:
        return (
          main: const Color(0xFFFFE0B2),
          accent: const Color(0xFFFFAB40),
          glow: const Color(0xFFFF7043),
          mote: const Color(0xFFFFCC80),
          brightness: 0.85,
        );
      case ScenePhase.dawn:
        return (
          main: const Color(0xFFFFF3E0),
          accent: const Color(0xFFFFCC80),
          glow: const Color(0xFFCE93D8),
          mote: const Color(0xFFF8BBD0),
          brightness: 0.8,
        );
      case ScenePhase.evening:
        return (
          main: const Color(0xFFE0F7FA),
          accent: const Color(0xFFFFE082),
          glow: const Color(0xFF80DEEA),
          mote: const Color(0xFFB2EBF2),
          brightness: 0.75,
        );
      case ScenePhase.night:
      case ScenePhase.midnight:
        return (
          main: const Color(0xFFFFFFFF),
          accent: const Color(0xFFE1F5FE),
          glow: const Color(0xFF81D4FA),
          mote: const Color(0xFFE0F7FA),
          brightness: 0.7,
        );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final conf = _phaseColors();
    final twoPi = math.pi * 2.0;

    // ─────────────────────── 1. Ultra-Soft Drifting Clouds ───────────────────────
    for (int i = 0; i < _clouds.length; i++) {
      final c = _clouds[i];
      final baseX = size.width * c.$1;
      final baseY = size.height * c.$2;
      final w = c.$3;
      final h = c.$4;
      final speedFactor = c.$5;
      final yBobFreq = c.$6;

      // Seamless horizontal wrapping
      final totalWidth = size.width + w + 100;
      final currentX = ((baseX + t * totalWidth * 0.4 * speedFactor) % totalWidth) - (w / 2);
      final currentY = baseY + math.sin(t * twoPi * yBobFreq + i) * 6.0;

      final cloudOpacity = (0.09 + 0.03 * (i % 3)) * conf.brightness;
      final cloudPaint = Paint()
        ..color = Colors.white.withValues(alpha: cloudOpacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

      final rrect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(currentX, currentY), width: w, height: h),
        Radius.circular(h / 2),
      );
      canvas.drawRRect(rrect, cloudPaint);

      // Secondary soft puff bubble for organic look
      final puffRadius = h * 0.7;
      canvas.drawCircle(
        Offset(currentX - w * 0.15, currentY - h * 0.2),
        puffRadius,
        cloudPaint,
      );
      canvas.drawCircle(
        Offset(currentX + w * 0.18, currentY - h * 0.15),
        puffRadius * 0.85,
        cloudPaint,
      );
    }

    // ─────────────────────── 2. Breathing Celestial Sun/Moon Aura ───────────────────────
    final sunColX = size.width * 0.78;
    final lakeCenterY = size.height * 0.79;
    // Buttery smooth cosine pulse
    final glowPulse = 0.82 + 0.18 * (0.5 + 0.5 * math.cos(t * twoPi * 1.0));

    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          conf.glow.withValues(alpha: 0.25 * conf.brightness * glowPulse),
          conf.glow.withValues(alpha: 0.08 * conf.brightness * glowPulse),
          conf.glow.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCenter(
        center: Offset(sunColX, lakeCenterY),
        width: size.width * 0.50,
        height: size.height * 0.22,
      ));

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(sunColX, lakeCenterY),
        width: size.width * 0.50,
        height: size.height * 0.22,
      ),
      glowPaint,
    );

    // ─────────────────────── 3. Silky Smooth Cubic Water Waves ───────────────────────
    final ripplePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < _ripples.length; i++) {
      final r = _ripples[i];
      final rxRatio = r.$1;
      final ryRatio = r.$2;
      final rwRatio = r.$3;
      final freq = r.$4;
      final pOffset = r.$5;

      // Perfectly smooth harmonic oscillation
      final phaseVal = t * twoPi * freq + pOffset;
      final smoothWave = 0.5 + 0.5 * math.sin(phaseVal); // 0.0 .. 1.0
      final waveDrift = math.sin(phaseVal) * (size.width * 0.025);

      final cx = size.width * rxRatio + waveDrift;
      final cy = size.height * ryRatio + math.cos(phaseVal) * 2.2;
      final w = size.width * rwRatio * (0.88 + 0.12 * smoothWave);

      final alpha = (0.18 + 0.55 * smoothWave) * conf.brightness;
      ripplePaint
        ..strokeWidth = (1.2 + 1.2 * smoothWave).clamp(1.0, 2.8)
        ..color = (i % 2 == 0 ? conf.main : conf.accent).withValues(alpha: alpha);

      final leftX = cx - w / 2;
      final rightX = cx + w / 2;
      final waveHeight = 3.8 * math.sin(phaseVal);

      // Silky cubic bezier curve instead of quadratic
      final path = Path()
        ..moveTo(leftX, cy)
        ..cubicTo(
          leftX + w * 0.30, cy - waveHeight,
          leftX + w * 0.70, cy - waveHeight,
          rightX, cy,
        );
      canvas.drawPath(path, ripplePaint);
    }

    // ─────────────────────── 4. Specular Diamond Sparkles & Flares ───────────────────────
    for (int i = 0; i < _sparkles.length; i++) {
      final s = _sparkles[i];
      final sx = size.width * s.$1;
      final sy = size.height * s.$2;
      final scale = s.$3;
      final freq = s.$4;
      final pOffset = s.$5;

      final rawSine = math.sin(t * twoPi * freq + pOffset);
      if (rawSine <= 0) continue;

      // Sharp smooth bell curve: sin(x)^4
      final sparkVal = math.pow(rawSine, 4.0).toDouble();
      if (sparkVal < 0.04) continue;

      final sparkAlpha = (sparkVal * conf.brightness).clamp(0.0, 1.0);
      final sparkColor = (i % 3 == 0 ? conf.accent : conf.main).withValues(alpha: sparkAlpha);
      final r = (2.2 * scale * sparkVal).clamp(0.5, 5.5);

      // Inner Core
      canvas.drawCircle(Offset(sx, sy), r * 0.75, Paint()..color = sparkColor);

      // Soft Glow Aura
      canvas.drawCircle(
        Offset(sx, sy),
        r * 2.5,
        Paint()..color = conf.glow.withValues(alpha: 0.32 * sparkAlpha),
      );

      // 4-Point Star Flare
      if (sparkVal > 0.30) {
        final flarePaint = Paint()
          ..color = conf.main.withValues(alpha: (sparkAlpha * 0.90).clamp(0.0, 1.0))
          ..strokeWidth = 1.2 * scale
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;

        final flareLen = r * 3.4;
        canvas.drawLine(Offset(sx - flareLen, sy), Offset(sx + flareLen, sy), flarePaint);
        canvas.drawLine(Offset(sx, sy - flareLen * 0.55), Offset(sx, sy + flareLen * 0.55), flarePaint);
      }
    }

    // ─────────────────────── 5. Swift-Style Floating Ambient Light Motes ───────────────────────
    for (int i = 0; i < _ambientMotes.length; i++) {
      final m = _ambientMotes[i];
      final xBase = m.$1 * size.width;
      final yBase = m.$2 * size.height;
      final r = m.$3;
      final xFreq = m.$4;
      final yFreq = m.$5;
      final phaseOff = m.$6;

      final mx = xBase + math.sin(t * twoPi * xFreq + phaseOff) * 35.0;
      final my = yBase + math.cos(t * twoPi * yFreq + phaseOff * 1.5) * 22.0;
      final motePulse = 0.4 + 0.6 * (0.5 + 0.5 * math.sin(t * twoPi * (xFreq + yFreq) + phaseOff));
      final moteAlpha = (0.25 + 0.50 * motePulse) * conf.brightness;

      final motePaint = Paint()
        ..color = conf.mote.withValues(alpha: moteAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);

      canvas.drawCircle(Offset(mx, my), r * (0.8 + 0.3 * motePulse), motePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlesPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.phase != phase;
}
