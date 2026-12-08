import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/dhikr_model.dart';
import '../../../core/prayer_schedule.dart' show faDigits;
import '../../widgets/pressable_scale.dart';
import 'smooth_count_text.dart';

/// Large counter button shown at the bottom of the story view.
class StoryCounterButton extends StatelessWidget {
  final DhikrItem dhikr;
  final int currentCount;
  final bool isDone;
  final bool isDark;
  final VoidCallback onTap;

  const StoryCounterButton({
    super.key,
    required this.dhikr,
    required this.currentCount,
    required this.isDone,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.965,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: isDone
              ? const LinearGradient(
                  colors: [Color(0xFF10B981), Color(0xFF059669)],
                )
              : LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF0284C7), const Color(0xFF0369A1)]
                      : [const Color(0xFF0284C7), const Color(0xFF0EA5E9)],
                ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: isDone
                  ? const Color(0xFF10B981).withValues(alpha: 0.35)
                  : const Color(0xFF0284C7).withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isDone ? CupertinoIcons.check_mark_circled_solid : CupertinoIcons.hand_draw_fill,
              color: Colors.white,
              size: 19,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: SmoothAnimatedCountText(
                text: isDone
                    ? 'تکمیل شد (${faDigits('$currentCount')} / ${faDigits('${dhikr.count}')})'
                    : 'تسبیح و شمارش: ${faDigits('$currentCount')} از ${faDigits('${dhikr.count}')}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14.0,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Space ␣',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
