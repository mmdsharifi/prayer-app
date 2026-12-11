import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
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
                  'به‌زودی · M6',
                  null,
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
