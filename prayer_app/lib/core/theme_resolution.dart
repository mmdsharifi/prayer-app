import 'package:flutter/widgets.dart' show Brightness;
import 'prayer_schedule.dart' show AppThemeMode;

/// Pure theme resolution: explicit light/dark wins; `system` follows the
/// platform brightness when known, otherwise the solar night state.
bool resolveIsDark(
  AppThemeMode mode, {
  Brightness? platformBrightness,
  required bool isSolarNight,
}) {
  switch (mode) {
    case AppThemeMode.light:
      return false;
    case AppThemeMode.dark:
      return true;
    case AppThemeMode.system:
      if (platformBrightness != null) {
        return platformBrightness == Brightness.dark;
      }
      return isSolarNight;
  }
}
