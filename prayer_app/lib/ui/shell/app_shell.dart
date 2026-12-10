import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../design/design_system.dart';
import '../quran/mini_player.dart';

/// One primary destination (spec 000 §3).
class ShellDestination {
  final String label;
  final String path;
  final IconData icon;
  final IconData selectedIcon;
  const ShellDestination(this.label, this.path, this.icon, this.selectedIcon);
}

const shellDestinations = <ShellDestination>[
  ShellDestination(
    'خانه',
    '/',
    CupertinoIcons.house,
    CupertinoIcons.house_fill,
  ),
  ShellDestination(
    'قرآن',
    '/quran',
    CupertinoIcons.book,
    CupertinoIcons.book_fill,
  ),
  ShellDestination(
    'اذکار',
    '/dhikr',
    CupertinoIcons.sparkles,
    CupertinoIcons.sparkles,
  ),
  ShellDestination(
    'حدیث',
    '/hadith',
    CupertinoIcons.quote_bubble,
    CupertinoIcons.quote_bubble_fill,
  ),
  ShellDestination(
    'من',
    '/me',
    CupertinoIcons.person,
    CupertinoIcons.person_fill,
  ),
];

/// Window-size breakpoints (Material 3 window classes).
abstract final class Breakpoints {
  /// Below: bottom bar. From here: navigation rail.
  static const double medium = 600;

  /// From here: list–detail layouts inside features.
  static const double expanded = 840;

  /// From here: the rail shows its labels beside the icons.
  static const double large = 1200;
}

/// Fired when the user taps the tab that is already open and already at its
/// root: the tab scrolls back to the top (NAV-03).
class TabReselect extends ChangeNotifier {
  int lastTab = -1;
  void fire(int tab) {
    lastTab = tab;
    notifyListeners();
  }
}

class TabReselectScope extends InheritedWidget {
  final TabReselect bus;
  const TabReselectScope({super.key, required this.bus, required super.child});

  static TabReselect? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TabReselectScope>()?.bus;

  @override
  bool updateShouldNotify(TabReselectScope old) => old.bus != bus;
}

/// The five-tab frame: a glass bottom bar on phones, a navigation rail from
/// 600 dp (NAV-04). Each tab keeps its own stack (NAV-02).
class AppShell extends StatefulWidget {
  final StatefulNavigationShell shell;
  const AppShell({super.key, required this.shell});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _reselect = TabReselect();

  @override
  void dispose() {
    _reselect.dispose();
    super.dispose();
  }

  void _onSelect(int index) {
    final shell = widget.shell;
    if (index == shell.currentIndex) {
      final path = GoRouter.of(context).state.uri.path;
      if (path == shellDestinations[index].path) {
        _reselect.fire(index); // already at the root: scroll to top
        return;
      }
    }
    // Re-tapping the open tab pops it to its root (NAV-03).
    shell.goBranch(index, initialLocation: index == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final isDark = AppScope.of(context).isDark(context);
    final width = MediaQuery.sizeOf(context).width;

    final body = TabReselectScope(bus: _reselect, child: shell);
    final mini = MiniPlayer(
      player: AppScope.of(context).recitation,
      isDark: isDark,
    );

    // Back at a tab root goes Home first, then leaves the app (NAV-05).
    return PopScope(
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shell.goBranch(0);
      },
      child: Theme(
        data: AppTheme.build(isDark: isDark),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: width < Breakpoints.medium
              ? Scaffold(
                  backgroundColor: Colors.transparent,
                  extendBody: true,
                  body: body,
                  bottomNavigationBar: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      mini,
                      _GlassBottomBar(
                        isDark: isDark,
                        index: shell.currentIndex,
                        onSelect: _onSelect,
                      ),
                    ],
                  ),
                )
              : Scaffold(
                  backgroundColor: Colors.transparent,
                  body: Row(
                    children: [
                      _GlassRail(
                        isDark: isDark,
                        extended: width >= Breakpoints.large,
                        index: shell.currentIndex,
                        onSelect: _onSelect,
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Expanded(child: body),
                            SafeArea(top: false, child: mini),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _GlassBottomBar extends StatelessWidget {
  final bool isDark;
  final int index;
  final ValueChanged<int> onSelect;
  const _GlassBottomBar({
    required this.isDark,
    required this.index,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: Glass.blur, sigmaY: Glass.blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.glassMid,
            border: Border(top: BorderSide(color: c.glassRim)),
          ),
          child: NavigationBar(
            key: const ValueKey('bottomNav'),
            height: Space.navBar,
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            indicatorColor: c.accentSoft,
            selectedIndex: index,
            onDestinationSelected: onSelect,
            // Merged with the theme so labels keep the app font (Estedad).
            labelTextStyle: WidgetStateProperty.resolveWith(
              (s) => _withAppFont(
                context,
                AppText.caption.c(
                  s.contains(WidgetState.selected)
                      ? c.textPrimary
                      : c.textMuted,
                ),
              ),
            ),
            destinations: [
              for (final (i, d) in shellDestinations.indexed)
                NavigationDestination(
                  key: ValueKey('nav-$i'),
                  icon: Icon(d.icon, color: c.textMuted, size: 22),
                  selectedIcon: Icon(d.selectedIcon, color: c.accent, size: 22),
                  label: d.label,
                  tooltip: d.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassRail extends StatelessWidget {
  final bool isDark;
  final bool extended;
  final int index;
  final ValueChanged<int> onSelect;
  const _GlassRail({
    required this.isDark,
    required this.extended,
    required this.index,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    // Beside the icon (extended) the label reads as a list item.
    final labelStyle = extended ? AppText.cardTitle : AppText.label;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: Glass.blur, sigmaY: Glass.blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.glassMid,
            border: BorderDirectional(end: BorderSide(color: c.glassRim)),
          ),
          child: SafeArea(
            right: false,
            left: false,
            child: NavigationRail(
              key: const ValueKey('navRail'),
              extended: extended,
              minExtendedWidth: 200,
              backgroundColor: Colors.transparent,
              indicatorColor: c.accentSoft,
              selectedIndex: index,
              onDestinationSelected: onSelect,
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              selectedLabelTextStyle: _withAppFont(
                context,
                labelStyle.c(c.textPrimary),
              ),
              unselectedLabelTextStyle: _withAppFont(
                context,
                labelStyle.c(c.textMuted),
              ),
              groupAlignment: -0.85,
              destinations: [
                for (final d in shellDestinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon, color: c.textMuted, size: 22),
                    selectedIcon: Icon(
                      d.selectedIcon,
                      color: c.accent,
                      size: 22,
                    ),
                    label: Text(d.label),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Navigation widgets use a given label style as-is, so it is merged onto
/// the theme's label style to keep the app font family.
TextStyle _withAppFont(BuildContext context, TextStyle style) =>
    Theme.of(context).textTheme.labelMedium!.merge(style);

/// Keeps every tab alive and switches between them with the fade-through
/// pattern (spec 000 §6), or a short cross-fade under reduce-motion.
class FadeThroughBranches extends StatefulWidget {
  final int index;
  final List<Widget> children;
  const FadeThroughBranches({
    super.key,
    required this.index,
    required this.children,
  });

  @override
  State<FadeThroughBranches> createState() => _FadeThroughBranchesState();
}

class _FadeThroughBranchesState extends State<FadeThroughBranches>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    value: 1,
  );
  int _previous = -1;
  bool _reduced = false;

  @override
  void didUpdateWidget(FadeThroughBranches old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _previous = old.index;
      final p = Motion.of(context, Motion.fadeThrough);
      _reduced = p.isCrossFade;
      _c.duration = p.duration;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final outShare = _reduced
        ? 1.0
        : Motion.fadeThrough.outDuration!.inMilliseconds /
              Motion.fadeThrough.duration.inMilliseconds;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        final animating = _c.isAnimating;
        return Stack(
          fit: StackFit.expand,
          children: [
            for (final (i, child) in widget.children.indexed)
              _layer(i, child, t, animating, outShare),
          ],
        );
      },
    );
  }

  Widget _layer(
    int i,
    Widget child,
    double t,
    bool animating,
    double outShare,
  ) {
    final isCurrent = i == widget.index;
    final isOutgoing = animating && i == _previous;
    var opacity = 0.0, scale = 1.0;
    if (isCurrent) {
      final inT = _reduced
          ? t
          : ((t - outShare) / (1 - outShare)).clamp(0.0, 1.0);
      opacity = Motion.standard.transform(inT);
      if (!_reduced) scale = 0.92 + 0.08 * Motion.standard.transform(inT);
    } else if (isOutgoing) {
      opacity = 1 - (t / outShare).clamp(0.0, 1.0);
    }
    final visible = isCurrent || isOutgoing;
    return Offstage(
      offstage: !visible,
      child: TickerMode(
        enabled: visible,
        child: IgnorePointer(
          ignoring: !isCurrent,
          child: Opacity(
            opacity: opacity,
            child: Transform.scale(scale: scale, child: child),
          ),
        ),
      ),
    );
  }
}

/// Scrolls [controller] back to the top when tab [tab] is re-tapped at its
/// root (NAV-03). Wrap a tab's root scroll view with it.
class TabScrollToTop extends StatefulWidget {
  final int tab;
  final ScrollController controller;
  final Widget child;
  const TabScrollToTop({
    super.key,
    required this.tab,
    required this.controller,
    required this.child,
  });

  @override
  State<TabScrollToTop> createState() => _TabScrollToTopState();
}

class _TabScrollToTopState extends State<TabScrollToTop> {
  TabReselect? _bus;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bus = TabReselectScope.maybeOf(context);
    if (bus != _bus) {
      _bus?.removeListener(_onReselect);
      _bus = bus?..addListener(_onReselect);
    }
  }

  void _onReselect() {
    final c = widget.controller;
    if (_bus?.lastTab != widget.tab || !c.hasClients) return;
    final p = Motion.of(context, Motion.sharedAxisX);
    c.animateTo(0, duration: p.duration, curve: p.curve);
  }

  @override
  void dispose() {
    _bus?.removeListener(_onReselect);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
