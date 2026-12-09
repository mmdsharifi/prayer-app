import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayer_app/core/weather_codes.dart';
import 'package:prayer_app/ui/background/season.dart';
// ignore: depend_on_referenced_packages
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart' show encodeSvg;

void main() {
  group('scene SVGs', () {
    // flutter_svg's parser is stricter than browsers: a malformed path makes
    // the whole landscape disappear at runtime.
    final files = Directory('assets/scenes').listSync().whereType<File>().where((f) => f.path.endsWith('.svg'));
    for (final f in files) {
      test('${f.path} parses', () {
        encodeSvg(
          xml: f.readAsStringSync(),
          debugName: f.path,
          enableClippingOptimizer: false,
          enableMaskingOptimizer: false,
          enableOverdrawOptimizer: false,
        );
      });
    }
  });

  test('Jalali months map to seasons', () {
    expect(seasonForJalaliMonth(1), Season.spring);
    expect(seasonForJalaliMonth(4), Season.summer);
    expect(seasonForJalaliMonth(9), Season.autumn);
    expect(seasonForJalaliMonth(10), Season.winter);
    expect(seasonForJalaliMonth(12), Season.winter);
  });

  test('WMO weather codes map to sky conditions', () {
    expect(skyConditionFor(null), SkyCondition.clear);
    expect(skyConditionFor(0), SkyCondition.clear);
    expect(skyConditionFor(2), SkyCondition.partlyCloudy);
    expect(skyConditionFor(3), SkyCondition.overcast);
    expect(skyConditionFor(45), SkyCondition.fog);
    expect(skyConditionFor(53), SkyCondition.drizzle);
    expect(skyConditionFor(63), SkyCondition.rain);
    expect(skyConditionFor(73), SkyCondition.snow);
    expect(skyConditionFor(81), SkyCondition.rain);
    expect(skyConditionFor(85), SkyCondition.snow);
    expect(skyConditionFor(95), SkyCondition.storm);
  });

  group('SeasonColorMapper', () {
    const green = Color(0xFF4A7A3A);
    test('leaves untagged elements alone', () {
      expect(const SeasonColorMapper(Season.winter).substitute(null, 'path', 'fill', green), green);
      expect(const SeasonColorMapper(Season.autumn).substitute('gSky', 'stop', 'stop-color', green), green);
    });
    test('autumn turns canopies warm', () {
      final c = const SeasonColorMapper(Season.autumn).substitute('leaf-3', 'path', 'fill', green);
      final hue = HSLColor.fromColor(c).hue;
      expect(hue, lessThan(60));
    });
    test('winter whitens ground and drops leaves', () {
      final ground = const SeasonColorMapper(Season.winter).substitute('ground-1', 'path', 'fill', green);
      expect(HSLColor.fromColor(ground).lightness, greaterThan(HSLColor.fromColor(green).lightness));
      expect(const SeasonColorMapper(Season.winter).substitute('leaf-1', 'path', 'fill', green).a, 0);
    });
    test('equal seasons are equal (SVG cache key)', () {
      expect(const SeasonColorMapper(Season.spring), SeasonColorMapper(Season.values.first));
    });
  });
}
