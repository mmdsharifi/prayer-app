import 'package:flutter/material.dart';

import '../../../core/dhikr_model.dart';
import '../../../core/prayer_schedule.dart' show faDigits;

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
    Color barColor;
    if (widget.isDone) {
      barColor = _isHovered ? const Color(0xFF34D399) : const Color(0xFF10B981);
    } else if (widget.isCurrent) {
      barColor = widget.isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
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
        message: '${widget.item.title} (ذکر ${faDigits('${widget.index + 1}')})',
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
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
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
