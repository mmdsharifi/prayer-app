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
    return LiquidGlassCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      borderRadius: Radii.cardBr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CardTitle(
          'حدیث روز',
          icon: CupertinoIcons.quote_bubble_fill,
          iconColor: c.accent,
          isDark: isDark,
        ),
        Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          height: 1,
          color: c.divider,
        ),
        Text(
          'پیامبر (ص) می‌فرمایند:',
          style: AppText.label.copyWith(
            color: c.textMuted,
            fontSize: 12.0,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
            child: Text(
              h['ar'] ?? '',
              style: AppText.label.copyWith(
                color: isDark ? Palette.amber50 : c.textPrimary,
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                height: 1.9,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          height: 1,
          color: c.divider,
        ),
        Text(
          h['fa'] ?? '',
          style: AppText.body.copyWith(
            color: isDark ? c.textPrimary.withValues(alpha: 0.92) : Palette.slate700,
            height: 1.7,
          ),
        ),
        if ((h['ku'] ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            h['ku'] ?? '',
            style: AppText.body.copyWith(
              color: c.highlight,
              fontSize: 12.0,
              height: 1.7,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          'صحیح مسلم — اربعین النووی',
          style: AppText.label.copyWith(
            color: c.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ]),
    );
  }
}
