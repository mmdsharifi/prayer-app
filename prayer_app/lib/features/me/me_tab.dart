import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../../core/app_settings.dart' show AppClock;
import '../../core/prayer_schedule.dart' show faDigits;
import '../../ui/design/design_system.dart';
import '../../ui/settings/settings_page.dart';
import '../../ui/shell/tab_scaffold.dart';
import '../../ui/widgets/glass_card.dart';

/// Me: personal tools and settings.
class MeTab extends StatelessWidget {
  const MeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = AppScope.of(context).isDark(context);
    final c = AppColors.of(isDark);

    Widget row(
      String key,
      IconData icon,
      String label,
      String? note,
      VoidCallback? onTap,
    ) => ListTile(
      key: ValueKey(key),
      enabled: onTap != null,
      onTap: onTap,
      leading: Icon(
        icon,
        color: onTap != null ? c.accent : c.textMuted,
        size: 22,
      ),
      title: Text(
        label,
        style: AppText.cardTitle.c(onTap != null ? c.textPrimary : c.textMuted),
      ),
      subtitle: note == null
          ? null
          : Text(note, style: AppText.caption.c(c.textMuted)),
      trailing: onTap == null
          ? null
          : Icon(CupertinoIcons.chevron_left, size: 16, color: c.textMuted),
    );

    return TabScaffold(
      title: 'من',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.pageGutter,
          Space.sm,
          Space.pageGutter,
          Space.xxxl,
        ),
        children: [
          const MeHeader(),
          const SizedBox(height: Space.cardGap),
          LiquidGlassCard(
            isDark: isDark,
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: Column(
              children: [
                row(
                  'meSettings',
                  CupertinoIcons.gear,
                  'تنظیمات',
                  'شهر، اوقات شرعی، ظاهر',
                  () => context.go('/me/settings'),
                ),
                row(
                  'meMuhasaba',
                  CupertinoIcons.moon_stars,
                  'محاسبهٔ اعمال',
                  'مرور روزانه، فقط روی همین دستگاه',
                  () => context.go('/me/muhasaba'),
                ),
                row(
                  'meBookmarks',
                  CupertinoIcons.bookmark,
                  'نشان‌شده‌ها',
                  'آیه‌ها، ذکرها و حدیث‌های ذخیره‌شده',
                  () => context.go('/me/bookmarks'),
                ),
                row(
                  'meHabits',
                  CupertinoIcons.flame,
                  'عادت‌ها',
                  'به‌زودی · M9',
                  null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `/me/settings`: the settings page over the live sky.
class MeSettingsPage extends StatelessWidget {
  const MeSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    return SettingsPage(
      controller: session.settings,
      catalog: session.catalog,
      isDark: session.isDark(context),
    );
  }
}

/// Greeting by time of day for [now] (ME-01).
String greetingFor(DateTime now) {
  final h = now.hour;
  if (h >= 4 && h < 12) return 'صبح بخیر';
  if (h >= 12 && h < 17) return 'روز بخیر';
  if (h >= 17 && h < 20) return 'عصر بخیر';
  return 'شب بخیر';
}

/// ME-01: a greeting and two small stats. No badges, no leaderboards.
class MeHeader extends StatelessWidget {
  const MeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final isDark = session.isDark(context);
    final c = AppColors.of(isDark);
    final reading = session.quran.reading..load();
    final journal = session.muhasaba.journal..load();
    return ListenableBuilder(
      listenable: Listenable.merge([reading, journal]),
      builder: (context, _) {
        Widget stat(String key, IconData icon, int n, String label) => Expanded(
          child: Row(
            key: ValueKey(key),
            children: [
              Icon(icon, size: 18, color: c.accent),
              const SizedBox(width: Space.xs),
              Flexible(
                child: Text(
                  '${faDigits('$n')} $label',
                  style: AppText.label.c(c.textSecondary),
                ),
              ),
            ],
          ),
        );
        return LiquidGlassCard(
          isDark: isDark,
          borderRadius: Radii.cardBr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                greetingFor(AppClock.now()),
                key: const ValueKey('meGreeting'),
                style: AppText.title.c(c.textPrimary),
              ),
              const SizedBox(height: Space.md),
              Row(
                children: [
                  stat(
                    'meReadingStreak',
                    CupertinoIcons.book,
                    reading.streak,
                    'روز پیاپی تلاوت',
                  ),
                  stat(
                    'meDaysReviewed',
                    CupertinoIcons.moon_stars,
                    journal.reviewedDays,
                    'شب مرور',
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
