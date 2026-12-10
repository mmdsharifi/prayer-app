import 'package:flutter/widgets.dart';

/// One named animation in the app's motion language (spec 000 §6). Every
/// animation uses one of [Motion.patterns]; durations and curves never appear
/// inline elsewhere.
@immutable
class MotionPattern {
  final String name;
  final Duration duration;
  final Curve curve;

  /// For two-phase transitions (fade-through): the outgoing part.
  final Duration? outDuration;

  /// What to run instead when reduce-motion is on.
  final MotionPattern? _reduced;

  /// True for the reduce-motion stand-in: a plain cross-fade, no movement.
  final bool isCrossFade;

  const MotionPattern(
    this.name, {
    required this.duration,
    required this.curve,
    this.outDuration,
    MotionPattern? reduced,
    this.isCrossFade = false,
  }) : _reduced = reduced;

  MotionPattern get reduced => _reduced ?? Motion.crossFade;

  @override
  String toString() => 'MotionPattern($name, ${duration.inMilliseconds}ms)';
}

/// Motion tokens. UI motion is short; scene motion is slow and ambient.
abstract final class Motion {
  // Base durations and curves (kept from the first design system).
  static const Duration pressDuration = Duration(milliseconds: 140);
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration base = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 500);
  static const Duration scene = Duration(milliseconds: 1400);

  /// Reduce-motion cross-fade length (MOT-01).
  static const Duration reducedDuration = Duration(milliseconds: 120);

  /// Highlight pulse on a targeted ayah or card.
  static const Duration highlightPulse = Duration(milliseconds: 1200);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeInOutCubic;

  // ── Patterns (spec 000 §6) ──
  static const crossFade = MotionPattern(
    'crossFade',
    duration: reducedDuration,
    curve: Curves.linear,
    isCrossFade: true,
  );

  /// Switching tabs / rail destinations: out 90 ms, in 210 ms with scale 0.92→1.
  static const fadeThrough = MotionPattern(
    'fadeThrough',
    duration: base,
    outDuration: Duration(milliseconds: 90),
    curve: standard,
  );

  /// Push/pop inside a tab: 30 dp slide + fade, mirrored for RTL.
  static const sharedAxisX = MotionPattern(
    'sharedAxisX',
    duration: base,
    curve: emphasized,
  );

  /// Card → detail.
  static const containerTransform = MotionPattern(
    'containerTransform',
    duration: Duration(milliseconds: 400),
    curve: emphasized,
  );

  /// Ayah text Home → reader.
  static const hero = MotionPattern(
    'hero',
    duration: Duration(milliseconds: 400),
    curve: emphasized,
  );

  /// Bottom sheets; physics in [sheetSpring], duration is the settle budget.
  static const sheet = MotionPattern('sheet', duration: base, curve: standard);
  static const sheetSpring = SpringDescription(
    mass: 1,
    stiffness: 400,
    damping: 38,
  );

  /// Moment carousel paging (card scale 0.94 ↔ 1, opacity 0.6 ↔ 1).
  static const carousel = MotionPattern('carousel', duration: base, curve: standard);

  /// Carousel and bookmark add/remove: size + fade.
  static const listInsert = MotionPattern('listInsert', duration: fast, curve: standard);

  /// Every tappable card: scale 0.98.
  static const press = MotionPattern('press', duration: pressDuration, curve: standard);

  /// Dhikr tap / stepper number roll.
  static const count = MotionPattern('count', duration: pressDuration, curve: standard);

  /// Bookmark, play/pause: icon cross-fade + scale 0.8 → 1.
  static const toggle = MotionPattern('toggle', duration: fast, curve: standard);

  static const patterns = <MotionPattern>[
    fadeThrough,
    sharedAxisX,
    containerTransform,
    hero,
    sheet,
    carousel,
    listInsert,
    press,
    count,
    toggle,
  ];

  /// [pattern], or its reduce-motion stand-in when the platform asks for less
  /// motion (MOT-01).
  static MotionPattern of(BuildContext context, MotionPattern pattern) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false
      ? pattern.reduced
      : pattern;
}
