import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/azkar_controller.dart';
import '../../core/dhikr_model.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../design/design_system.dart';
import '../widgets/bookmark_toggle.dart';
import '../../core/bookmarks.dart';
import '../widgets/pressable_scale.dart';
import 'azkar_formatters.dart';
import 'azkar_story_view.dart' show AzkarStoryView;
import 'widgets/dhikr_arabic_text.dart';
import 'widgets/dhikr_audio_button.dart';
import 'widgets/dhikr_copy_button.dart';
import 'widgets/smooth_count_text.dart';

// ─────────────────────── Accordion List View ───────────────────────

class AzkarListView extends StatelessWidget {
  final AzkarController controller;
  final bool isDark;

  const AzkarListView({
    super.key,
    required this.controller,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final list = controller.currentList;
    if (list.isEmpty) {
      return Center(
        child: Text(
          'موردی برای نمایش یافت نشد.',
          style: TextStyle(color: isDark ? Colors.white70 : Colors.black87),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 800;

        return Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView.builder(
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 24 : 16,
                vertical: 12,
              ),
              itemCount: list.length,
              itemBuilder: (context, index) {
                final dhikr = list[index];
                return AzkarListItemCard(
                  key: ValueKey(dhikr.id),
                  dhikr: dhikr,
                  index: index,
                  controller: controller,
                  isDark: isDark,
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Expandable card for a single dhikr in the list view.
class AzkarListItemCard extends StatefulWidget {
  final DhikrItem dhikr;
  final int index;
  final AzkarController controller;
  final bool isDark;

  const AzkarListItemCard({
    super.key,
    required this.dhikr,
    required this.index,
    required this.controller,
    required this.isDark,
  });

  @override
  State<AzkarListItemCard> createState() => _AzkarListItemCardState();
}

class _AzkarListItemCardState extends State<AzkarListItemCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final c = AppColors.of(isDark);
    final dhikr = widget.dhikr;
    final count = widget.controller.getCount(dhikr.id);
    final isDone = widget.controller.isDhikrCompleted(dhikr.id, dhikr.count);

    return PressableScale(
      onTap: () => widget.controller.incrementCount(dhikr),
      pressedScale: 0.985,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isDark
              ? Palette.slate900.withValues(alpha: 0.75)
              : Palette.white.withValues(alpha: 0.90),
          borderRadius: Radii.lgBr,
          border: Border.all(
            color: isDone
                ? Palette.emerald500.withValues(alpha: 0.4)
                : (isDark ? c.divider : Palette.slate200),
            width: isDone ? 1.2 : 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Palette.black.withValues(alpha: isDark ? 0.25 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: Column(
            children: [
              // Top Item Header: Title, Order & Interactive Counter
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Title & Order badge
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (isDone ? Palette.emerald500 : Palette.sky600)
                                      .withValues(alpha: isDark ? 0.20 : 0.12),
                              borderRadius: Radii.smBr,
                            ),
                            child: Text(
                              faDigits('${widget.index + 1}'),
                              style: AppText.label.copyWith(
                                color: isDone ? Palette.emerald500 : c.accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              formatDhikrHeaderTitle(dhikr),
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 13.0,
                                fontWeight: FontWeight.w800,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    DhikrAudioButton(dhikr: dhikr, color: c.textMuted),
                    DhikrCopyButton(dhikr: dhikr, color: c.textMuted),
                    BookmarkToggle(
                      type: BookmarkType.dhikr,
                      id: dhikr.id,
                      label: formatDhikrHeaderTitle(dhikr),
                      detail: dhikr.arabic,
                      color: c.textMuted,
                      size: 18,
                    ),

                    // Interactive Tap Counter Pill with Smooth Animated Counter Number
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isDone
                            ? Palette.emerald500.withValues(
                                alpha: isDark ? 0.25 : 0.15,
                              )
                            : Palette.sky600.withValues(
                                alpha: isDark ? 0.22 : 0.12,
                              ),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: isDone
                              ? Palette.emerald500.withValues(alpha: 0.5)
                              : Palette.sky600.withValues(alpha: 0.3),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isDone
                                ? CupertinoIcons.check_mark_circled_solid
                                : CupertinoIcons.hand_draw_fill,
                            size: 13,
                            color: isDone ? Palette.emerald500 : c.accent,
                          ),
                          const SizedBox(width: 5),
                          SmoothAnimatedCountText(
                            text:
                                '${faDigits('$count')}/${faDigits('${dhikr.count}')}',
                            style: AppText.label.copyWith(
                              color: isDone
                                  ? (isDark ? Palette.emerald300 : c.active)
                                  : c.accent,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Prominent Arabic Text (Always shown)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: DhikrArabicText(
                  dhikr.arabic,
                  style: AppText.arabic.c(
                    isDark ? Palette.amber50 : c.textPrimary,
                  ),
                ),
              ),

              // Divider and Expand/Collapse Bar
              InkWell(
                onTap: () => setState(() => _isExpanded = !_isExpanded),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Palette.white.withValues(alpha: 0.02)
                        : Palette.slate50,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(16),
                    ),
                    border: Border(
                      top: BorderSide(
                        color: isDark ? c.subtleFill : Palette.slate100,
                        width: 0.8,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isExpanded
                            ? CupertinoIcons.chevron_up
                            : CupertinoIcons.chevron_down,
                        size: 12,
                        color: c.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _isExpanded ? 'مشاهده کمتر' : 'مشاهده بیشتر',
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 11.0,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Smooth Animated Expanded Details Section
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Motion.emphasized,
                alignment: Alignment.topCenter,
                child: _isExpanded
                    ? Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Palette.black.withValues(alpha: 0.25)
                              : Palette.slate50,
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(16),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AzkarStoryView.buildDetailSection(
                              title: 'ترجمه فارسی',
                              content: dhikr.translationFa,
                              icon: CupertinoIcons.chat_bubble_text_fill,
                              iconColor: Palette.sky400,
                              textColor: isDark
                                  ? Palette.white.withValues(alpha: 0.9)
                                  : Palette.slate800,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 12),
                            AzkarStoryView.buildDetailSection(
                              title: 'مانای کوردی سۆرانی',
                              content: dhikr.translationKu,
                              icon: CupertinoIcons.globe,
                              iconColor: Palette.amber500,
                              textColor: isDark
                                  ? Palette.amber200
                                  : const Color(0xFF92400E),
                              isDark: isDark,
                            ),
                            if (dhikr.virtue.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              AzkarStoryView.buildDetailSection(
                                title: 'فضیلت و پاداش',
                                content: dhikr.virtue,
                                icon: CupertinoIcons.sparkles,
                                iconColor: Palette.emerald500,
                                textColor: isDark
                                    ? const Color(0xFFA7F3D0)
                                    : const Color(0xFF065F46),
                                isDark: isDark,
                              ),
                            ],
                            if (dhikr.source.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              AzkarStoryView.buildDetailSection(
                                title: 'منبع حدیث',
                                content: dhikr.source,
                                icon: CupertinoIcons.bookmark_fill,
                                iconColor: const Color(0xFF818CF8),
                                textColor: c.textMuted,
                                isDark: isDark,
                                isSmall: true,
                              ),
                            ],
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
