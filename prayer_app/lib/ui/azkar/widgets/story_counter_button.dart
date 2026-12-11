import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/dhikr_model.dart';
import '../../../core/prayer_schedule.dart' show faDigits;
import '../../design/design_system.dart';
import '../../widgets/pressable_scale.dart';
import 'smooth_count_text.dart';

/// Large counter button shown at the bottom of the story view.
class StoryCounterButton extends StatelessWidget {
  final DhikrItem dhikr;
  final int currentCount;
  final bool isDone;
  final bool isDark;
  final VoidCallback onTap;

  /// Stretch to the available width (phones).
  final bool fill;

  const StoryCounterButton({
    super.key,
    required this.dhikr,
    required this.currentCount,
    required this.isDone,
    required this.isDark,
    required this.onTap,
    this.fill = false,
  });

  /// The space-key hint only on computers: phones and tablets have no
  /// keyboard in hand (on the web this follows the browser's platform).
  static bool get hasKeyboard => switch (defaultTargetPlatform) {
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final showKeyHint = hasKeyboard && MediaQuery.sizeOf(context).width >= 600;
    final count =
        '${faDigits('$currentCount')} از ${faDigits('${dhikr.count}')} بار';
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.965,
      child: AnimatedContainer(
        duration: Motion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: isDone
              ? const LinearGradient(
                  colors: [Palette.emerald500, Palette.emerald600],
                )
              : LinearGradient(
                  colors: isDark
                      ? [Palette.sky600, const Color(0xFF0369A1)]
                      : [Palette.sky600, const Color(0xFF0EA5E9)],
                ),
          borderRadius: Radii.lgBr,
          boxShadow: [
            BoxShadow(
              color: isDone
                  ? Palette.emerald500.withValues(alpha: 0.35)
                  : Palette.sky600.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isDone
                  ? CupertinoIcons.check_mark_circled_solid
                  : CupertinoIcons.hand_draw_fill,
              color: Palette.white,
              size: 19,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: SmoothAnimatedCountText(
                text: isDone ? 'تکمیل شد، $count' : count,
                style: const TextStyle(
                  color: Palette.white,
                  fontSize: 14.0,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (showKeyHint) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Palette.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(Radii.xs),
                ),
                child: const Text(
                  'فاصله ␣',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
