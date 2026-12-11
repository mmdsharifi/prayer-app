import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/hadith/hadith.dart';
import '../design/design_system.dart';
import '../widgets/glass_card.dart';

/// The Hero tag shared by the Home card and the detail page (HOME-03).
String hadithHeroTag(String id) => 'hadith-ar-$id';

/// Opaque page frame for hadith routes pushed over the shell.
class HadithPageFrame extends StatelessWidget {
  final String title;
  final bool isDark;
  final Widget child;
  final List<Widget> actions;
  const HadithPageFrame({
    super.key,
    required this.title,
    required this.isDark,
    required this.child,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final bg = isDark ? Palette.slate950 : Palette.slate50;
    return Theme(
      data: AppTheme.build(isDark: isDark),
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: c.textPrimary),
          title: Text(title, style: AppText.title.c(c.textPrimary)),
          actions: actions,
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The Arabic text, flying between the Home card and the detail page.
class HadithArabicHero extends StatelessWidget {
  final Hadith hadith;
  final bool isDark;
  final int? maxLines;
  const HadithArabicHero({
    super.key,
    required this.hadith,
    required this.isDark,
    this.maxLines,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return Hero(
      tag: hadithHeroTag(hadith.id),
      child: Material(
        type: MaterialType.transparency,
        child: Text(
          hadith.arabic,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          maxLines: maxLines,
          overflow: maxLines == null ? null : TextOverflow.ellipsis,
          style: AppText.arabic.c(isDark ? Palette.amber50 : c.textPrimary),
        ),
      ),
    );
  }
}

class HadithTag extends StatelessWidget {
  final String text;
  final Color color;
  const HadithTag({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: Space.sm,
      vertical: Space.xxs,
    ),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: Radii.smBr,
    ),
    child: Text(text, style: AppText.caption.c(color)),
  );
}

/// One hadith in a list: title, two lines of Persian, the grade.
class HadithListTile extends StatelessWidget {
  final Hadith hadith;
  final bool isDark;
  const HadithListTile({super.key, required this.hadith, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final h = hadith;
    return LiquidGlassCard(
      key: ValueKey('hadith-${h.id}'),
      isDark: isDark,
      padding: Space.cardPaddingCompact,
      onTap: () => context.push('/hadith/${h.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (h.title.isNotEmpty && h.title != h.persian)
            Text(
              h.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.itemTitle.c(c.textPrimary),
            ),
          const SizedBox(height: Space.xxs),
          Text(
            h.persian,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.body.c(c.textSecondary),
          ),
          if (h.reference.isNotEmpty) ...[
            const SizedBox(height: Space.xs),
            Text(
              h.reference,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.c(c.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Home's daily hadith (HDT-04); tapping opens `/hadith/:id` (HOME-03).
class DailyHadithCard extends StatelessWidget {
  final Hadith hadith;
  final bool isDark;
  final VoidCallback onTap;
  const DailyHadithCard({
    super.key,
    required this.hadith,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final h = hadith;
    final bodyColor = isDark
        ? c.textPrimary.withValues(alpha: 0.92)
        : Palette.slate700;
    return LiquidGlassCard(
      key: const ValueKey('dailyHadith'),
      isDark: isDark,
      padding: Space.cardPadding,
      borderRadius: Radii.cardBr,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitle(
            'حدیث روز',
            subtitle: h.title.isNotEmpty && h.title != h.persian
                ? h.title
                : null,
            icon: CupertinoIcons.quote_bubble_fill,
            iconColor: c.accent,
            isDark: isDark,
          ),
          CardDivider(isDark: isDark),
          if (h.arabic.isNotEmpty) ...[
            HadithArabicHero(hadith: h, isDark: isDark, maxLines: 4),
            CardDivider(isDark: isDark),
          ],
          Text(
            h.persian,
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
            style: AppText.body.copyWith(color: bodyColor, height: 1.7),
          ),
          if (h.reference.isNotEmpty) ...[
            const SizedBox(height: Space.md),
            Text(
              h.reference,
              style: AppText.caption.copyWith(
                color: c.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
