import 'dart:async';
import 'package:flutter/widgets.dart';

/// Cheap driver for slow, always-on ambient motion (drifting particles,
/// breathing glow).
///
/// An [AnimationController] would redraw at the display rate (60–120fps).
/// Because the dashboard's glass cards blur whatever is behind them, every
/// background frame re-blurs the whole screen. Slow ambient motion looks the
/// same at ~20fps, so this ticks on a timer instead, starts after
/// [startDelay] (keeping app start-up free), and stays still when the user
/// asks for reduced motion.
class AmbientLoop extends StatefulWidget {
  final Duration period;
  final bool reverse;
  final int fps;
  final Duration startDelay;
  final Widget Function(BuildContext context, double t) builder;

  /// When true, [builder] receives seconds since start (never wraps) instead
  /// of a 0..1 phase; [period] and [reverse] are ignored.
  final bool elapsed;

  const AmbientLoop({
    super.key,
    required this.period,
    required this.builder,
    this.reverse = false,
    this.fps = 20,
    this.startDelay = const Duration(milliseconds: 2500),
  }) : elapsed = false;

  /// Drives [builder] with elapsed seconds, for motion that must not jump.
  const AmbientLoop.seconds({
    super.key,
    required this.builder,
    this.fps = 20,
    this.startDelay = const Duration(milliseconds: 2500),
  }) : elapsed = true,
       period = Duration.zero,
       reverse = false;

  @override
  State<AmbientLoop> createState() => _AmbientLoopState();
}

class _AmbientLoopState extends State<AmbientLoop> {
  final Stopwatch _clock = Stopwatch();
  Timer? _delay;
  Timer? _tick;
  double _t = 0;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce == _reduceMotion && (_tick != null || _delay != null || reduce)) return;
    _reduceMotion = reduce;
    _stop();
    if (!reduce) {
      _delay = Timer(widget.startDelay, _start);
    }
  }

  void _start() {
    _clock.start();
    _tick = Timer.periodic(Duration(milliseconds: 1000 ~/ widget.fps), (_) {
      if (!mounted) return;
      if (widget.elapsed) {
        setState(() => _t = _clock.elapsedMilliseconds / 1000);
        return;
      }
      final periodMs = widget.period.inMilliseconds;
      var t = (_clock.elapsedMilliseconds % periodMs) / periodMs;
      if (widget.reverse) {
        // Ping-pong over two periods.
        final cycle = (_clock.elapsedMilliseconds ~/ periodMs).isOdd;
        if (cycle) t = 1 - t;
      }
      setState(() => _t = t);
    });
  }

  void _stop() {
    _delay?.cancel();
    _tick?.cancel();
    _delay = null;
    _tick = null;
    _clock.stop();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _t);
}
