import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/azkar_controller.dart';
import '../../core/bookmarks.dart';
import '../../core/dhikr_model.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../design/design_system.dart';
import '../widgets/bookmark_toggle.dart';
import 'azkar_formatters.dart';
import 'widgets/story_card_interactive.dart';
import 'widgets/dhikr_arabic_text.dart';
import 'widgets/dhikr_audio_button.dart';
import 'widgets/dhikr_copy_button.dart';
import 'widgets/story_counter_button.dart';
import 'widgets/story_segmented_bar.dart';

// ─────────────────────── Story / Focus View ───────────────────────

class AzkarStoryView extends StatelessWidget {
  final AzkarController controller;
  final bool isDark;

  const AzkarStoryView({
    super.key,
    required this.controller,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final list = controller.currentList;
    if (list.isEmpty) {
      return const Center(child: Text('موردی برای نمایش وجود ندارد.'));
    }

    final c = AppColors.of(isDark);
    final currentIndex = controller.storyIndex;
    final dhikr = list[currentIndex];
    final currentCount = controller.getCount(dhikr.id);
    final isDone = controller.isDhikrCompleted(dhikr.id, dhikr.count);

    return Column(
      children: [
        // 1. Interactive Segmented Progress Bar (Top)
        _buildSegmentedBars(list, currentIndex, isDark),

        // 2. Focused Dhikr Area
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final screenWidth = constraints.maxWidth;
              final isPhone = screenWidth < 600;
              final isTablet = screenWidth >= 600 && screenWidth < 960;
              final isDesktop = screenWidth >= 960;

              // Responsive font size for Arabic Dhikr Box
              final double arabicFontSize = isDesktop
                  ? 27.0
                  : (isTablet ? 23.5 : 19.5);
              final double cardMaxWidth = isDesktop
                  ? 920
                  : (isTablet ? 800 : 600);

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isPhone ? 16 : 32,
                        vertical: isPhone ? 16 : 24,
                      ),
                      child: Container(
                        constraints: BoxConstraints(maxWidth: cardMaxWidth),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Motion.standard,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) {
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0.04, 0),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            );
                          },
                          child: StoryCardInteractive(
                            key: ValueKey<String>('story_${dhikr.id}'),
                            onTap: () => controller.handleStoryAction(dhikr),
                            child: Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Palette.slate900.withValues(alpha: 0.75)
                                    : Palette.white.withValues(alpha: 0.90),
                                borderRadius: Radii.lgBr,
                                border: Border.all(
                                  color: isDone
                                      ? Palette.emerald500.withValues(
                                          alpha: 0.4,
                                        )
                                      : (isDark ? c.divider : Palette.slate200),
                                  width: isDone ? 1.2 : 0.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Palette.black.withValues(
                                      alpha: isDark ? 0.25 : 0.04,
                                    ),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Top Header: Number in small box + Title + Repeat count
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      12,
                                      14,
                                      8,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                (isDone
                                                        ? Palette.emerald500
                                                        : Palette.sky600)
                                                    .withValues(
                                                      alpha: isDark
                                                          ? 0.20
                                                          : 0.12,
                                                    ),
                                            borderRadius: Radii.smBr,
                                          ),
                                          child: Text(
                                            faDigits('${currentIndex + 1}'),
                                            style: AppText.label.copyWith(
                                              color: isDone
                                                  ? Palette.emerald500
                                                  : c.accent,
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
                                        // DHK-03: save this dhikr.
                                        DhikrAudioButton(
                                          dhikr: dhikr,
                                          color: c.textMuted,
                                        ),
                                        DhikrCopyButton(
                                          dhikr: dhikr,
                                          color: c.textMuted,
                                        ),
                                        BookmarkToggle(
                                          type: BookmarkType.dhikr,
                                          id: dhikr.id,
                                          label: formatDhikrHeaderTitle(dhikr),
                                          detail: dhikr.arabic,
                                          color: c.textMuted,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Main Arabic Typography (Spacious, prominent)
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isPhone ? 16 : 28,
                                      vertical: isPhone ? 28 : 42,
                                    ),
                                    child: DhikrArabicText(
                                      dhikr.arabic,
                                      textAlign: TextAlign.center,
                                      style: AppText.arabic.copyWith(
                                        color: isDark
                                            ? Palette.amber50
                                            : c.textPrimary,
                                        fontSize: arabicFontSize,
                                      ),
                                    ),
                                  ),

                                  // Bottom Expand / Collapse Bar
                                  if (dhikr.translationFa.isNotEmpty ||
                                      dhikr.translationKu.isNotEmpty ||
                                      dhikr.virtue.isNotEmpty ||
                                      dhikr.source.isNotEmpty) ...[
                                    InkWell(
                                      onTap: () => controller.toggleDetails(),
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
                                              ? Palette.white.withValues(
                                                  alpha: 0.02,
                                                )
                                              : Palette.slate50,
                                          borderRadius:
                                              const BorderRadius.vertical(
                                                bottom: Radius.circular(16),
                                              ),
                                          border: Border(
                                            top: BorderSide(
                                              color: isDark
                                                  ? c.subtleFill
                                                  : Palette.slate100,
                                              width: 0.8,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              controller.isDetailsExpanded
                                                  ? CupertinoIcons.chevron_up
                                                  : CupertinoIcons.chevron_down,
                                              size: 12,
                                              color: c.textMuted,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              controller.isDetailsExpanded
                                                  ? 'مشاهده کمتر'
                                                  : 'مشاهده بیشتر',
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

                                    // Smooth Animated Details Content
                                    AnimatedSize(
                                      duration: const Duration(
                                        milliseconds: 280,
                                      ),
                                      curve: Motion.emphasized,
                                      alignment: Alignment.topCenter,
                                      child: controller.isDetailsExpanded
                                          ? Container(
                                              padding: const EdgeInsets.all(16),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? Palette.black.withValues(
                                                        alpha: 0.25,
                                                      )
                                                    : Palette.slate50,
                                                borderRadius:
                                                    const BorderRadius.vertical(
                                                      bottom: Radius.circular(
                                                        16,
                                                      ),
                                                    ),
                                              ),
                                              child:
                                                  _buildUnifiedDetailsContent(
                                                    dhikr,
                                                    isDark,
                                                    isPhone,
                                                  ),
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // 3. Fixed Bottom Control Bar (Previous, Counter, Next)
        _buildBottomControls(
          dhikr: dhikr,
          currentCount: currentCount,
          isDone: isDone,
          currentIndex: currentIndex,
          totalCount: list.length,
          isDark: isDark,
          isPhone: MediaQuery.sizeOf(context).width < 600,
        ),
      ],
    );
  }

  Widget _buildBottomControls({
    required DhikrItem dhikr,
    required int currentCount,
    required bool isDone,
    required int currentIndex,
    required int totalCount,
    required bool isDark,
    required bool isPhone,
  }) {
    final c = AppColors.of(isDark);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? Palette.slate950.withValues(alpha: 0.92)
            : Palette.white.withValues(alpha: 0.95),
        border: Border(
          top: BorderSide(
            color: isDark ? c.divider : Palette.slate200,
            width: 0.8,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Palette.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildNavBtn(
                  icon: CupertinoIcons.chevron_right,
                  tooltip: 'ذکر قبلی (کلید راست →)',
                  isEnabled: currentIndex > 0,
                  onTap: () => controller.prevStory(),
                  isDark: isDark,
                ),
                const SizedBox(width: 14),
                if (isPhone)
                  Expanded(
                    child: _buildCounterButton(
                      dhikr,
                      currentCount,
                      isDone,
                      isDark,
                      fill: true,
                    ),
                  )
                else
                  Flexible(
                    child: _buildCounterButton(
                      dhikr,
                      currentCount,
                      isDone,
                      isDark,
                    ),
                  ),
                const SizedBox(width: 14),
                _buildNavBtn(
                  icon: CupertinoIcons.chevron_left,
                  tooltip: 'ذکر بعدی (کلید چپ ←)',
                  isEnabled: currentIndex < totalCount - 1,
                  onTap: () => controller.nextStory(),
                  isDark: isDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavBtn({
    required IconData icon,
    required String tooltip,
    required bool isEnabled,
    required VoidCallback? onTap,
    required bool isDark,
  }) {
    final c = AppColors.of(isDark);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isEnabled ? onTap : null,
          borderRadius: Radii.lgBr,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: isEnabled ? 0.09 : 0.03)
                  : Colors.black.withValues(alpha: isEnabled ? 0.06 : 0.02),
              borderRadius: Radii.lgBr,
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: isEnabled ? 0.14 : 0.04)
                    : Colors.black.withValues(alpha: isEnabled ? 0.09 : 0.03),
                width: 1.0,
              ),
            ),
            child: Center(
              child: Icon(
                icon,
                size: 20,
                color: isEnabled
                    ? c.textPrimary
                    : (isDark ? Colors.white24 : Colors.black26),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedBars(
    List<DhikrItem> list,
    int currentIndex,
    bool isDark,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: List.generate(list.length, (idx) {
          final isPast = idx < currentIndex;
          final isCurrent = idx == currentIndex;
          final itemDone = controller.isDhikrCompleted(
            list[idx].id,
            list[idx].count,
          );

          return SegmentedBarItem(
            item: list[idx],
            index: idx,
            isCurrent: isCurrent,
            isPast: isPast,
            isDone: itemDone,
            isDark: isDark,
            onTap: () => controller.setStoryIndex(idx),
          );
        }),
      ),
    );
  }

  Widget _buildCounterButton(
    DhikrItem dhikr,
    int currentCount,
    bool isDone,
    bool isDark, {
    bool fill = false,
  }) {
    return StoryCounterButton(
      fill: fill,
      dhikr: dhikr,
      currentCount: currentCount,
      isDone: isDone,
      isDark: isDark,
      onTap: () => controller.handleStoryAction(dhikr),
    );
  }

  Widget _buildUnifiedDetailsContent(
    DhikrItem dhikr,
    bool isDark,
    bool isPhone,
  ) {
    final c = AppColors.of(isDark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Persian Translation
        if (dhikr.translationFa.isNotEmpty) ...[
          buildDetailSection(
            title: 'ترجمه فارسی',
            content: dhikr.translationFa,
            icon: CupertinoIcons.text_quote,
            iconColor: c.textMuted,
            textColor: isDark
                ? Palette.white.withValues(alpha: 0.92)
                : Palette.slate800,
            isDark: isDark,
          ),
          const SizedBox(height: 14),
        ],

        // Kurdish Translation
        if (dhikr.translationKu.isNotEmpty) ...[
          buildDetailSection(
            title: 'مانای کوردی سۆرانی',
            content: dhikr.translationKu,
            icon: CupertinoIcons.globe,
            iconColor: c.textMuted,
            textColor: isDark
                ? Palette.white.withValues(alpha: 0.88)
                : Palette.slate800,
            isDark: isDark,
          ),
          const SizedBox(height: 14),
        ],

        // Virtue
        if (dhikr.virtue.isNotEmpty) ...[
          buildDetailSection(
            title: 'فضیلت و پاداش ذکر',
            content: dhikr.virtue,
            icon: CupertinoIcons.sparkles,
            iconColor: c.textMuted,
            textColor: isDark ? Colors.white70 : Palette.slate700,
            isDark: isDark,
          ),
          const SizedBox(height: 14),
        ],

        // Hadith Source
        if (dhikr.source.isNotEmpty) ...[
          buildDetailSection(
            title: 'منبع و تخریج حدیث',
            content: dhikr.source,
            icon: CupertinoIcons.bookmark,
            iconColor: isDark ? Palette.slate500 : Palette.slate400,
            textColor: c.textMuted,
            isDark: isDark,
            isSmall: true,
          ),
        ],
      ],
    );
  }

  /// Titled section used in the dhikr details panel (shared with the list view).
  static Widget buildDetailSection({
    required String title,
    required String content,
    required IconData icon,
    required Color iconColor,
    required Color textColor,
    required bool isDark,
    bool isSmall = false,
  }) {
    final titleGrey = AppColors.of(isDark).textMuted;
    final bodyText = isDark
        ? Palette.white.withValues(alpha: 0.90)
        : Palette.slate800;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: titleGrey, size: isSmall ? 12 : 13),
            const SizedBox(width: 5),
            Text(
              title,
              style: TextStyle(
                color: titleGrey,
                fontSize: isSmall ? 11.5 : 12.0,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        SelectableText(
          content,
          style: isSmall
              ? AppText.label.copyWith(
                  color: isDark ? Colors.white60 : Palette.slate500,
                  fontWeight: FontWeight.w500,
                  height: 1.8,
                )
              : AppText.reading.c(bodyText),
        ),
      ],
    );
  }
}
