import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/ui/design/design_system.dart';

const _en = Locale('en');
const _fa = Locale('fa');

void main() {
  group('TYPE-03 font follows the script', () {
    test('Latin locales use AppSans, RTL locales keep Estedad', () {
      expect(AppFonts.ui(_en), 'AppSans');
      for (final l in ['fa', 'ar', 'ckb', 'ur']) {
        expect(AppFonts.ui(Locale(l)), 'Estedad', reason: l);
      }
    });

    test('each face falls back to the other, then Amiri Quran', () {
      expect(AppFonts.fallback(_en), ['Estedad', 'AmiriQuran']);
      expect(AppFonts.fallback(_fa), ['AppSans', 'AmiriQuran']);
    });

    test('AppTheme.build sets the family and fallback per locale', () {
      final en = AppTheme.build(isDark: false, locale: _en);
      expect(en.textTheme.bodyMedium!.fontFamily, 'AppSans');
      expect(en.textTheme.bodyMedium!.fontFamilyFallback, ['Estedad', 'AmiriQuran']);
      final fa = AppTheme.build(isDark: true);
      expect(fa.textTheme.bodyMedium!.fontFamily, 'Estedad');
    });
  });

  group('TYPE-04 brand moments', () {
    Future<TextStyle> brandIn(WidgetTester tester, Locale locale) async {
      late TextStyle seen;
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: const [_en, _fa],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(builder: (context) {
          seen = AppText.brandHero.brand(context);
          return const SizedBox();
        }),
      ));
      return seen;
    }

    testWidgets('rounded face in English, Estedad in Persian', (tester) async {
      expect((await brandIn(tester, _en)).fontFamily, 'AppSansRounded');
      expect((await brandIn(tester, _fa)).fontFamily, 'Estedad');
    });

    test('brand styles only use the bundled rounded weights', () {
      for (final s in [AppText.brandHero, AppText.brandTitle, AppText.brandLine]) {
        expect([FontWeight.w600, FontWeight.w700], contains(s.fontWeight));
      }
    });
  });

  test('TYPE-05 brand fonts are bundled with every weight the styles use', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    Map<String, List<int>> weights = {
      for (final f in manifest.cast<Map<String, dynamic>>())
        f['family'] as String: [
          for (final a in (f['fonts'] as List).cast<Map<String, dynamic>>()) (a['weight'] as int?) ?? 400,
        ],
    };
    expect(weights['AppSans'], unorderedEquals([400, 500, 600, 700, 800]));
    expect(weights['AppSansRounded'], unorderedEquals([600, 700]));
  });
}
