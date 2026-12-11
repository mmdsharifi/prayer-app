import 'package:flutter/material.dart';

import '../../../core/dhikr_model.dart';
import '../../../core/prayer_schedule.dart' show faDigits;
import '../../design/design_system.dart';

/// One tappable segment of the story progress bar.
class SegmentedBarItem extends StatefulWidget {
  final DhikrItem item;
  final int index;
  final bool isCurrent;
  final bool isPast;
  final bool isDone;
  final bool isDark;
  final VoidCallback onTap;

  const SegmentedBarItem({
    super.key,
    required this.item,
    required this.index,
    required this.isCurrent,
    required this.isPast,
    required this.isDone,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<SegmentedBarItem> createState() => SegmentedBarItemState();
}

class SegmentedBarItemState extends State<SegmentedBarItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(widget.isDark);
    Color barColor;
    if (widget.isDone) {
      barColor = _isHovered ? Palette.emerald400 : Palette.emerald500;
    } else if (widget.isCurrent) {
      barColor = c.accent;
    } else if (widget.isPast) {
      barColor = _isHovered
          ? (widget.isDark ? Colors.white70 : Colors.black54)
          : (widget.isDark ? Colors.white38 : Colors.black26);
    } else {
      barColor = _isHovered
          ? (widget.isDark ? Colors.white38 : Colors.black38)
          : (widget.isDark ? Colors.white12 : Colors.black12);
    }

    final double height = widget.isCurrent ? 4.0 : 3.5;

    return Expanded(
      child: Tooltip(
        message:
            '${widget.item.title} (ذکر ${faDigits('${widget.index + 1}')})',
        waitDuration: const Duration(milliseconds: 250),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          child: GestureDetector(
            onTap: widget.onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: AnimatedContainer(
                duration: Motion.pressDuration,
                curve: Motion.standard,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                height: height,
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(height / 2),
                  boxShadow: widget.isCurrent
                      ? [
                          BoxShadow(
                            color: barColor.withValues(alpha: 0.4),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
