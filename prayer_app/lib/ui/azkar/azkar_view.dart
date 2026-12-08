import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/azkar_controller.dart';
import '../../core/prayer_schedule.dart' show faDigits;
import '../../core/prayer_data.dart';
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

/// Fullscreen or Modal View for Morning & Evening Adhkar
class AzkarView extends StatefulWidget {
  final PrayerData data;
  final AzkarController? controller;
  final String initialCategory; // 'morning' | 'evening'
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
  });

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
        final targetIdx = widget.initialIndex ?? _controller.getResumeIndex(widget.initialCategory);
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
      final targetIdx = widget.initialIndex ?? _controller.getResumeIndex(widget.initialCategory);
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
    final justCompleted = isDone && !_lastCategoryDone && category == _lastCategory;
    _lastCategory = category;
    _lastCategoryDone = isDone;
    return justCompleted;
  }

  void _checkCategoryCompletion() {
    if (_recordCompletion()) {
      Future.delayed(const Duration(milliseconds: 380), () {
        if (!mounted) return;
        final isMorning = _controller.activeCategory == 'morning';
        AzkarCompletionDialog.show(
          context,
          categoryTitle: isMorning ? 'اذکار صبح' : 'اذکار شام',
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
              backgroundColor: isDark ? const Color(0xFF070D1A) : const Color(0xFFF1F5F9),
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
                              ? [
                                  const Color(0xFF0F172A),
                                  const Color(0xFF070D1A),
                                ]
                              : [
                                  const Color(0xFFE2E8F0),
                                  const Color(0xFFF8FAFC),
                                ],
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
                            switchInCurve: Curves.easeOutCubic,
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
    final progress = _controller.getProgress();
    final counts = _controller.getProgressCounts();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF0F172A).withValues(alpha: 0.85)
            : Colors.white.withValues(alpha: 0.90),
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : const Color(0xFFE2E8F0),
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
                isMorning ? CupertinoIcons.sun_max_fill : CupertinoIcons.moon_stars_fill,
                size: 15,
                color: isMorning
                    ? (isDark ? const Color(0xFFFDE68A) : const Color(0xFFD97706))
                    : (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7)),
              ),
              const SizedBox(width: 5),
              Text(
                isMorning ? 'اذکار صبح' : 'اذکار شام',
                style: TextStyle(
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: Text(
                  '•',
                  style: TextStyle(
                    color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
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
                        ? const Color(0xFF10B981)
                        : (progress > 0
                            ? const Color(0xFF0284C7)
                            : (isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706))),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${faDigits('${counts.completed}')}/${faDigits('${counts.total}')} خوانده‌شده',
                style: TextStyle(
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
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
                  : const Color(0xFFE2E8F0).withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFFCBD5E1),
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
              color: isDark ? Colors.white60 : const Color(0xFF64748B),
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
                    titleAndProgress,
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
                      onPressed: () => _controller.resetCategory(_controller.activeCategory),
                      icon: Icon(
                        CupertinoIcons.arrow_counterclockwise,
                        size: 13,
                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      ),
                      label: Text(
                        'ریست این بخش',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.white60 : const Color(0xFF64748B),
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
              titleAndProgress,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  viewToggle,
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'شروع مجدد این بخش',
                    icon: Icon(
                      CupertinoIcons.arrow_counterclockwise,
                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      size: 18,
                    ),
                    onPressed: () => _controller.resetCategory(_controller.activeCategory),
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
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: isActive
                  ? (isDark
                      ? Colors.white.withValues(alpha: 0.15)
                      : Colors.white)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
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
                  ? (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7))
                  : (isDark ? Colors.white60 : const Color(0xFF64748B)),
            ),
          ),
        ),
      ),
    );
  }
}
