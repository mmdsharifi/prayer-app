import 'package:flutter/cupertino.dart';
import '../../../core/prayer_schedule.dart' show jalaliToday;
import '../../design/design_system.dart';
import '../../widgets/glass_card.dart';

class HadithCard extends StatelessWidget {
  final dynamic data;
  final DateTime now;
  final bool isDark;

  const HadithCard({
    super.key,
    required this.data,
    required this.now,
    this.isDark = true,
  });

  @override
  Widget build(BuildContext context) {
    final dynamic hadithsList = data.hadiths;
    if (hadithsList is! List || hadithsList.isEmpty) {
      return const SizedBox.shrink();
    }
    final c = AppColors.of(isDark);
    final jt = jalaliToday(now);
    final h = hadithsList[jt.day % hadithsList.length];
    final bodyColor = isDark ? c.textPrimary.withValues(alpha: 0.92) : Palette.slate700;
    return LiquidGlassCard(
      isDark: isDark,
      padding: Space.cardPadding,
      borderRadius: Radii.cardBr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardTitle(
          'حدیث روز',
          subtitle: 'پیامبر (ص) می‌فرمایند',
          icon: CupertinoIcons.quote_bubble_fill,
          iconColor: c.accent,
          isDark: isDark,
        ),
        CardDivider(isDark: isDark),
        Text(
          h['ar'] ?? '',
          style: AppText.arabicCompact.c(isDark ? Palette.amber50 : c.textPrimary),
          textAlign: TextAlign.center,
        ),
        CardDivider(isDark: isDark),
        Text(h['fa'] ?? '', style: AppText.body.copyWith(color: bodyColor, height: 1.7)),
        if ((h['ku'] ?? '').isNotEmpty) ...[
          const SizedBox(height: Space.sm),
          Text(h['ku'] ?? '', style: AppText.body.copyWith(color: c.highlight, height: 1.7)),
        ],
        const SizedBox(height: Space.md),
        Text(
          'صحیح مسلم — اربعین النووی',
          style: AppText.caption.copyWith(color: c.textMuted, fontWeight: FontWeight.w500),
        ),
      ]),
    );
  }
}
