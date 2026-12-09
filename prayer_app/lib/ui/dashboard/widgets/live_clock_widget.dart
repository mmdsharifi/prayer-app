import 'dart:async' show Timer;
import 'package:flutter/cupertino.dart';
import '../../../core/app_settings.dart' show AppClock;
import '../../../core/prayer_schedule.dart' show faDigits;
import '../../design/design_system.dart';

/// Digital Live Clock with Pulsating Animated Colon `:`
class LiveClockWidget extends StatefulWidget {
  final DateTime? fixedTime;
  final bool isDark;

  const LiveClockWidget({
    super.key,
    this.fixedTime,
    this.isDark = true,
  });

  @override
  State<LiveClockWidget> createState() => _LiveClockWidgetState();
}

class _LiveClockWidgetState extends State<LiveClockWidget> {
  Timer? _timer;
  late DateTime _currentTime;
  bool _colonOn = true;

  @override
  void initState() {
    super.initState();
    _currentTime = widget.fixedTime ?? AppClock.now();
    // One tick per second: blink the colon and (when live) advance the time.
    // A discrete blink costs one frame per second instead of a 60fps pulse.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      setState(() {
        if (widget.fixedTime == null) _currentTime = AppClock.now();
        _colonOn = reduceMotion || !_colonOn;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = widget.fixedTime ?? _currentTime;
    final hourStr = faDigits(time.hour.toString().padLeft(2, '0'));
    final minStr = faDigits(time.minute.toString().padLeft(2, '0'));
    final c = AppColors.of(widget.isDark);

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            CupertinoIcons.clock,
            size: 14.0,
            color: c.textMuted,
          ),
          const SizedBox(width: 5),
          Text(
            hourStr,
            style: AppText.cardTitle.copyWith(
              color: c.textPrimary,
              fontSize: 14.0,
              letterSpacing: 0,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Opacity(
            opacity: _colonOn ? 1.0 : 0.25,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                ':',
                style: AppText.cardTitle.copyWith(
                  color: c.accent,
                  fontSize: 14.0,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
          Text(
            minStr,
            style: AppText.cardTitle.copyWith(
              color: c.textPrimary,
              fontSize: 14.0,
              letterSpacing: 0,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
