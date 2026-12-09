import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/weather_codes.dart';
import '../design/tokens.dart';

/// Falling rain or snow in front of the scene that lands on a card.
///
/// Drops whose path crosses the top edge of [obstacleKey]'s widget stop there
/// and splash; snowflakes settle and build a soft snow ledge along the edge.
/// The simulation is stateless (positions are a function of time), so the
/// card can scroll freely underneath it.
///
/// Only ticks while it is raining/snowing, at 30fps, and stays still with
/// reduced motion (the snow ledge / wet edge still show).
class WeatherLayer extends StatefulWidget {
  final SkyCondition condition;
  final GlobalKey? obstacleKey;

  /// Extra repaint trigger (e.g. the scroll controller) so the landing edge
  /// tracks the card between ticks.
  final Listenable? follow;

  const WeatherLayer({super.key, required this.condition, this.obstacleKey, this.follow});

  static bool isActive(SkyCondition c) =>
      c == SkyCondition.rain || c == SkyCondition.drizzle || c == SkyCondition.storm || c == SkyCondition.snow;

  @override
  State<WeatherLayer> createState() => _WeatherLayerState();
}

class _WeatherLayerState extends State<WeatherLayer> {
  final _clock = Stopwatch();
  final _time = ValueNotifier<double>(0);
  Timer? _tick;
  Timer? _delay;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _sync();
  }

  @override
  void didUpdateWidget(WeatherLayer old) {
    super.didUpdateWidget(old);
    if (old.condition != widget.condition) _sync();
  }

  void _sync() {
    final run = WeatherLayer.isActive(widget.condition) && !_reduceMotion;
    if (run && _tick == null && _delay == null) {
      // Let start-up finish first.
      _delay = Timer(const Duration(milliseconds: 2500), () {
        _delay = null;
        _clock.start();
        _tick = Timer.periodic(const Duration(milliseconds: 33), (_) {
          _time.value = _clock.elapsedMilliseconds / 1000;
        });
      });
    } else if (!run) {
      _delay?.cancel();
      _tick?.cancel();
      _delay = null;
      _tick = null;
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _tick?.cancel();
    _time.dispose();
    super.dispose();
  }

  Rect? _obstacle() {
    final card = widget.obstacleKey?.currentContext?.findRenderObject();
    final me = context.findRenderObject();
    if (card is! RenderBox || me is! RenderBox || !card.attached || !card.hasSize || !me.hasSize) return null;
    final o = card.localToGlobal(Offset.zero) - me.localToGlobal(Offset.zero);
    return o & card.size;
  }

  @override
  Widget build(BuildContext context) {
    if (!WeatherLayer.isActive(widget.condition)) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _WeatherPainter(
            condition: widget.condition,
            time: _time,
            obstacle: _obstacle,
            repaint: Listenable.merge([_time, if (widget.follow != null) widget.follow!]),
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _WeatherPainter extends CustomPainter {
  final SkyCondition condition;
  final ValueNotifier<double> time;
  final Rect? Function() obstacle;

  _WeatherPainter({required this.condition, required this.time, required this.obstacle, required Listenable repaint})
    : super(repaint: repaint);

  static double _h(int i, [int salt = 0]) {
    final v = math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    var card = obstacle();
    // Ignore the card when it has scrolled off screen.
    if (card != null && (card.bottom < 0 || card.top > size.height)) card = null;
    if (condition == SkyCondition.snow) {
      _snow(canvas, size, t, card);
    } else {
      _rain(canvas, size, t, card);
      if (condition == SkyCondition.storm) _lightning(canvas, size, t);
    }
  }

  // ───────────────────────────── Rain ─────────────────────────────

  void _rain(Canvas canvas, Size size, double t, Rect? card) {
    final drizzle = condition == SkyCondition.drizzle;
    final storm = condition == SkyCondition.storm;
    final n = drizzle ? 55 : (storm ? 150 : 110);
    final slant = storm ? 0.22 : 0.1; // horizontal px per vertical px (wind)
    final streak = paint0..strokeCap = StrokeCap.round;
    final splash = Paint()..strokeCap = StrokeCap.round;
    final edgeL = card == null ? 0.0 : card.left + Radii.card * 0.6;
    final edgeR = card == null ? 0.0 : card.right - Radii.card * 0.6;

    for (var i = 0; i < n; i++) {
      final depth = _h(i, 1); // 0 far .. 1 near
      final v = size.height * (drizzle ? 0.7 : 1.15) * (0.75 + 0.5 * depth); // px/s
      final len = (drizzle ? 8 : 16) + (drizzle ? 6 : 16) * depth;
      final span = size.height + len + 40;
      final travel = t * v + _h(i, 2) * span;
      final k = (travel / span).floor();
      final head = travel - k * span - len; // y of the drop's leading end
      final x0 = _h(i * 13 + k, 3) * (size.width + size.height * slant) - size.height * slant;
      double xAt(double y) => x0 + y * slant;

      final alpha = (drizzle ? 0.22 : 0.3) + 0.3 * depth;
      streak
        ..strokeWidth = (drizzle ? 0.8 : 1.0) + 0.7 * depth
        ..color = Colors.white.withValues(alpha: alpha);

      final hitX = card == null ? 0.0 : xAt(card.top);
      final hits = card != null && depth > 0.35 && hitX > edgeL && hitX < edgeR;
      if (hits && head > card.top) {
        // Tail still above the edge.
        final tail = head - len;
        if (tail < card.top) {
          canvas.drawLine(Offset(xAt(tail), tail), Offset(hitX, card.top), streak);
        }
        final dt = (head - card.top) / v;
        if (dt < 0.32) _splash(canvas, Offset(hitX, card.top), dt / 0.32, depth, i, splash);
        continue;
      }
      canvas.drawLine(Offset(xAt(head - len), head - len), Offset(xAt(head), head), streak);
    }

    if (card != null) {
      // Wet glint along the card's top edge.
      final glint = Paint()
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.45),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTRB(edgeL, card.top - 1, edgeR, card.top + 1));
      canvas.drawLine(Offset(edgeL, card.top + 0.5), Offset(edgeR, card.top + 0.5), glint);
    }
  }

  static final paint0 = Paint();

  void _splash(Canvas canvas, Offset at, double p, double depth, int i, Paint paint) {
    final fade = 1 - p;
    // Crown: a short flat flash on impact.
    paint
      ..strokeWidth = 1.0
      ..color = Colors.white.withValues(alpha: 0.55 * fade);
    final cw = 3 + 7 * p;
    canvas.drawLine(at.translate(-cw, -0.5), at.translate(cw, -0.5), paint);
    // Droplets thrown up and out, falling back (ballistic).
    final t = p * 0.32;
    for (var j = 0; j < 3; j++) {
      final dir = (j - 1) + (_h(i * 3 + j, 9) - 0.5) * 0.6;
      final vx = dir * (28 + 30 * depth);
      final vy = 70 + 60 * _h(i * 3 + j, 10);
      final pos = at.translate(vx * t, -vy * t + 0.5 * 900 * t * t);
      if (pos.dy > at.dy) continue;
      paint.color = Colors.white.withValues(alpha: 0.7 * fade);
      canvas.drawCircle(pos, 0.7 + 0.5 * depth, paint);
    }
  }

  void _lightning(Canvas canvas, Size size, double t) {
    // A flash roughly every 9–14s with a quick double flicker.
    const period = 11.0;
    final k = (t / period).floor();
    final at = k * period + 2 + 6 * _h(k, 51);
    final d = t - at;
    if (d < 0 || d > 0.45) return;
    final env = d < 0.08 ? d / 0.08 : (d < 0.16 ? 0.3 : (d < 0.22 ? 0.9 : 1 - (d - 0.22) / 0.23));
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFE0E7FF).withValues(alpha: 0.28 * env.clamp(0.0, 1.0)),
    );
  }

  // ───────────────────────────── Snow ─────────────────────────────

  void _snow(Canvas canvas, Size size, double t, Rect? card) {
    const n = 90;
    final flake = Paint();
    final edgeL = card == null ? 0.0 : card.left + Radii.card * 0.5;
    final edgeR = card == null ? 0.0 : card.right - Radii.card * 0.5;

    for (var i = 0; i < n; i++) {
      final depth = _h(i, 1);
      final r = 1.0 + 2.4 * depth;
      final v = size.height * (0.06 + 0.09 * depth); // px/s
      final span = size.height + 20;
      final travel = t * v + _h(i, 2) * span;
      final k = (travel / span).floor();
      final y = travel - k * span - 10;
      final ph = _h(i, 4) * math.pi * 2;
      final amp = 10 + 18 * _h(i, 5);
      final baseX = _h(i * 13 + k, 3) * size.width;
      double xAt(double yy) => baseX + math.sin(yy / size.height * 6 + ph) * amp;

      flake.color = Colors.white.withValues(alpha: 0.45 + 0.45 * depth);
      final hitX = card == null ? 0.0 : xAt(card.top);
      if (card != null && depth > 0.3 && y > card.top - r && hitX > edgeL && hitX < edgeR) {
        // Settled: rest on the edge, melt into the ledge over a few seconds.
        final dt = (y - card.top) / v;
        if (dt < 2.5) {
          flake.color = Colors.white.withValues(alpha: (0.9 * (1 - dt / 2.5)).clamp(0.0, 1.0));
          canvas.drawCircle(Offset(hitX, card.top - _ledgeHeight(t) * 0.7), r * 0.8, flake);
        }
        continue;
      }
      canvas.drawCircle(Offset(xAt(y), y), r, flake);
    }

    if (card != null) _ledge(canvas, card, t, edgeL, edgeR);
  }

  /// Snow builds up over the first minute, then holds.
  static double _ledgeHeight(double t) => 2.5 + 4.5 * (1 - math.exp(-t / 40));

  void _ledge(Canvas canvas, Rect card, double t, double l, double r) {
    final h = _ledgeHeight(t);
    final top = card.top + 1;
    final path = Path()..moveTo(l - 2, top);
    final w = r - l;
    for (var x = 0.0; x <= w; x += 6) {
      // Taper towards the corners, lumpy in between.
      final edge = math.min(1.0, math.min(x, w - x) / 22);
      final lump = 0.75 + 0.15 * math.sin(x * 0.11) + 0.1 * math.sin(x * 0.37 + 1.3);
      path.lineTo(l + x, top - h * lump * (0.35 + 0.65 * edge));
    }
    path
      ..lineTo(r + 2, top)
      ..close();
    // Soft blue shadow under the ledge, then the snow.
    canvas.drawPath(path.shift(const Offset(0, 1.2)), Paint()..color = const Color(0xFF94A3B8).withValues(alpha: 0.35));
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0xFFFFFFFF), Color(0xFFE2E8F0)],
        ).createShader(Rect.fromLTRB(l, top - h, r, top)),
    );
  }

  @override
  bool shouldRepaint(covariant _WeatherPainter old) => old.condition != condition;
}
