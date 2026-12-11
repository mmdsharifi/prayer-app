import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/azkar_controller.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../core/prayer_data.dart';
import '../design/design_system.dart';
import 'azkar_completion_dialog.dart';
import 'azkar_list_view.dart';
import 'azkar_story_view.dart';

export 'azkar_formatters.dart';
export 'azkar_list_view.dart';
export 'azkar_story_view.dart';
export 'widgets/smooth_count_text.dart';
export 'widgets/story_card_interactive.dart';
export 'widgets/story_counter_button.dart';
export 'widgets/story_segmented_bar.dart';

/// Fullscreen view of one dhikr set: morning, evening, or any set the
/// controller has registered (DHK-02), as a list or a story.
class AzkarView extends StatefulWidget {
  final PrayerData data;
  final AzkarController? controller;
  final String initialCategory; // 'morning' | 'evening' | a registered set

  /// Header title and icon; morning/evening have their own defaults.
  final String? title;
  final IconData? icon;
  final bool initialStoryMode;
  final int? initialIndex;
  final bool isDark;

  const AzkarView({
    super.key,
    required this.data,
    this.controller,
    this.initialCategory = 'morning',
    this.initialStoryMode = false,
    this.initialIndex,
    this.isDark = true,
    this.title,
    this.icon,
  });

  /// [title], or the morning/evening name for [category].
  String titleFor(String category) =>
      title ?? (category == 'evening' ? 'اذکار شام' : 'اذکار صبح');

  @override
  State<AzkarView> createState() => _AzkarViewState();
}

class _AzkarViewState extends State<AzkarView> {
  late AzkarController _controller;
  final FocusNode _focusNode = FocusNode();
  bool _ownsController = false;
  // Last observed completion state, so the dialog only appears when a
  // category goes from incomplete to complete while this view is open.
  String? _lastCategory;
  bool _lastCategoryDone = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_controller.activeCategory != widget.initialCategory) {
          _controller.setCategory(widget.initialCategory);
        }
        final targetIdx =
            widget.initialIndex ??
            _controller.getResumeIndex(widget.initialCategory);
        if (widget.initialStoryMode) {
          _controller.setStoryMode(true, initialIndex: targetIdx);
        } else {
          _controller.setStoryIndex(targetIdx);
        }
      });
    } else {
      _controller = AzkarController(
        morningList: widget.data.fullMorningAzkar,
        eveningList: widget.data.fullEveningAzkar,
        defaultCategory: widget.initialCategory,
      );
      _ownsController = true;
      final targetIdx =
          widget.initialIndex ??
          _controller.getResumeIndex(widget.initialCategory);
      if (widget.initialStoryMode) {
        _controller.setStoryMode(true, initialIndex: targetIdx);
      } else {
        _controller.setStoryIndex(targetIdx);
      }
    }

    _recordCompletion();
    _controller.addListener(_checkCategoryCompletion);
  }

  /// Records the current completion state; returns true only on the
  /// transition from incomplete to complete within the same category.
  bool _recordCompletion() {
    final category = _controller.activeCategory;
    final counts = _controller.getProgressCounts();
    final isDone = counts.total > 0 && counts.completed >= counts.total;
    final justCompleted =
        isDone && !_lastCategoryDone && category == _lastCategory;
    _lastCategory = category;
    _lastCategoryDone = isDone;
    return justCompleted;
  }

  void _checkCategoryCompletion() {
    if (_recordCompletion()) {
      Future.delayed(const Duration(milliseconds: 380), () {
        if (!mounted) return;
        AzkarCompletionDialog.show(
          context,
          categoryTitle: widget.titleFor(_controller.activeCategory),
          isDark: widget.isDark,
          onReturnToDashboard: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
        );
      });
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.removeListener(_checkCategoryCompletion);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;

    if (event.logicalKey == LogicalKeyboardKey.space) {
      final dhikr = _controller.currentStoryDhikr;
      if (dhikr != null && _controller.isStoryMode) {
        _controller.handleStoryAction(dhikr);
      }
    } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      if (_controller.isStoryMode) {
        _controller.nextStory();
      }
    } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      if (_controller.isStoryMode) {
        _controller.prevStory();
      }
    } else if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (_controller.isStoryMode) {
        _controller.setStoryMode(false);
      } else {
        Navigator.of(context).maybePop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              backgroundColor: isDark ? Palette.slate950 : Palette.slate100,
              body: Stack(
                children: [
                  // Subtle ambient background gradient
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.topCenter,
                          radius: 1.2,
                          colors: isDark
                              ? [Palette.slate900, Palette.slate950]
                              : [Palette.slate200, Palette.slate50],
                        ),
                      ),
                    ),
                  ),

                  SafeArea(
                    child: Column(
                      children: [
                        // Top Header Bar
                        _buildHeader(isDark),

                        // Main Content Area (Story Mode or List Mode)
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 280),
                            switchInCurve: Motion.standard,
                            switchOutCurve: Curves.easeInCubic,
                            child: _controller.isStoryMode
                                ? AzkarStoryView(
                                    key: const ValueKey('StoryView'),
                                    controller: _controller,
                                    isDark: isDark,
                                  )
                                : AzkarListView(
                                    key: const ValueKey('ListView'),
                                    controller: _controller,
                                    isDark: isDark,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    final c = AppColors.of(isDark);
    final progress = _controller.getProgress();
    final counts = _controller.getProgressCounts();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? Palette.slate900.withValues(alpha: 0.85)
            : Palette.white.withValues(alpha: 0.90),
        border: Border(
          bottom: BorderSide(
            color: isDark ? c.divider : Palette.slate200,
            width: 0.8,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 780;

          final isMorning = _controller.activeCategory == 'morning';

          Widget titleAndProgress = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.icon ??
                    (isMorning
                        ? CupertinoIcons.sun_max_fill
                        : CupertinoIcons.moon_stars_fill),
                size: 15,
                color: isMorning
                    ? (isDark ? c.highlight : c.highlightStrong)
                    : c.accent,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  widget.titleFor(_controller.activeCategory),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle.copyWith(color: c.textPrimary),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: Text(
                  '•',
                  style: TextStyle(
                    color: isDark ? Colors.white38 : Palette.slate400,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 2.4,
                  backgroundColor: isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : Colors.black.withValues(alpha: 0.08),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    progress >= 1.0
                        ? Palette.emerald500
                        : (progress > 0
                              ? Palette.sky600
                              : (isDark ? Palette.amber500 : Palette.amber600)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${faDigits('${counts.completed}')}/${faDigits('${counts.total}')}'
                '${isNarrow ? '' : ' خوانده‌شده'}',
                style: TextStyle(
                  color: c.textMuted,
                  fontSize: 12.0,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          );

          Widget viewToggle = Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.35)
                  : Palette.slate200.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? c.divider : Palette.slate300,
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildModeBtn(
                  icon: CupertinoIcons.rectangle_grid_1x2_fill,
                  tooltip: 'نمای فهرست',
                  isActive: !_controller.isStoryMode,
                  onTap: () => _controller.setStoryMode(false),
                  isDark: isDark,
                ),
                const SizedBox(width: 3),
                _buildModeBtn(
                  icon: CupertinoIcons.rectangle_fill_on_rectangle_fill,
                  tooltip: 'نمای استوری',
                  isActive: _controller.isStoryMode,
                  onTap: () => _controller.setStoryMode(true),
                  isDark: isDark,
                ),
              ],
            ),
          );

          Widget closeBtn = IconButton(
            tooltip: 'بستن (Esc)',
            icon: Icon(
              CupertinoIcons.xmark_circle_fill,
              color: isDark ? Colors.white60 : c.textMuted,
              size: 24,
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          );

          if (isNarrow) {
            return Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: titleAndProgress),
                    Row(
                      children: [
                        viewToggle,
                        const SizedBox(width: 4),
                        closeBtn,
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () =>
                          _controller.resetCategory(_controller.activeCategory),
                      icon: Icon(
                        CupertinoIcons.arrow_counterclockwise,
                        size: 13,
                        color: isDark ? Colors.white60 : c.textMuted,
                      ),
                      label: Text(
                        'ریست این بخش',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.white60 : c.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          }

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: titleAndProgress),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  viewToggle,
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'شروع مجدد این بخش',
                    icon: Icon(
                      CupertinoIcons.arrow_counterclockwise,
                      color: isDark ? Colors.white60 : c.textMuted,
                      size: 18,
                    ),
                    onPressed: () =>
                        _controller.resetCategory(_controller.activeCategory),
                  ),
                  const SizedBox(width: 4),
                  closeBtn,
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildModeBtn({
    required IconData icon,
    required String tooltip,
    required bool isActive,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final c = AppColors.of(isDark);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: Radii.smBr,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: isActive
                  ? (isDark
                        ? Palette.white.withValues(alpha: 0.15)
                        : Palette.white)
                  : Colors.transparent,
              borderRadius: Radii.smBr,
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              icon,
              size: 16,
              color: isActive
                  ? c.accent
                  : (isDark ? Colors.white60 : c.textMuted),
            ),
          ),
        ),
      ),
    );
  }
}
