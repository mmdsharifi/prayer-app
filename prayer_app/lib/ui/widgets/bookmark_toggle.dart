import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_session.dart';
import '../../core/bookmarks.dart';
import '../design/design_system.dart';

/// The bookmark button used everywhere (BMK-03): icon cross-fade with a
/// scale 0.8 → 1 (`Motion.toggle`), a light haptic, and the same store.
class BookmarkToggle extends StatefulWidget {
  final BookmarkType type;
  final String id;
  final String label;
  final String? detail;
  final Color? color;
  final double size;

  const BookmarkToggle({
    super.key,
    required this.type,
    required this.id,
    required this.label,
    this.detail,
    this.color,
    this.size = IconSizes.appBar,
  });

  @override
  State<BookmarkToggle> createState() => _BookmarkToggleState();
}

class _BookmarkToggleState extends State<BookmarkToggle> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppScope.maybeRead(context)?.bookmarks.load();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.maybeRead(context)?.bookmarks;
    if (store == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final on = store.contains(widget.type, widget.id);
        final p = Motion.of(context, Motion.toggle);
        final color = widget.color ?? IconTheme.of(context).color;
        return IconButton(
          key: ValueKey('bookmark-${widget.type.name}-${widget.id}'),
          tooltip: on ? 'حذف نشان' : 'نشان کردن',
          onPressed: () {
            HapticFeedback.lightImpact();
            store.toggle(
              widget.type,
              widget.id,
              label: widget.label,
              detail: widget.detail,
            );
          },
          icon: AnimatedSwitcher(
            duration: p.duration,
            switchInCurve: p.curve,
            switchOutCurve: p.curve,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: p.isCrossFade
                  ? child
                  : ScaleTransition(
                      scale: Tween(begin: 0.8, end: 1.0).animate(a),
                      child: child,
                    ),
            ),
            child: Icon(
              on ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark,
              key: ValueKey(on),
              size: widget.size,
              color: color,
              semanticLabel: on ? 'نشان‌شده' : 'نشان نشده',
            ),
          ),
        );
      },
    );
  }
}
