// Spec 000 §3 — the five-tab adaptive shell (NAV-01 … NAV-05).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:prayer_app/app/app_router.dart';
import 'package:prayer_app/app/app_session.dart';
import 'package:prayer_app/features/dhikr/dhikr_tab.dart';
import 'package:prayer_app/features/hadith/hadith_feature.dart';
import 'package:prayer_app/features/me/me_tab.dart';
import 'package:prayer_app/features/quran/quran_tab.dart';
import 'package:prayer_app/ui/settings/settings_page.dart';
import 'package:prayer_app/ui/shell/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/quran_fakes.dart';

/// Stand-in Home body: a long list wired to the shell like the dashboard.
class _FakeHome extends StatefulWidget {
  const _FakeHome();
  @override
  State<_FakeHome> createState() => _FakeHomeState();
}

class _FakeHomeState extends State<_FakeHome> {
  final controller = ScrollController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TabScrollToTop(
    tab: 0,
    controller: controller,
    child: ListView.builder(
      key: const ValueKey('homeList'),
      controller: controller,
      itemCount: 100,
      itemBuilder: (_, i) => SizedBox(height: 80, child: Text('row $i')),
    ),
  );
}

late GoRouter _router;

Future<void> _pumpShell(
  WidgetTester tester, {
  String location = '/',
  double width = 375,
  bool settle = true,
}) async {
  tester.view.physicalSize = Size(width, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final session = AppSession(quranRepository: fakeQuranRepository());
  addTearDown(session.dispose);
  _router = buildAppRouter(
    initialLocation: location,
    home: (_) => const _FakeHome(),
  );
  addTearDown(_router.dispose);
  await tester.pumpWidget(
    AppScope(
      session: session,
      child: MaterialApp.router(routerConfig: _router),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // An unloaded session keeps a spinner going (the Dhikr tab).
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

String _path() => _router.state.uri.path;

Future<void> _tapTab(WidgetTester tester, int i) async {
  await tester.tap(find.byKey(ValueKey('nav-$i')));
  await tester.pumpAndSettle();
}

double _homeOffset(WidgetTester tester) => tester
    .state<_FakeHomeState>(find.byType(_FakeHome, skipOffstage: false))
    .controller
    .offset;

void main() {
  group('NAV-01 deep links open every tab root', () {
    final cases = <String, Type>{
      '/': _FakeHome,
      '/quran': QuranTab,
      '/dhikr': DhikrTab,
      '/hadith': HadithTab,
      '/me': MeTab,
      '/me/settings': SettingsPage,
    };
    for (final MapEntry(key: location, value: type) in cases.entries) {
      testWidgets('NAV-01 cold start at $location', (tester) async {
        await _pumpShell(
          tester,
          location: location,
          settle: location != '/dhikr',
        );
        expect(_path(), location);
        expect(find.byType(type), findsOneWidget);
        expect(find.byKey(const ValueKey('bottomNav')), findsOneWidget);
      });
    }
  });

  testWidgets('NAV-02 each tab keeps its stack and scroll position', (
    tester,
  ) async {
    await _pumpShell(tester);
    await tester.drag(
      find.byKey(const ValueKey('homeList')),
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    final offset = _homeOffset(tester);
    expect(offset, greaterThan(0));

    await _tapTab(tester, 4);
    await tester.tap(find.byKey(const ValueKey('meSettings')));
    await tester.pumpAndSettle();
    expect(_path(), '/me/settings');

    await _tapTab(tester, 0);
    expect(_path(), '/');
    expect(_homeOffset(tester), offset, reason: 'Home scroll kept');

    await _tapTab(tester, 4);
    expect(_path(), '/me/settings', reason: 'Me stack kept');
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('NAV-03 re-tapping a tab pops to its root, then scrolls to top', (
    tester,
  ) async {
    await _pumpShell(tester, location: '/me/settings');
    await _tapTab(tester, 4);
    expect(_path(), '/me');
    expect(find.byType(SettingsPage), findsNothing);

    await _tapTab(tester, 0);
    await tester.drag(
      find.byKey(const ValueKey('homeList')),
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    expect(_homeOffset(tester), greaterThan(0));
    await _tapTab(tester, 0);
    expect(_homeOffset(tester), 0);
  });

  group('NAV-04 navigation adapts to the window width', () {
    testWidgets('NAV-04 bottom bar under 600 dp', (tester) async {
      await _pumpShell(tester, width: 375);
      expect(find.byKey(const ValueKey('bottomNav')), findsOneWidget);
      expect(find.byKey(const ValueKey('navRail')), findsNothing);
    });

    testWidgets('NAV-04 compact rail from 600 dp', (tester) async {
      await _pumpShell(tester, width: 700);
      expect(find.byKey(const ValueKey('bottomNav')), findsNothing);
      final rail = tester.widget<NavigationRail>(
        find.byKey(const ValueKey('navRail')),
      );
      expect(rail.extended, isFalse);
    });

    testWidgets('NAV-04 extended rail from 1200 dp', (tester) async {
      await _pumpShell(tester, width: 1300);
      final rail = tester.widget<NavigationRail>(
        find.byKey(const ValueKey('navRail')),
      );
      expect(rail.extended, isTrue);
      await tester.tap(find.text('قرآن'));
      await tester.pumpAndSettle();
      expect(_path(), '/quran');
    });
  });

  testWidgets('NAV-05 back pops inside the tab, then goes Home, then exits', (
    tester,
  ) async {
    await _pumpShell(tester, location: '/me/settings');

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(_path(), '/me');

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(_path(), '/');

    // At Home's root the system takes over (the app closes).
    expect(_router.canPop(), isFalse);
  });
}
