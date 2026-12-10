import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../app/app_session.dart';
import '../../core/app_settings.dart' show AppClock;
import '../background/scene_backdrop.dart';
import '../background/season.dart';
import '../design/design_system.dart';
import '../widgets/glass_card.dart';

/// Page frame for every tab except Home (which has its own dashboard
/// layout): the live sky behind, a title row, and content in a centred
/// column. Keeps "the sky is the hero" on every screen.
class TabScaffold extends StatelessWidget {
  final String title;
  final Widget child;

  /// Shows a back chevron that pops the current route.
  final bool showBack;

  /// Buttons at the end of the title row.
  final List<Widget> actions;

  const TabScaffold({
    super.key,
    required this.title,
    required this.child,
    this.showBack = false,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    final schedule = session.schedule();

    return Theme(
      data: AppTheme.build(isDark: isDark),
      child: Stack(
        children: [
          Positioned.fill(
            child: schedule == null
                ? ColoredBox(color: c.scrim)
                : SceneBackdrop(
                    phase: schedule.phase,
                    season: seasonForJalaliMonth(schedule.jalali.month),
                    isDark: isDark,
                    now: AppClock.now(),
                    prayerTimes: schedule.prayerTimes,
                    hijriDay: schedule.hijri.day,
                  ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: Space.contentMaxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        Space.pageGutter,
                        Space.lg,
                        Space.pageGutter,
                        Space.md,
                      ),
                      child: Row(
                        children: [
                          if (showBack) ...[
                            IconButton(
                              key: const ValueKey('tabBack'),
                              tooltip: 'بازگشت',
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: Icon(
                                CupertinoIcons.chevron_back,
                                size: 20,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(width: Space.xs),
                          ],
                          Expanded(
                            child: Text(
                              title,
                              style: AppText.headline.c(c.textPrimary),
                            ),
                          ),
                          ...actions,
                        ],
                      ),
                    ),
                    Expanded(child: child),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Placeholder body for a tab whose milestone hasn't landed yet.
class ComingSoon extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;

  /// e.g. "M2–M3".
  final String milestone;

  const ComingSoon({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.milestone,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppScope.of(context).isDark(context);
    final c = AppColors.of(isDark);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Space.pageGutter,
        Space.sm,
        Space.pageGutter,
        Space.xxxl,
      ),
      children: [
        LiquidGlassCard(
          isDark: isDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTitle(title, icon: icon, isDark: isDark),
              const SizedBox(height: Space.md),
              Text(description, style: AppText.body.c(c.textSecondary)),
              const SizedBox(height: Space.md),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.sm,
                    vertical: Space.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: Radii.xsBr,
                  ),
                  child: Text(
                    'به‌زودی · $milestone',
                    style: AppText.micro.c(c.accent),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
