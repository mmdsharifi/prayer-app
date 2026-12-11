import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A single confetti piece in the completion celebration.
class ConfettiParticle {
  final double x;
  final double y;
  final double vx;
  final double vy;
  final double size;
  final Color color;
  final double rotation;
  final double vRot;
  final bool isCircle;

  ConfettiParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.rotation,
    required this.vRot,
    required this.isCircle,
  });
}

/// Paints a list of [ConfettiParticle]s for a given animation progress.
class ConfettiPainter extends CustomPainter {
  final List<ConfettiParticle> particles;
  final double progress;

  ConfettiPainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1.0) return;

    final paint = Paint()..style = PaintingStyle.fill;
    final opacity = (1.0 - progress).clamp(0.0, 1.0);

    for (final p in particles) {
      // Physical motion: initial burst + gravity + horizontal drift
      final t = progress * 2.2;
      final currentX =
          size.width / 2 + (p.vx * t * 140) + math.sin(t * 4 + p.rotation) * 15;
      final currentY =
          size.height * 0.28 + (p.vy * t * 110) + (0.5 * 380 * t * t);
      final currentRot = p.rotation + p.vRot * progress * 6;

      if (currentY > size.height + 40 ||
          currentX < -40 ||
          currentX > size.width + 40) {
        continue;
      }

      paint.color = p.color.withValues(alpha: opacity * 0.92);

      canvas.save();
      canvas.translate(currentX, currentY);
      canvas.rotate(currentRot);

      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        final rect = Rect.fromCenter(
          center: Offset.zero,
          width: p.size * 1.4,
          height: p.size * 0.75,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2)),
          paint,
        );
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
