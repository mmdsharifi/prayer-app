import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/scene_phase.dart';
import '../../core/weather_codes.dart';
import 'season.dart';

/// Which depth slice of the ambient effects to paint, so each sits in the
/// right place between the landscape layers.
enum AmbientLayer {
  /// Clouds, behind the mountains.
  sky,

  /// Fog banks, lake ripples / rain rings and glints: over the lake, behind
  /// the near trees.
  water,

  /// Fireflies and pollen, in front of everything.
  front,
}

/// Slow ambient life over the landscape: drifting clouds (density from the
/// weather), fog banks, lake ripples or rain rings, sun glints and
/// fireflies / pollen.
///
/// Cheap by design: no blur mask filters; soft shapes use radial gradient
/// shaders built once at unit size and placed with canvas transforms.
/// Soft white disc of radius 1 at the origin; scale/translate to place it.
final Paint _puff = Paint()
  ..shader = const RadialGradient(
    colors: [Color(0xFFFFFFFF), Color(0xB3FFFFFF), Color(0x00FFFFFF)],
    stops: [0.0, 0.45, 1.0],
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1));

/// Vertical soft band, unit square (0..1), opaque in the middle.
final Paint _band = Paint()
  ..shader = const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
  ).createShader(const Rect.fromLTWH(0, 0, 1, 1));

class AmbientPainter extends CustomPainter {
  final double seconds;
  final AmbientLayer layer;
  final ScenePhase phase;
  final Season season;
  final SkyCondition condition;

  AmbientPainter({
    required this.seconds,
    required this.layer,
    required this.phase,
    required this.season,
    required this.condition,
  });

  static const _twoPi = math.pi * 2;

  bool get _night => phase == ScenePhase.night || phase == ScenePhase.midnight || phase == ScenePhase.evening;
  bool get _wet =>
      condition == SkyCondition.rain || condition == SkyCondition.drizzle || condition == SkyCondition.storm;
  bool get _grey => _wet || condition == SkyCondition.overcast || condition == SkyCondition.snow;

  Color get _cloudTint => switch (phase) {
    ScenePhase.dawn => const Color(0xFFF9D5E5),
    ScenePhase.sunset => const Color(0xFFFFD0A8),
    ScenePhase.afternoon => const Color(0xFFFFF4E0),
    ScenePhase.evening => const Color(0xFF8B87B8),
    ScenePhase.night || ScenePhase.midnight => const Color(0xFF475569),
    _ => Colors.white,
  };

  // Cloud cover: (count, opacity, scale).
  (int, double, double) get _cover => switch (condition) {
    SkyCondition.clear => (3, 0.16, 0.8),
    SkyCondition.partlyCloudy => (7, 0.34, 1.0),
    SkyCondition.fog => (4, 0.2, 1.1),
    SkyCondition.snow => (9, 0.42, 1.25),
    SkyCondition.drizzle || SkyCondition.overcast => (10, 0.45, 1.3),
    SkyCondition.rain || SkyCondition.storm => (11, 0.55, 1.4),
  };

  /// Maps landscape SVG coordinates (1200×700, BoxFit.cover) to the canvas.
  static Offset _vb(Size size, double x, double y) {
    final s = math.max(size.width / 1200, size.height / 700);
    return Offset((size.width - 1200 * s) / 2 + x * s, (size.height - 700 * s) / 2 + y * s);
  }

  static double _vbScale(Size size) => math.max(size.width / 1200, size.height / 700);

  /// Deterministic 0..1 noise.
  static double _h(int i, [int salt = 0]) {
    final v = math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  void _drawPuff(Canvas canvas, Offset c, double rx, double ry, Color color) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(rx, ry);
    _puff.color = color; // alpha modulates the shader
    canvas.drawCircle(Offset.zero, 1, _puff);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    switch (layer) {
      case AmbientLayer.sky:
        _clouds(canvas, size);
      case AmbientLayer.water:
        if (condition == SkyCondition.fog) _fog(canvas, size);
        if (season == Season.winter) return; // frozen lake
        if (_wet) {
          _rainRings(canvas, size);
        } else {
          _ripples(canvas, size);
          if (!_grey && !_night) _glints(canvas, size);
        }
      case AmbientLayer.front:
        if (!_grey && condition != SkyCondition.fog) _motes(canvas, size);
    }
  }

  void _clouds(Canvas canvas, Size size) {
    final (count, opacity, scale) = _cover;
    var tint = _cloudTint;
    if (_grey) tint = Color.lerp(tint, const Color(0xFF64748B), _night ? 0.3 : 0.45)!;
    final unit = math.min(size.width, 700.0) * 0.32 * scale;
    for (var i = 0; i < count; i++) {
      final w = unit * (0.7 + 0.6 * _h(i, 1));
      final speed = 4 + 6 * _h(i, 2); // px per second
      final span = size.width + w * 2;
      final x = ((_h(i, 3) * span + seconds * speed) % span) - w;
      // Higher clouds are smaller and fainter; heavy cover sits lower and wider.
      final y = size.height * (0.03 + (_grey ? 0.3 : 0.24) * _h(i, 4)) + math.sin(seconds * 0.05 + i) * 3;
      final a = opacity * (0.6 + 0.4 * _h(i, 5));
      final lobes = 3 + (_h(i, 6) * 3).floor();
      for (var j = 0; j < lobes; j++) {
        final f = lobes == 1 ? 0.5 : j / (lobes - 1);
        final lx = x + (f - 0.5) * w;
        final bulge = math.sin(f * math.pi); // taller in the middle
        final r = w * (0.22 + 0.18 * bulge) * (0.85 + 0.3 * _h(i * 7 + j, 7));
        _drawPuff(canvas, Offset(lx, y - r * 0.25 * bulge), r, r * 0.62, tint.withValues(alpha: a));
      }
      // Flat, slightly darker base.
      _drawPuff(
        canvas,
        Offset(x, y + w * 0.06),
        w * 0.62,
        w * 0.1,
        Color.lerp(tint, const Color(0xFF334155), 0.2)!.withValues(alpha: a * 0.7),
      );
    }
  }

  void _fog(Canvas canvas, Size size) {
    final color = _night ? const Color(0xFF94A3B8) : const Color(0xFFE2E8F0);
    for (var i = 0; i < 4; i++) {
      final top = _vb(size, 0, 380 + i * 55.0).dy;
      final h = 60 * _vbScale(size) * (1 + 0.3 * _h(i, 9));
      final drift = math.sin(seconds * 0.04 + i * 1.7) * size.width * 0.04;
      canvas.save();
      canvas.translate(-size.width * 0.1 + drift, top);
      canvas.scale(size.width * 1.2, h);
      _band.color = color.withValues(alpha: 0.35 + 0.1 * math.sin(seconds * 0.07 + i));
      canvas.drawRect(const Rect.fromLTWH(0, 0, 1, 1), _band);
      canvas.restore();
    }
  }

  void _ripples(Canvas canvas, Size size) {
    final s = _vbScale(size);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.0, 1.1 * s);
    final base = _night ? const Color(0xFFCBD5E1) : Colors.white;
    for (var i = 0; i < 14; i++) {
      final ph = seconds * (0.35 + 0.25 * _h(i, 11)) + _h(i, 12) * _twoPi;
      final c = _vb(size, 260 + 680 * _h(i, 13), 512 + 46 * _h(i, 14));
      final w = (30 + 70 * _h(i, 15)) * s * (0.85 + 0.15 * math.sin(ph));
      final dx = math.sin(ph * 0.5) * 6 * s;
      final wave = 1.6 * s * math.sin(ph);
      paint.color = base.withValues(alpha: (_night ? 0.12 : 0.2) * (0.5 + 0.5 * math.sin(ph)));
      final l = c.dx + dx - w / 2;
      canvas.drawPath(
        Path()
          ..moveTo(l, c.dy)
          ..cubicTo(l + w * 0.3, c.dy - wave, l + w * 0.7, c.dy - wave, l + w, c.dy),
        paint,
      );
    }
  }

  void _rainRings(Canvas canvas, Size size) {
    final s = _vbScale(size);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, 0.9 * s);
    final heavy = condition != SkyCondition.drizzle;
    final n = heavy ? 26 : 12;
    for (var i = 0; i < n; i++) {
      const life = 1.2;
      final cycle = seconds / life + _h(i, 21);
      final k = cycle.floor();
      final p = cycle - k;
      final c = _vb(size, 60 + 1080 * _h(i * 31 + k, 22), 508 + 52 * _h(i * 17 + k, 23));
      final r = (2 + 12 * p) * s;
      paint.color = Colors.white.withValues(alpha: 0.35 * (1 - p));
      canvas.drawOval(Rect.fromCenter(center: c, width: r * 2, height: r * 0.5), paint);
    }
  }

  void _glints(Canvas canvas, Size size) {
    final s = _vbScale(size);
    final warm = phase == ScenePhase.sunset || phase == ScenePhase.dawn || phase == ScenePhase.afternoon;
    final color = warm ? const Color(0xFFFFE0B2) : Colors.white;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.0, 1.2 * s);
    for (var i = 0; i < 12; i++) {
      final raw = math.sin(seconds * (1.2 + _h(i, 31)) + _h(i, 32) * _twoPi);
      if (raw <= 0.55) continue;
      final v = (raw - 0.55) / 0.45;
      final c = _vb(size, 300 + 600 * _h(i, 33), 510 + 44 * _h(i, 34));
      final len = (3 + 7 * v) * s;
      paint.color = color.withValues(alpha: 0.85 * v);
      canvas.drawLine(c.translate(-len, 0), c.translate(len, 0), paint);
      _drawPuff(canvas, c, len * 0.8, len * 0.5, color.withValues(alpha: 0.35 * v));
    }
  }

  void _motes(Canvas canvas, Size size) {
    // Fireflies on warm evenings, pollen on spring/summer days.
    if (season == Season.winter) return;
    final fireflies = _night && season != Season.autumn;
    final pollen = !_night && (season == Season.spring || season == Season.summer);
    if (!fireflies && !pollen) return;
    final s = _vbScale(size);
    final color = fireflies ? const Color(0xFFE6F59A) : const Color(0xFFFFF8E1);
    final n = fireflies ? 14 : 8;
    for (var i = 0; i < n; i++) {
      final ph = _h(i, 41) * _twoPi;
      final base = _vb(size, 200 + 800 * _h(i, 42), fireflies ? 560 + 110 * _h(i, 43) : 300 + 300 * _h(i, 43));
      final p = Offset(
        base.dx + math.sin(seconds * 0.23 + ph) * 28 * s,
        base.dy + math.cos(seconds * 0.31 + ph * 1.3) * 14 * s,
      );
      final pulse = fireflies
          ? math.max(0.0, math.sin(seconds * (0.6 + 0.5 * _h(i, 44)) + ph))
          : 0.5 + 0.5 * math.sin(seconds * 0.4 + ph);
      if (pulse < 0.05) continue;
      final r = (fireflies ? 2.2 : 1.4) * s;
      _drawPuff(canvas, p, r * 4, r * 4, color.withValues(alpha: (fireflies ? 0.35 : 0.18) * pulse));
      canvas.drawCircle(p, r * 0.6, Paint()..color = color.withValues(alpha: (fireflies ? 0.95 : 0.5) * pulse));
    }
  }

  @override
  bool shouldRepaint(covariant AmbientPainter old) =>
      old.seconds != seconds ||
      old.layer != layer ||
      old.phase != phase ||
      old.season != season ||
      old.condition != condition;
}
