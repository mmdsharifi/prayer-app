import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum Season { spring, summer, autumn, winter }

/// Persian calendar seasons (northern hemisphere): Farvardin–Khordad spring,
/// Tir–Shahrivar summer, Mehr–Azar autumn, Dey–Esfand winter.
Season seasonForJalaliMonth(int month) => switch (month) {
  1 || 2 || 3 => Season.spring,
  4 || 5 || 6 => Season.summer,
  7 || 8 || 9 => Season.autumn,
  _ => Season.winter,
};

/// Recolours the landscape SVG for the season while it is parsed.
///
/// tool/generate_landscapes.py tags elements with a type prefix
/// (`rock-`, `ground-`, `tree-`, `leaf-`, `glow-`, `ever-`, `flower-`).
/// Lightness is mostly preserved, so the time-of-day lighting baked into
/// each phase (bright noon, dark night) survives the recolour.
class SeasonColorMapper extends ColorMapper {
  final Season season;
  const SeasonColorMapper(this.season);

  // Part of the SVG cache key: equal seasons must share the parsed picture.
  @override
  bool operator ==(Object other) => other is SeasonColorMapper && other.season == season;

  @override
  int get hashCode => season.hashCode;

  @override
  Color substitute(String? id, String elementName, String attributeName, Color color) {
    if (id == null) return color;
    final dash = id.indexOf('-');
    if (dash < 0) return color;
    final kind = id.substring(0, dash);
    final n = int.tryParse(id.substring(dash + 1)) ?? 0;
    return switch (season) {
      Season.spring => _spring(kind, color),
      Season.summer => _summer(kind, color),
      Season.autumn => _autumn(kind, n, color),
      Season.winter => _winter(kind, color),
    };
  }

  static HSLColor _hsl(Color c) => HSLColor.fromColor(c);

  static Color _shift(Color c, {double? hue, double hueMix = 1, double sat = 1, double light = 1, double? alpha}) {
    final h = _hsl(c);
    var newHue = h.hue;
    if (hue != null) {
      // Shortest way round the colour wheel.
      var d = ((hue - h.hue + 540) % 360) - 180;
      newHue = (h.hue + d * hueMix) % 360;
    }
    return h
        .withHue(newHue)
        .withSaturation((h.saturation * sat).clamp(0.0, 1.0))
        .withLightness((h.lightness * light).clamp(0.0, 1.0))
        .withAlpha(alpha ?? h.alpha)
        .toColor();
  }

  // Fresh, saturated greens; blossoms stay.
  static Color _spring(String kind, Color c) => switch (kind) {
    'ground' => _shift(c, hue: 100, hueMix: 0.4, sat: 1.18, light: 1.04),
    'tree' || 'leaf' || 'glow' => _shift(c, hue: 98, hueMix: 0.4, sat: 1.12, light: 1.05),
    _ => c,
  };

  // Dry golden hills (Kurdistan summer), trees still green, few flowers.
  static Color _summer(String kind, Color c) => switch (kind) {
    'ground' => _shift(c, hue: 46, hueMix: 0.75, sat: 0.95, light: 1.12),
    'flower' => c.withValues(alpha: c.a * 0.35),
    'rock' => _shift(c, hue: 35, hueMix: 0.15, light: 1.02),
    _ => c,
  };

  // Orange/red/gold canopies, olive-brown ground, evergreens stay green.
  static const _autumnHues = [16.0, 28.0, 38.0, 46.0, 8.0];
  static Color _autumn(String kind, int n, Color c) {
    switch (kind) {
      case 'tree':
      case 'leaf':
      case 'glow':
        final h = _hsl(c);
        return h
            .withHue(_autumnHues[n % _autumnHues.length])
            .withSaturation((h.saturation * 1.9 + 0.12).clamp(0.0, 0.85))
            .withLightness((h.lightness * 1.06).clamp(0.0, 1.0))
            .toColor();
      case 'ground':
        return _shift(c, hue: 52, hueMix: 0.55, sat: 0.75, light: 1.02);
      case 'flower':
        return c.withValues(alpha: 0);
      default:
        return c;
    }
  }

  // Snow on the ground and peaks, bare broadleaf trees, frosted evergreens.
  static Color _winter(String kind, Color c) {
    final h = _hsl(c);
    Color snow({double boost = 2.1, double lift = 0.2}) =>
        HSLColor.fromAHSL(h.alpha, 215, 0.22, (h.lightness * boost + lift).clamp(0.0, 0.96)).toColor();
    return switch (kind) {
      'ground' => snow(),
      'rock' => snow(boost: 1.7, lift: 0.18),
      // Bare crown: a faint twiggy grey-brown mass instead of leaves.
      'tree' => HSLColor.fromAHSL(0.42, 25, 0.12, (h.lightness * 0.9).clamp(0.0, 1.0)).toColor(),
      'leaf' || 'glow' || 'flower' => c.withValues(alpha: 0),
      'ever' => _shift(c, sat: 0.7, light: 0.95),
      // Frozen lake: pale, desaturated ice.
      'water' => HSLColor.fromAHSL(h.alpha, 205, 0.18, (h.lightness * 1.5 + 0.22).clamp(0.0, 0.9)).toColor(),
      _ => c,
    };
  }
}
