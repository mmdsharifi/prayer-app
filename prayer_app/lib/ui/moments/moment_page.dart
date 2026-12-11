import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/moments/moment_engine.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../core/bookmarks.dart';
import '../design/design_system.dart';
import '../widgets/bookmark_toggle.dart';
import 'moment_carousel.dart';

/// A Moment opened from Home (MOM-31): the full text, its source and grade,
/// and a tap counter.
class MomentPage extends StatefulWidget {
  final MomentRule rule;
  final bool isDark;
  const MomentPage({super.key, required this.rule, required this.isDark});

  /// Card → page with the container-transform pattern (spec 000 §6).
  static Route<void> route(MomentRule rule, {required bool isDark}) =>
      PageRouteBuilder<void>(
        transitionDuration: Motion.containerTransform.duration,
        reverseTransitionDuration: Motion.containerTransform.duration,
        pageBuilder: (_, _, _) => MomentPage(rule: rule, isDark: isDark),
        transitionsBuilder: (context, animation, _, child) {
          final p = Motion.of(context, Motion.containerTransform);
          final curved = CurvedAnimation(parent: animation, curve: p.curve);
          if (p.isCrossFade) return FadeTransition(opacity: curved, child: child);
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween(begin: 0.92, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      );

  @override
  State<MomentPage> createState() => _MomentPageState();
}

class _MomentPageState extends State<MomentPage> {
  int _count = 0;

  void _tap() {
    final target = widget.rule.count;
    if (target != null && _count >= target) return;
    setState(() => _count++);
    if (target != null && _count == target) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final c = AppColors.of(isDark);
    final r = widget.rule;
    final target = r.count;
    final done = target != null && _count >= target;
    final m = Motion.of(context, Motion.count);
    return Theme(
      data: AppTheme.build(isDark: isDark),
      child: Scaffold(
        backgroundColor: isDark ? Palette.slate950 : Palette.slate50,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(r.title, style: AppText.title.c(c.textPrimary)),
          iconTheme: IconThemeData(color: c.textPrimary),
          actions: [
            BookmarkToggle(
              type: BookmarkType.moment,
              id: r.id,
              label: r.title,
              detail: r.arabic,
              color: c.textPrimary,
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(Space.xl),
                children: [
                  Text(
                    r.arabic,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: AppText.scripture.c(c.textPrimary),
                  ),
                  if (r.note != null) ...[
                    const SizedBox(height: Space.lg),
                    Text(
                      r.note!,
                      textAlign: TextAlign.center,
                      style: AppText.body.c(c.textSecondary),
                    ),
                  ],
                  const SizedBox(height: Space.lg),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: Space.xs,
                    runSpacing: Space.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(r.source, style: AppText.caption.c(c.textMuted)),
                      MomentTag(
                        text: kindLabel(r.kind),
                        color: c.textMuted,
                        isDark: isDark,
                      ),
                      MomentTag(
                        text: gradeLabel(r.grade),
                        color: r.grade == Grade.daif ? c.danger : c.active,
                        isDark: isDark,
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.xxxl),
                  Center(
                    child: Semantics(
                      button: true,
                      label: 'شمارنده',
                      child: GestureDetector(
                        key: const ValueKey('momentCounter'),
                        onTap: _tap,
                        child: AnimatedContainer(
                          duration: m.duration,
                          curve: m.curve,
                          width: 168,
                          height: 168,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: (done ? c.active : c.accent).withValues(
                              alpha: isDark ? 0.22 : 0.14,
                            ),
                            border: Border.all(
                              color: done ? c.active : c.accent,
                              width: 2,
                            ),
                          ),
                          child: done
                              ? Icon(
                                  CupertinoIcons.checkmark_alt,
                                  size: 56,
                                  color: c.active,
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      faDigits('$_count'),
                                      style: AppText.display.c(c.textPrimary).tabular,
                                    ),
                                    if (target != null)
                                      Text(
                                        'از ${faDigits('$target')}',
                                        style: AppText.caption.c(c.textMuted),
                                      ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                  if (_count > 0)
                    Center(
                      child: TextButton.icon(
                        onPressed: () => setState(() => _count = 0),
                        icon: const Icon(CupertinoIcons.arrow_counterclockwise, size: 16),
                        label: Text('از نو', style: AppText.label),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
