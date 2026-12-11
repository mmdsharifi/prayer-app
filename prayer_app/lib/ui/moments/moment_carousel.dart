import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/moments/moment_engine.dart';
import '../design/design_system.dart';
import '../widgets/glass_card.dart';

/// Persian labels for a rule's grade and kind (MOM-27).
String gradeLabel(Grade g) => switch (g) {
  Grade.sahih => 'صحیح',
  Grade.hasan => 'حسن',
  Grade.daif => 'ضعیف',
  Grade.disputed => 'مورد اختلاف',
};

String kindLabel(Kind k) => switch (k) {
  Kind.quran => 'قرآن',
  Kind.marfu => 'حدیث',
  Kind.mawquf => 'موقوف',
};

/// An icon that hints at what kind of moment it is.
IconData momentIcon(MomentRule r) {
  final w = r.when.isEmpty ? null : r.when.first;
  switch (w?.weather) {
    case WeatherTrigger.rain:
    case WeatherTrigger.heavyRain:
      return CupertinoIcons.cloud_rain_fill;
    case WeatherTrigger.rainStopped:
      return CupertinoIcons.cloud_sun_fill;
    case WeatherTrigger.thunder:
      return CupertinoIcons.cloud_bolt_fill;
    case WeatherTrigger.wind:
      return CupertinoIcons.wind;
    case WeatherTrigger.snow:
      return CupertinoIcons.snow;
    case null:
  }
  return switch (r.id) {
    'MOM-01' || 'MOM-02' => CupertinoIcons.sunrise_fill,
    'MOM-03' => CupertinoIcons.sunset_fill,
    'MOM-06' => CupertinoIcons.book_fill,
    'MOM-12b' => CupertinoIcons.bed_double_fill,
    'MOM-12' || 'MOM-13' || 'MOM-16b' || 'MOM-18' => CupertinoIcons.moon_stars_fill,
    'MOM-14' || 'MOM-15' || 'MOM-16' || 'MOM-16s' || 'MOM-16c' || 'MOM-19b' =>
      CupertinoIcons.moon_fill,
    _ => CupertinoIcons.sparkles,
  };
}

/// The Home "Moments" carousel (MOM-30…33): the engine's picks, paged
/// horizontally with a page indicator. One card shows on its own.
class MomentCarousel extends StatefulWidget {
  final List<Recommendation> items;
  final bool isDark;
  final ValueChanged<Recommendation> onOpen;
  final ValueChanged<Recommendation> onHide;

  const MomentCarousel({
    super.key,
    required this.items,
    required this.isDark,
    required this.onOpen,
    required this.onHide,
  });

  /// Card height; the carousel needs a fixed one to page.
  static const double cardHeight = 196;

  @override
  State<MomentCarousel> createState() => _MomentCarouselState();
}

class _MomentCarouselState extends State<MomentCarousel> {
  PageController? _pages;
  double _fraction = 0;

  /// What is on screen: the old list while removed cards fade out.
  late List<Recommendation> _shown = widget.items;
  Set<String> _leaving = const {};
  Timer? _swap;

  @override
  void didUpdateWidget(MomentCarousel old) {
    super.didUpdateWidget(old);
    final next = widget.items;
    final nextIds = {for (final r in next) r.id};
    final removed = {
      for (final r in _shown)
        if (!nextIds.contains(r.id)) r.id,
    };
    _swap?.cancel();
    if (removed.isEmpty) {
      _show(next);
      return;
    }
    // Fade the removed cards out first, then drop them (listInsert).
    _leaving = removed;
    _swap = Timer(Motion.of(context, Motion.listInsert).duration, () {
      if (mounted) setState(() => _show(widget.items));
    });
  }

  void _show(List<Recommendation> next) {
    final current = _currentId;
    final before = _shown.indexWhere((r) => r.id == current);
    _shown = next;
    _leaving = const {};
    final i = next.indexWhere((r) => r.id == current);
    final pages = _pages;
    // Keep the card the user is on; never interrupt a drag needlessly.
    if (pages != null && pages.hasClients && i != before) {
      final target = i >= 0 ? i : 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (pages.hasClients && target < _shown.length) pages.jumpToPage(target);
      });
    }
  }

  String? get _currentId {
    final p = _pages;
    if (p == null || !p.hasClients || _shown.isEmpty) return null;
    final i = (p.page ?? 0).round().clamp(0, _shown.length - 1);
    return _shown[i].id;
  }

  PageController _controllerFor(double fraction) {
    if (_pages == null || fraction != _fraction) {
      final initial = _pages != null && _pages!.hasClients
          ? (_pages!.page ?? 0).round()
          : 0;
      _pages?.dispose();
      _fraction = fraction;
      _pages = PageController(viewportFraction: fraction, initialPage: initial);
    }
    return _pages!;
  }

  @override
  void dispose() {
    _swap?.cancel();
    _pages?.dispose();
    super.dispose();
  }

  Future<void> _showMenu(Recommendation r) async {
    final c = AppColors.of(widget.isDark);
    final hide = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      // Solid, so the cards behind never show through the menu text.
      backgroundColor: widget.isDark ? Palette.slate900 : Palette.slate50,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.xl),
              child: Text(
                r.rule.title,
                style: AppText.cardTitle.c(c.textPrimary),
              ),
            ),
            const SizedBox(height: Space.sm),
            ListTile(
              key: const ValueKey('momentHideToday'),
              leading: Icon(CupertinoIcons.eye_slash, color: c.textSecondary),
              title: Text(
                'پنهان کردن برای امروز',
                style: AppText.body.c(c.textPrimary),
              ),
              onTap: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: Space.sm),
          ],
        ),
      ),
    );
    if (hide == true) widget.onHide(r);
  }

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context, Motion.listInsert);
    return AnimatedSize(
      duration: motion.duration,
      curve: motion.curve,
      alignment: Alignment.topCenter,
      child: _shown.isEmpty ? const SizedBox(width: double.infinity) : _body(),
    );
  }

  Widget _card(Recommendation r) => _FadeIn(
    key: ValueKey(r.id),
    visible: !_leaving.contains(r.id),
    child: MomentCard(
      recommendation: r,
      isDark: widget.isDark,
      onTap: () => widget.onOpen(r),
      onMenu: () => _showMenu(r),
    ),
  );

  Widget _body() {
    if (_shown.length == 1) {
      return SizedBox(
        height: MomentCarousel.cardHeight,
        child: _card(_shown.first),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // Neighbours peek in on phones; wide layouts show more of them.
        final fraction = constraints.maxWidth < 600 ? 0.9 : 0.62;
        final pages = _controllerFor(fraction);
        final reduced = Motion.of(context, Motion.carousel).isCrossFade;
        return Column(
          children: [
            SizedBox(
              height: MomentCarousel.cardHeight,
              child: ScrollConfiguration(
                // Let mouse and trackpad drag the pages on desktop and web.
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: PointerDeviceKind.values.toSet(),
                ),
                child: PageView(
                  key: const ValueKey('momentPages'),
                  controller: pages,
                  padEnds: false,
                  children: [
                    for (var i = 0; i < _shown.length; i++)
                      AnimatedBuilder(
                        key: ValueKey('page-${_shown[i].id}'),
                        animation: pages,
                        builder: (context, child) {
                          final page = pages.hasClients &&
                                  pages.position.haveDimensions
                              ? pages.page ?? 0
                              : pages.initialPage.toDouble();
                          final d = (page - i).abs().clamp(0.0, 1.0);
                          // Carousel pattern: scale 0.94 ↔ 1, opacity 0.6 ↔ 1.
                          return Opacity(
                            opacity: 1 - 0.4 * d,
                            child: Transform.scale(
                              scale: reduced ? 1 : 1 - 0.06 * d,
                              child: child,
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: Space.sm,
                          ),
                          child: _card(_shown[i]),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.sm),
            _PageDots(
              controller: pages,
              count: _shown.length,
              isDark: widget.isDark,
            ),
          ],
        );
      },
    );
  }
}

/// Fades a card in when it first appears and out when it is leaving.
class _FadeIn extends StatelessWidget {
  final bool visible;
  final Widget child;
  const _FadeIn({super.key, required this.visible, required this.child});

  @override
  Widget build(BuildContext context) {
    final m = Motion.of(context, Motion.listInsert);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: visible ? 1 : 0),
      duration: m.duration,
      curve: m.curve,
      builder: (context, v, child) => Opacity(opacity: v, child: child),
      child: child,
    );
  }
}

class _PageDots extends StatelessWidget {
  final PageController controller;
  final int count;
  final bool isDark;
  const _PageDots({
    required this.controller,
    required this.count,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final m = Motion.of(context, Motion.carousel);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final current = controller.hasClients &&
                controller.position.haveDimensions
            ? (controller.page ?? 0).round()
            : controller.initialPage;
        return Semantics(
          label: 'صفحه ${current + 1} از $count',
          child: Row(
            key: const ValueKey('momentDots'),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < count; i++)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => controller.animateToPage(
                    i,
                    duration: m.duration,
                    curve: m.curve,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(Space.xs),
                    child: AnimatedContainer(
                      duration: m.duration,
                      curve: m.curve,
                      width: i == current ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == current ? c.accent : c.divider,
                        borderRadius: BorderRadius.circular(Radii.pill),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// One Moment: title, the Arabic text, a note, and its source with grade
/// and kind (MOM-27). Tap opens it; long-press or "…" opens the menu.
class MomentCard extends StatelessWidget {
  final Recommendation recommendation;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  const MomentCard({
    super.key,
    required this.recommendation,
    required this.isDark,
    required this.onTap,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final r = recommendation.rule;
    final weak = r.grade == Grade.daif;
    return GestureDetector(
      onLongPress: onMenu,
      child: LiquidGlassCard(
        isDark: isDark,
        padding: Space.cardPaddingCompact,
        borderRadius: Radii.cardBr,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconBadge(
                  icon: momentIcon(r),
                  color: c.highlightStrong,
                  isDark: isDark,
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Text(
                    r.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.cardTitle.c(c.textPrimary),
                  ),
                ),
                SizedBox.square(
                  dimension: Space.minTap + Space.xs,
                  child: IconButton(
                    key: ValueKey('momentMenu-${r.id}'),
                    padding: EdgeInsets.zero,
                    tooltip: 'گزینه‌ها',
                    icon: Icon(
                      CupertinoIcons.ellipsis,
                      size: 18,
                      color: c.textMuted,
                    ),
                    onPressed: onMenu,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.xs),
            Expanded(
              child: Center(
                child: Text(
                  r.arabic,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.arabicCompact.c(c.textPrimary),
                ),
              ),
            ),
            if (r.note != null) ...[
              Text(
                r.note!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppText.caption.c(c.textSecondary),
              ),
              const SizedBox(height: Space.xs),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    r.source,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.c(c.textMuted),
                  ),
                ),
                MomentTag(
                  text: kindLabel(r.kind),
                  color: r.kind == Kind.mawquf ? c.highlightStrong : c.textMuted,
                  isDark: isDark,
                ),
                const SizedBox(width: Space.xs),
                MomentTag(
                  text: gradeLabel(r.grade),
                  color: weak ? c.danger : (r.grade == Grade.disputed
                      ? c.highlightStrong
                      : c.active),
                  isDark: isDark,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A small pill for grade / kind.
class MomentTag extends StatelessWidget {
  final String text;
  final Color color;
  final bool isDark;
  const MomentTag({
    super.key,
    required this.text,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: isDark ? 0.18 : 0.12),
      borderRadius: BorderRadius.circular(Radii.pill),
    ),
    child: Text(text, style: AppText.micro.c(color)),
  );
}
