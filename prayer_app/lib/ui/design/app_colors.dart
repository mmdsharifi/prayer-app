import 'package:flutter/material.dart';
import 'tokens.dart';

/// Semantic colour roles. Widgets pick a role ("textSecondary", "accent"),
/// never a raw hex. Use `AppColors.of(isDark)` where a widget already has an
/// `isDark` flag, or `context.colors` below a [Theme] built by `AppTheme`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  // Text
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textOnAccent;

  // Brand / status
  final Color accent;
  final Color accentSoft; // tinted chip / icon-badge background
  final Color active; // current prayer, completed state
  final Color activeStrong;
  final Color highlight; // amber: sun, ramadan, sunnah
  final Color highlightStrong;
  final Color danger;

  // Surfaces
  final Color divider;
  final Color subtleFill; // inset rows, inactive chips
  final Color glassTop;
  final Color glassMid;
  final Color glassBottom;
  final Color glassRim;
  final Color shadow;
  final Color glow;
  final Color splash;
  final Color pressHighlight;

  // Scene scrim (sits between the landscape and content)
  final Color scrim;

  /// Rows of long lists drawn over the sky (Quran index): [scrim] @ 86%,
  /// readable on any scene without a blur per row (§12.2).
  Color get listSurface => scrim.withValues(alpha: 0.86);

  /// Sticky section headers: nearly opaque so rows can pass beneath.
  Color get stickySurface => scrim.withValues(alpha: 0.97);

  /// Background of the playing or targeted ayah: [accent] @ 14%.
  Color get ayahHighlight => accent.withValues(alpha: 0.14);

  const AppColors({
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textOnAccent,
    required this.accent,
    required this.accentSoft,
    required this.active,
    required this.activeStrong,
    required this.highlight,
    required this.highlightStrong,
    required this.danger,
    required this.divider,
    required this.subtleFill,
    required this.glassTop,
    required this.glassMid,
    required this.glassBottom,
    required this.glassRim,
    required this.shadow,
    required this.glow,
    required this.splash,
    required this.pressHighlight,
    required this.scrim,
  });

  static const dark = AppColors(
    textPrimary: Palette.white,
    textSecondary: Palette.slate300,
    textMuted: Palette.slate400,
    textOnAccent: Palette.white,
    accent: Palette.sky400,
    accentSoft: Color(0x2E38BDF8), // sky400 @ 18%
    active: Palette.emerald400,
    activeStrong: Palette.emerald500,
    highlight: Palette.amber200,
    highlightStrong: Palette.amber400,
    danger: Palette.rose400,
    divider: Color(0x14FFFFFF), // white @ 8%
    subtleFill: Color(0x0FFFFFFF), // white @ 6%
    glassTop: Color(0x851E293B), // slate800 @ 52%
    glassMid: Color(0x990F172A), // slate900 @ 60%
    glassBottom: Color(0xB0070D1A), // slate950 @ 69%
    glassRim: Color(0x477DD3FC), // sky300 @ 28%
    shadow: Color(0x61000000), // black @ 38%
    glow: Color(0x1F0284C7), // sky600 @ 12%
    splash: Color(0x1F38BDF8),
    pressHighlight: Color(0x0DFFFFFF),
    scrim: Palette.slate950,
  );

  static const light = AppColors(
    textPrimary: Palette.slate900,
    textSecondary: Palette.slate600,
    textMuted: Palette.slate500,
    textOnAccent: Palette.white,
    accent: Palette.sky600,
    accentSoft: Color(0x1F0284C7), // sky600 @ 12%
    active: Palette.emerald700,
    activeStrong: Palette.emerald600,
    highlight: Palette.amber700,
    highlightStrong: Palette.amber600,
    danger: Color(0xFFE11D48),
    divider: Color(0x0F000000), // black @ 6%
    subtleFill: Color(0x0A0F172A),
    glassTop: Color(0xC7FFFFFF), // white @ 78%
    glassMid: Color(0xB3F8FAFC), // slate50 @ 70%
    glassBottom: Color(0xA3EFF6FF), // sky50 @ 64%
    glassRim: Color(0xF2FFFFFF),
    shadow: Color(0x120F172A), // slate900 @ 7%
    glow: Color(0x1A38BDF8),
    splash: Color(0x140284C7),
    pressHighlight: Color(0x05000000),
    scrim: Palette.slate50,
  );

  static AppColors of(bool isDark) => isDark ? dark : light;

  LinearGradient get glassGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: const [0.0, 0.48, 1.0],
    colors: [glassTop, glassMid, glassBottom],
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      textOnAccent: l(textOnAccent, other.textOnAccent),
      accent: l(accent, other.accent),
      accentSoft: l(accentSoft, other.accentSoft),
      active: l(active, other.active),
      activeStrong: l(activeStrong, other.activeStrong),
      highlight: l(highlight, other.highlight),
      highlightStrong: l(highlightStrong, other.highlightStrong),
      danger: l(danger, other.danger),
      divider: l(divider, other.divider),
      subtleFill: l(subtleFill, other.subtleFill),
      glassTop: l(glassTop, other.glassTop),
      glassMid: l(glassMid, other.glassMid),
      glassBottom: l(glassBottom, other.glassBottom),
      glassRim: l(glassRim, other.glassRim),
      shadow: l(shadow, other.shadow),
      glow: l(glow, other.glow),
      splash: l(splash, other.splash),
      pressHighlight: l(pressHighlight, other.pressHighlight),
      scrim: l(scrim, other.scrim),
    );
  }
}

extension AppColorsContext on BuildContext {
  /// Semantic colours from the nearest [Theme]; falls back to dark.
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.dark;
}
