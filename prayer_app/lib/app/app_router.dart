import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/dhikr/dhikr_tab.dart';
import '../features/dhikr/tasbih_page.dart';
import '../features/hadith/hadith_feature.dart' deferred as hadith;
import '../features/home/home_tab.dart';
import '../features/me/bookmarks_page.dart';
import '../features/me/me_tab.dart';
import '../features/me/muhasaba_page.dart';
import '../core/hadith/hadith.dart' show HadithCategory;
import '../core/quran/quran.dart';
import '../features/quran/quran_packs_page.dart';
import '../features/quran/quran_reader.dart';
import '../features/quran/quran_tab.dart';
import '../features/specimen/type_specimen_page.dart';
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
      // Temporary font comparison for the English brand (not linked).
      GoRoute(
        path: '/specimen',
        parentNavigatorKey: rootKey,
        builder: (_, _) => const TypeSpecimenPage(),
      ),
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
              GoRoute(
                path: '/quran',
                builder: (_, _) => const QuranTab(),
                // The reader and packs cover the shell (full-screen reading;
                // the Home ayah can fly into the reader, HOME-02).
                routes: [
                  GoRoute(
                    path: 'packs',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) =>
                        _pushPage(state, const QuranPacksPage()),
                  ),
                  GoRoute(
                    path: 'surah/:s',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) => _pushPage(
                      state,
                      QuranReaderPage(start: AyahRef(_int(state, 's'), 1)),
                    ),
                  ),
                  GoRoute(
                    path: 'page/:p',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) => _pushPage(
                      state,
                      QuranReaderPage(page: _int(state, 'p')),
                    ),
                  ),
                  GoRoute(
                    path: 'juz/:j',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) => _pushPage(
                      state,
                      QuranReaderPage(juz: _int(state, 'j')),
                    ),
                  ),
                  GoRoute(
                    path: ':s/:a',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) => _pushPage(
                      state,
                      QuranReaderPage(
                        start: AyahRef(_int(state, 's'), _int(state, 'a')),
                        focus: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dhikr',
                builder: (_, _) => const DhikrTab(),
                // Sets and the counter cover the shell, like the Quran reader.
                routes: [
                  GoRoute(
                    path: 'tasbih',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) =>
                        _pushPage(state, const TasbihPage()),
                  ),
                  GoRoute(
                    path: 'c/:group',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) => _pushPage(
                      state,
                      DhikrGroupPage(
                        groupId: state.pathParameters['group'] ?? '',
                      ),
                    ),
                  ),
                  GoRoute(
                    path: ':set',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) => _containerPage(
                      state,
                      DhikrSetPage(setId: state.pathParameters['set'] ?? ''),
                    ),
                  ),
                  GoRoute(
                    path: ':set/:n',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) => _containerPage(
                      state,
                      DhikrSetPage(
                        setId: state.pathParameters['set'] ?? '',
                        index: _int(state, 'n') - 1,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/hadith',
                builder: (_, _) => DeferredFeature(
                  load: loadHadithFeature,
                  builder: (_) => hadith.HadithTab(),
                ),
                // Category and detail pages cover the shell like the reader.
                routes: [
                  GoRoute(
                    path: 'c/:cat',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) => _pushPage(
                      state,
                      DeferredFeature(
                        load: loadHadithFeature,
                        builder: (_) => hadith.HadithCategoryPage(
                          category:
                              HadithCategory.byKey(
                                state.pathParameters['cat'] ?? '',
                              ) ??
                              HadithCategory.quran,
                        ),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootKey,
                    pageBuilder: (_, state) => _containerPage(
                      state,
                      DeferredFeature(
                        load: loadHadithFeature,
                        builder: (_) => hadith.HadithDetailPage(
                          id: state.pathParameters['id']!,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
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
                  GoRoute(
                    path: 'muhasaba',
                    pageBuilder: (context, state) =>
                        _overlayPage(state, MuhasabaPage()),
                    routes: [
                      GoRoute(
                        path: 'review',
                        pageBuilder: (context, state) =>
                            _overlayPage(state, const MuhasabaReviewPage()),
                      ),
                      GoRoute(
                        path: ':date',
                        pageBuilder: (context, state) => _overlayPage(
                          state,
                          MuhasabaPage(date: state.pathParameters['date']),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'bookmarks',
                    pageBuilder: (context, state) =>
                        _overlayPage(state, const BookmarksPage()),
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

/// Right-to-left for every route, including pages, sheets and dialogs on
/// the root navigator (the shell sets it only for the tabs). The app's
/// `MaterialApp.router` builder; I18N (M10) replaces it with the locale's
/// direction.
Widget appDirectionBuilder(BuildContext context, Widget? child) =>
    Directionality(textDirection: TextDirection.rtl, child: child!);

int _int(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '') ?? 1;

/// An opaque pushed page with the shared-axis motion (§6).
Page<void> _pushPage(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: Motion.sharedAxisX.duration,
      reverseTransitionDuration: Motion.sharedAxisX.duration,
      child: child,
      transitionsBuilder: (context, animation, _, child) {
        final p = Motion.of(context, Motion.sharedAxisX);
        final curved = CurvedAnimation(parent: animation, curve: p.curve);
        if (p.isCrossFade) return FadeTransition(opacity: curved, child: child);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(-0.08, 0), // RTL: forward comes from the left
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );

/// The hadith feature's code, loaded once on first use (HDT-07). Home
/// calls it before opening a hadith so the page is ready for the Hero.
Future<void> loadHadithFeature() {
  if (_hadithLoaded) return SynchronousFuture(null);
  return _hadithLoad ??= hadith
      .loadLibrary()
      .then((_) => _hadithLoaded = true)
      .catchError((Object e) {
        _hadithLoad = null; // offline on first open: try again next time
        throw e;
      });
}

Future<void>? _hadithLoad;
bool _hadithLoaded = false;

/// Builds [builder] once [load] (a deferred library) is ready; at once when
/// it already is, so pages after the first never flash a spinner.
class DeferredFeature extends StatefulWidget {
  final Future<void> Function() load;
  final WidgetBuilder builder;
  const DeferredFeature({super.key, required this.load, required this.builder});

  @override
  State<DeferredFeature> createState() => _DeferredFeatureState();
}

class _DeferredFeatureState extends State<DeferredFeature> {
  late Future<void> _future = widget.load();
  bool _ready = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final f = _future;
    if (f is SynchronousFuture) {
      _ready = true;
    } else {
      f.then(
        (_) => mounted ? setState(() => _ready = true) : null,
        onError: (Object e) => mounted ? setState(() => _error = e) : null,
      );
    }
  }

  void _retry() => setState(() {
    _error = null;
    _future = widget.load();
    _future.then(
      (_) => mounted ? setState(() => _ready = true) : null,
      onError: (Object e) => mounted ? setState(() => _error = e) : null,
    );
  });

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.builder(context);
    if (_error != null) {
      return Center(
        child: TextButton(
          onPressed: _retry,
          child: const Text('بارگذاری نشد. دوباره تلاش کنید.'),
        ),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}

/// Card → detail (HDT, HOME-03): fade + scale 0.92 → 1, `containerTransform`.
Page<void> _containerPage(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: Motion.containerTransform.duration,
      reverseTransitionDuration: Motion.containerTransform.duration,
      child: child,
      transitionsBuilder: (context, animation, _, child) {
        final p = Motion.of(context, Motion.containerTransform);
        final curved = CurvedAnimation(parent: animation, curve: p.curve);
        if (p.isCrossFade) return FadeTransition(opacity: curved, child: child);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween(begin: 0.92, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );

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
