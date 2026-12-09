import 'dart:async' show Timer;
import 'package:flutter/cupertino.dart';
import '../../../core/prayer_schedule.dart';
import '../../design/design_system.dart';
import '../../widgets/glass_card.dart';

/// Next-prayer countdown card + compact prayer times strip (one row when wide).
class PrayerTimesBar extends StatelessWidget {
  final PrayerSchedule schedule;
  final bool isDark;

  /// Drives the ±5 min shimmer on prayer times.
  final DateTime? now;

  const PrayerTimesBar({super.key, required this.schedule, required this.isDark, this.now});

  Widget _nextPrayerCard() {
    final c = AppColors.of(isDark);
    final np = schedule.nextPrayer;
    return LiquidGlassCard(
      isDark: isDark,
      padding: Space.cardPaddingCompact,
      borderRadius: Radii.cardBr,
      child: Center(
        child: Row(
          children: [
            IconBadge(icon: CupertinoIcons.clock_solid, color: Palette.emerald500, isDark: isDark, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    np != null ? 'تا ${np.label}' : 'اذان',
                    style: AppText.label.copyWith(color: isDark ? c.textMuted : c.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    np != null ? '${faDigits(fmt(np.delta))} (ساعت ${faDigits(np.time)})' : '--:--',
                    style: AppText.metric.c(c.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Six columns fit down to ~46px each (short "طلوع" label, proportional digits).
  /// Narrower than that (≈320px phones) the strip drops sunrise, which isn't a prayer.
  static const double _minCellWidth = 46;

  /// [width] is the strip card's outer width (computed by the parent layout,
  /// since a LayoutBuilder can't live under IntrinsicHeight).
  Widget _compactPrayerTimesStrip(double width) {
    const hPad = Space.sm;
    final inner = width - hPad * 2;
    // The next-prayer card above already shows the countdown to sunrise, so it's safe to drop here.
    final showSunrise = inner / prayerLabels.length >= _minCellWidth;
    final entries = prayerLabels.entries.where((e) => showSunrise || e.key != 'sunrise');
    return LiquidGlassCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: hPad, vertical: Space.sm),
      borderRadius: Radii.cardBr,
      child: Row(
        children: entries
            .map(
              (e) => Expanded(
                child: PrayerCell(e: e, schedule: schedule, isDark: isDark, compact: true, now: now),
              ),
            )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 640;
        if (isWide) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 7, child: _nextPrayerCard()),
                const SizedBox(width: Space.cardGap),
                Expanded(flex: 12, child: _compactPrayerTimesStrip((constraints.maxWidth - Space.cardGap) * 12 / 19)),
              ],
            ),
          );
        } else {
          return Column(
            children: [
              _nextPrayerCard(),
              const SizedBox(height: Space.cardGap),
              _compactPrayerTimesStrip(constraints.maxWidth),
            ],
          );
        }
      },
    );
  }
}

class PrayerCell extends StatefulWidget {
  final MapEntry<String, String> e;
  final PrayerSchedule schedule;
  final bool isDark;
  final bool compact;

  /// Clock used for the ±5 min shimmer window. Null → no shimmer.
  final DateTime? now;

  const PrayerCell({
    super.key,
    required this.e,
    required this.schedule,
    required this.isDark,
    this.compact = false,
    this.now,
  });

  /// Minutes either side of a prayer time during which its time shimmers.
  static const int shimmerWindowMinutes = 5;

  static const _pIcons = {
    'fajr': CupertinoIcons.sunrise_fill,
    'sunrise': CupertinoIcons.sun_max_fill,
    'dhuhr': CupertinoIcons.sun_max,
    'asr': CupertinoIcons.cloud_sun_fill,
    'maghrib': CupertinoIcons.sunset_fill,
    'isha': CupertinoIcons.moon_stars_fill,
  };

  /// True when [now] is within [shimmerWindowMinutes] of [time] ("HH:mm").
  static bool isNearTime(String? time, DateTime? now) {
    if (time == null || now == null) return false;
    final parts = time.split(':');
    if (parts.length != 2) return false;
    final h = int.tryParse(parts[0]), m = int.tryParse(parts[1]);
    if (h == null || m == null) return false;
    final t = DateTime(now.year, now.month, now.day, h, m);
    return now.difference(t).inSeconds.abs() <= shimmerWindowMinutes * 60;
  }

  @override
  State<PrayerCell> createState() => _PrayerCellState();
}

class _PrayerCellState extends State<PrayerCell> with SingleTickerProviderStateMixin {
  Timer? _blink;
  bool _colonOn = true;
  AnimationController? _shimmer;

  bool get _active => widget.schedule.activePrayerKey == widget.e.key;
  bool get _near => PrayerCell.isNearTime(widget.schedule.prayerTimes[widget.e.key], widget.now);

  @override
  void didUpdateWidget(PrayerCell old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // First call happens right after initState; MediaQuery isn't readable before this.
    _sync();
  }

  bool get _reduceMotion => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  /// Start/stop the blink timer and shimmer loop so idle cells cost nothing.
  void _sync() {
    if (!mounted) return;
    final reduce = _reduceMotion;

    // Colon blink: active cell only, same 1s cadence as the live clock.
    if (_active && !reduce) {
      _blink ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _colonOn = !_colonOn);
      });
    } else {
      _blink?.cancel();
      _blink = null;
      _colonOn = true;
    }

    // Shimmer: slow sweep while within ±5 min of this prayer's time.
    if (_near && !reduce) {
      _shimmer ??= AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
    } else {
      _shimmer?.dispose();
      _shimmer = null;
    }
  }

  @override
  void dispose() {
    _blink?.cancel();
    _shimmer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final compact = widget.compact;
    final e = widget.e;
    final c = AppColors.of(isDark);
    final active = _active;

    final raw = widget.schedule.prayerTimes[e.key] ?? '--:--';
    final split = raw.split(':');
    final timeStyle = AppText.label.copyWith(
      color: c.textPrimary,
      fontSize: compact ? 12 : 12.5,
      fontWeight: FontWeight.w800,
      // Times here are static, so proportional digits are fine and much
      // narrower than tabular ones (which left wide gaps around "۱" and ":").
      letterSpacing: compact ? -0.3 : -0.2,
      fontFeatures: compact ? const [] : const [FontFeature.tabularFigures()],
    );

    // RTL page, but times read LTR: hour : minute.
    Widget time = Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(faDigits(split.first), style: timeStyle, maxLines: 1, softWrap: false),
          AnimatedOpacity(
            opacity: _colonOn ? 1.0 : 0.25,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: Text(':', style: timeStyle, maxLines: 1, softWrap: false),
          ),
          Text(faDigits(split.length > 1 ? split[1] : ''), style: timeStyle, maxLines: 1, softWrap: false),
        ],
      ),
    );

    final shimmer = _shimmer;
    if (shimmer != null) {
      final glint = isDark ? Palette.emerald300 : Palette.emerald500;
      time = AnimatedBuilder(
        animation: shimmer,
        child: time,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [c.textPrimary, glint, c.textPrimary],
            stops: const [0.35, 0.5, 0.65],
            // Sweep the band from fully off the left edge to fully off the right.
            transform: _SlideGradient(shimmer.value * 2.4 - 1.2),
          ).createShader(bounds),
          child: child,
        ),
      );
    }

    final emerald = Palette.emerald500;
    return AnimatedScale(
      scale: active ? 1.025 : 1.0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        // Fill the column so the active capsule isn't a narrow sliver.
        width: compact ? double.infinity : null,
        margin: compact ? const EdgeInsets.symmetric(horizontal: Space.xxs) : EdgeInsets.zero,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? Space.xs : Space.md - 2,
          vertical: compact ? Space.sm : Space.sm,
        ),
        decoration: active
            ? BoxDecoration(
                // Soft wash that deepens toward the bottom.
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    emerald.withValues(alpha: isDark ? 0.08 : 0.05),
                    emerald.withValues(alpha: isDark ? 0.34 : 0.24),
                  ],
                ),
                borderRadius: Radii.mdBr,
                border: Border.all(
                  color: isDark
                      ? Palette.emerald400.withValues(alpha: 0.55)
                      : Palette.emerald600.withValues(alpha: 0.40),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: emerald.withValues(alpha: isDark ? 0.22 : 0.14),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              )
            : BoxDecoration(borderRadius: Radii.mdBr),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              PrayerCell._pIcons[e.key] ?? CupertinoIcons.clock,
              size: compact ? 14 : 16,
              color: active ? c.active : c.textMuted,
            ),
            const SizedBox(height: Space.xs),
            Text(
              compact && e.key == 'sunrise' ? 'طلوع' : e.value.replaceAll('اذان ', ''),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: AppText.label.copyWith(
                color: active ? c.active : c.textMuted,
                fontSize: compact ? 10.0 : 11.0,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
            const SizedBox(height: Space.xxs),
            time,
          ],
        ),
      ),
    );
  }
}

/// Translates a gradient horizontally by [dx] × its width.
class _SlideGradient extends GradientTransform {
  final double dx;
  const _SlideGradient(this.dx);

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.translationValues(bounds.width * dx, 0, 0);
}
