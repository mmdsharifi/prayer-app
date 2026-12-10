import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/dhikr/dhikr_tab.dart';
import '../features/hadith/hadith_tab.dart';
import '../features/home/home_tab.dart';
import '../features/me/me_tab.dart';
import '../features/quran/quran_tab.dart';
import '../ui/design/design_system.dart';
import '../ui/shell/app_shell.dart';

/// Routes (spec 000 §3, NAV-01). Five branches, each with its own stack.
/// [home] replaces the Home tab body in tests.
GoRouter buildAppRouter({String initialLocation = '/', WidgetBuilder? home}) {
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation,
    routes: [
      StatefulShellRoute(
        builder: (context, state, shell) => AppShell(shell: shell),
        navigatorContainerBuilder: (context, shell, children) =>
            FadeThroughBranches(index: shell.currentIndex, children: children),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, _) => home?.call(context) ?? const HomeTab(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/quran', builder: (_, _) => const QuranTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/dhikr', builder: (_, _) => const DhikrTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/hadith', builder: (_, _) => const HadithTab()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/me',
                builder: (_, _) => const MeTab(),
                routes: [
                  GoRoute(
                    path: 'settings',
                    pageBuilder: (context, state) =>
                        _overlayPage(state, const MeSettingsPage()),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// A see-through page (the sky stays visible) with the push/pop motion.
Page<void> _overlayPage(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      opaque: false,
      transitionDuration: Motion.sharedAxisX.duration,
      reverseTransitionDuration: Motion.fast,
      child: child,
      transitionsBuilder: (context, animation, _, child) {
        final p = Motion.of(context, Motion.sharedAxisX);
        final curved = CurvedAnimation(parent: animation, curve: p.curve);
        if (p.isCrossFade) return FadeTransition(opacity: curved, child: child);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
