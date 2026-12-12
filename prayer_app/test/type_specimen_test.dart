import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/features/specimen/type_specimen_page.dart';

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: TypeSpecimenPage()));
  await tester.pumpAndSettle();
}

TextStyle _styleOf(WidgetTester tester, String text) =>
    tester.widgetList<Text>(find.text(text)).first.style!;

void main() {
  testWidgets('TYPE-04 type sheet, wide: English LTR beside Persian RTL', (tester) async {
    await _pump(tester, const Size(1280, 1600));
    for (final (code, dir) in [('en', TextDirection.ltr), ('fa', TextDirection.rtl)]) {
      final col = find.byKey(ValueKey('specimen-$code'));
      expect(col, findsOneWidget);
      expect(tester.widget<Directionality>(col).textDirection, dir);
    }
    expect(_styleOf(tester, 'My Adhkar').fontFamily, 'AppSansRounded');
    expect(_styleOf(tester, 'Fajr').fontFamily, 'AppSans');
    expect(_styleOf(tester, 'اذکار من').fontFamily, 'Estedad');
    expect(tester.takeException(), isNull);
  });

  testWidgets('TYPE-04 type sheet, narrow: one language at a time', (tester) async {
    await _pump(tester, const Size(375, 1400));
    expect(find.byKey(const ValueKey('specimen-en')), findsOneWidget);
    expect(find.byKey(const ValueKey('specimen-fa')), findsNothing);
    await tester.tap(find.text('فارسی'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('specimen-fa')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
