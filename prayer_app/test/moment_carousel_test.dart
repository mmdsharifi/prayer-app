import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/core/moments/moment_engine.dart';
import 'package:prayer_app/core/prayer_cities.dart';
import 'package:prayer_app/core/prayer_data.dart';
import 'package:prayer_app/data/islamic_data_repository.dart';
import 'package:prayer_app/data/kv_store.dart';
import 'package:prayer_app/ui/dashboard/dashboard.dart';
import 'package:prayer_app/ui/dashboard/widgets/prayer_times_bar.dart';
import 'package:prayer_app/ui/moments/moment_carousel.dart';
import 'package:prayer_app/ui/moments/moment_page.dart';

final List<MomentRule> rules = MomentRule.listFromJson(
  jsonDecode(File('assets/moments.json').readAsStringSync()),
);

MomentRule byId(String id) => rules.firstWhere((r) => r.id == id);
Recommendation rec(String id) => Recommendation(byId(id), null);

/// Bukan's real table with the bundled rules.
PrayerData cityData() => PrayerData(
  parseCityTimes(File('assets/prayer_times/22.json').readAsStringSync()),
  jalaliMonthLengths,
)..moments = rules;

class _Weather extends AssetIslamicDataRepository {
  final int code;
  const _Weather(this.code);
  @override
  Future<Map<String, dynamic>?> fetchWeather({
    double lat = 0,
    double lon = 0,
  }) async => {'temp': 8.0, 'code': code};
}

Future<void> pumpCarousel(
  WidgetTester tester,
  List<Recommendation> items, {
  ValueChanged<Recommendation>? onOpen,
  ValueChanged<Recommendation>? onHide,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: MomentCarousel(
          items: items,
          isDark: true,
          onOpen: onOpen ?? (_) {},
          onHide: onHide ?? (_) {},
        ),
      ),
    ),
  ),
);

Future<void> pumpDashboard(
  WidgetTester tester,
  DateTime now, {
  IslamicDataRepository repository = const AssetIslamicDataRepository(),
}) async {
  // Desktop width: in the test font (Ahem) every digit is a full em, so the
  // times bar only fits wide. 375 px is checked in the browser (§9.4).
  tester.view.physicalSize = const Size(1280, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Dashboard(
          data: cityData(),
          now: now,
          repository: repository,
          store: MemoryKeyValueStore(),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
  // Weather arrives, then replaced cards fade out (listInsert) and swap.
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('MOM-30 several moments page horizontally with an indicator', (
    tester,
  ) async {
    await pumpCarousel(tester, [rec('MOM-04'), rec('MOM-03'), rec('MOM-17')]);
    expect(find.byKey(const ValueKey('momentPages')), findsOneWidget);
    expect(find.byKey(const ValueKey('momentDots')), findsOneWidget);
    expect(find.text(byId('MOM-04').title), findsOneWidget);

    await tester.fling(
      find.byKey(const ValueKey('momentPages')),
      const Offset(300, 0), // RTL: the next page is to the left
      1000,
    );
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text(byId('MOM-03').title)).dx,
      inInclusiveRange(0, 800),
    );
  });

  testWidgets('MOM-30 a single moment shows on its own, without dots', (
    tester,
  ) async {
    await pumpCarousel(tester, [rec('MOM-17')]);
    expect(find.text(byId('MOM-17').title), findsOneWidget);
    expect(find.byKey(const ValueKey('momentPages')), findsNothing);
    expect(find.byKey(const ValueKey('momentDots')), findsNothing);
  });

  testWidgets('MOM-27 the card shows the grade and the kind', (tester) async {
    await pumpCarousel(tester, [rec('MOM-09')]);
    expect(find.text('موقوف'), findsOneWidget);
    expect(find.text('صحیح'), findsOneWidget);
  });

  testWidgets('MOM-31 tapping a card opens it', (tester) async {
    Recommendation? opened;
    await pumpCarousel(tester, [rec('MOM-08')], onOpen: (r) => opened = r);
    await tester.tap(find.text(byId('MOM-08').title));
    expect(opened?.id, 'MOM-08');
  });

  testWidgets('MOM-31 the moment page counts up to the target', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: MomentPage(rule: byId('MOM-17'), isDark: false)),
    );
    expect(find.text('۰'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('momentCounter')));
    await tester.pump();
    expect(find.text('۱'), findsOneWidget);
    expect(find.text('از ۱۰۰'), findsOneWidget);
  });

  testWidgets('MOM-32 a removed moment fades out, then leaves', (tester) async {
    await pumpCarousel(tester, [rec('MOM-04'), rec('MOM-17')]);
    await pumpCarousel(tester, [rec('MOM-17')]);
    // Still there while it fades (listInsert)…
    expect(find.text(byId('MOM-04').title), findsOneWidget);
    await tester.pumpAndSettle();
    // …then gone, and the single card shows without dots.
    expect(find.text(byId('MOM-04').title), findsNothing);
    expect(find.byKey(const ValueKey('momentDots')), findsNothing);
  });

  testWidgets('MOM-33 long-press offers "hide for today"', (tester) async {
    Recommendation? hidden;
    await pumpCarousel(tester, [rec('MOM-03')], onHide: (r) => hidden = r);
    await tester.longPress(find.text(byId('MOM-03').title));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('momentHideToday')));
    await tester.pumpAndSettle();
    expect(hidden?.id, 'MOM-03');
  });

  testWidgets('MOM-33 the "…" button opens the same menu', (tester) async {
    await pumpCarousel(tester, [rec('MOM-03')]);
    await tester.tap(find.byKey(const ValueKey('momentMenu-MOM-03')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('momentHideToday')), findsOneWidget);
  });

  testWidgets('HOME-01 the Moment carousel follows the prayer times bar', (
    tester,
  ) async {
    await pumpDashboard(tester, DateTime(2026, 12, 8, 13, 30));
    final bar = tester.getRect(find.byType(PrayerTimesBar));
    final carousel = tester.getRect(
      find.byKey(const ValueKey('momentCarousel')),
    );
    expect(carousel.top, greaterThan(bar.bottom));
    expect(carousel.top - bar.bottom, lessThan(40));
  });

  testWidgets('J1 Thursday after maghrib shows the Friday salawat card', (
    tester,
  ) async {
    // 2026-12-10 is a Thursday; 21:00 is after maghrib all year in Iran.
    await pumpDashboard(tester, DateTime(2026, 12, 10, 21));
    expect(find.text(byId('MOM-05').title), findsOneWidget);
  });

  testWidgets('J5 rain puts the rain du\'a first; tapping opens the counter', (
    tester,
  ) async {
    await pumpDashboard(
      tester,
      DateTime(2026, 12, 8, 13, 30),
      repository: const _Weather(61),
    );
    final cards = find.byType(MomentCard);
    expect(cards, findsWidgets);
    expect(
      tester.widget<MomentCard>(cards.first).recommendation.id,
      'MOM-08',
    );
    await tester.ensureVisible(find.text(byId('MOM-08').title));
    await tester.tap(find.text(byId('MOM-08').title));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('momentCounter')), findsOneWidget);
  });
}
