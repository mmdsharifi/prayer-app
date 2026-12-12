import 'package:flutter/material.dart';

import '../../core/scene_phase.dart';
import 'app_colors.dart';
import 'app_fonts.dart';
import 'back_button.dart';
import 'tokens.dart';

abstract final class AppTheme {
  /// [locale] picks the font family (TYPE-03); Persian until I18N (M10).
  static ThemeData build({required bool isDark, Locale locale = const Locale('fa')}) {
    final c = AppColors.of(isDark);
    final scheme = ColorScheme.fromSeed(
      seedColor: c.accent,
      brightness: isDark ? Brightness.dark : Brightness.light,
    ).copyWith(primary: c.accent, onSurface: c.textPrimary, surface: Colors.transparent);
    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      fontFamily: AppFonts.ui(locale),
      fontFamilyFallback: AppFonts.fallback(locale),
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      splashColor: c.splash,
      highlightColor: c.pressHighlight,
      dividerColor: c.divider,
      textTheme: const TextTheme().apply(bodyColor: c.textPrimary, displayColor: c.textPrimary),
      iconTheme: IconThemeData(color: c.textPrimary, size: 16),
      // Every top bar: centred title, one icon size, the same back chevron.
      appBarTheme: AppBarTheme(
        centerTitle: true,
        foregroundColor: c.textPrimary,
        iconTheme: IconThemeData(color: c.textPrimary, size: IconSizes.appBar),
        actionsIconTheme: IconThemeData(color: c.textPrimary, size: IconSizes.appBar),
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const BackChevron(),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: isDark ? Palette.slate800 : Palette.slate900, borderRadius: Radii.smBr),
        textStyle: const TextStyle(color: Palette.white, fontSize: 11),
      ),
      extensions: [c],
    );
  }
}

/// Per-phase ambient tint for the scrim that sits over the landscape.
/// Gives cards a hint of the sky's mood (warm dawn, golden sunset, indigo night).
abstract final class SceneAtmosphere {
  static Color tint(ScenePhase phase) => switch (phase) {
        ScenePhase.dawn => const Color(0xFF7C3A5E), // rose-plum
        ScenePhase.morning => const Color(0xFF3B82B8), // clear blue
        ScenePhase.noon => const Color(0xFF2E7DB5),
        ScenePhase.afternoon => const Color(0xFF8A6A2E), // warm haze
        ScenePhase.sunset => const Color(0xFF9A3E1E), // ember
        ScenePhase.evening => const Color(0xFF2E2A6B), // dusk violet
        ScenePhase.night => const Color(0xFF0B1638), // indigo
        ScenePhase.midnight => const Color(0xFF050A1E),
      };
}
