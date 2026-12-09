import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/prayer_schedule.dart' show AppThemeMode;
import '../../../platform/desktop_integration.dart';
import '../../design/design_system.dart';

class DashboardHeader extends StatelessWidget {
  final bool isDark;
  final AppThemeMode themeMode;
  final ValueChanged<AppThemeMode> onThemeModeChanged;
  final VoidCallback? onOpenSettings;

  const DashboardHeader({
    super.key,
    required this.isDark,
    required this.themeMode,
    required this.onThemeModeChanged,
    this.onOpenSettings,
  });

  /// Shared chrome of the header's square icon buttons.
  Widget _chrome(Widget child) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [Palette.slate800.withValues(alpha: 0.62), Palette.slate900.withValues(alpha: 0.72)]
                : [Palette.white.withValues(alpha: 0.92), Palette.slate50.withValues(alpha: 0.85)],
          ),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isDark ? Palette.sky300.withValues(alpha: 0.25) : Palette.slate200,
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark ? Palette.black.withValues(alpha: 0.25) : Palette.slate900.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: child,
      );

  Widget _themeToggleBtn() {
    final c = AppColors.of(isDark);
    return Container(
      key: const ValueKey('themeToggleBtn'),
      decoration: BoxDecoration(
        gradient: isDark
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Palette.slate800.withValues(alpha: 0.62),
                  Palette.slate900.withValues(alpha: 0.72),
                ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Palette.white.withValues(alpha: 0.92),
                  Palette.slate50.withValues(alpha: 0.85),
                ],
              ),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: isDark ? Palette.sky300.withValues(alpha: 0.25) : Palette.slate200,
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? Palette.black.withValues(alpha: 0.25) : Palette.slate900.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Tooltip(
        message: themeMode.tooltip,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('themeToggleInkWell'),
            onTap: () => onThemeModeChanged(themeMode.next),
            borderRadius: BorderRadius.circular(9),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, animation) {
                  return RotationTransition(
                    turns: Tween<double>(begin: 0.85, end: 1.0).animate(
                      CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
                    ),
                    child: FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(scale: animation, child: child),
                    ),
                  );
                },
                child: Icon(
                  themeMode.icon,
                  key: ValueKey(themeMode),
                  size: 15,
                  color: themeMode == AppThemeMode.light
                      ? Palette.amber500
                      : themeMode == AppThemeMode.dark
                          ? Palette.sky400
                          : (isDark ? c.active : c.accent),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isVeryNarrow = constraints.maxWidth < 360;

        Widget brandBadge = Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: isDark ? Palette.black.withValues(alpha: 0.45) : Palette.white.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isDark ? Palette.white.withValues(alpha: 0.16) : Palette.slate200,
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark ? Palette.black.withValues(alpha: 0.25) : Palette.slate900.withValues(alpha: 0.05),
                blurRadius: 6,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Palette.emerald500,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'اذکار من',
                style: AppText.cardTitle.copyWith(
                  color: c.textPrimary,
                  fontSize: 13.0,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        );

        Widget? settingsBtn = onOpenSettings == null
            ? null
            : _chrome(IconButton(
                key: const ValueKey('settingsBtn'),
                tooltip: 'تنظیمات',
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(),
                icon: Icon(CupertinoIcons.gear_alt_fill, color: c.textPrimary, size: 15),
                onPressed: onOpenSettings,
              ));

        Widget widgetBtn = Container(
          decoration: BoxDecoration(
            gradient: isDark
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Palette.slate800.withValues(alpha: 0.62),
                      Palette.slate900.withValues(alpha: 0.72),
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Palette.white.withValues(alpha: 0.92),
                      Palette.slate50.withValues(alpha: 0.85),
                    ],
                  ),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isDark ? Palette.sky300.withValues(alpha: 0.25) : Palette.slate200,
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark ? Palette.black.withValues(alpha: 0.25) : Palette.slate900.withValues(alpha: 0.05),
                blurRadius: 6,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: IconButton(
            tooltip: 'ویجت شناور رومیزی (⌘W)',
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(),
            icon: Icon(
              CupertinoIcons.rectangle_stack,
              color: c.textPrimary,
              size: 15,
            ),
            onPressed: () => DesktopIntegration.setWidgetMode(true),
          ),
        );

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: isVeryNarrow ? 8 : 16,
            vertical: 8,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              brandBadge,
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (settingsBtn != null) ...[
                    settingsBtn,
                    const SizedBox(width: 6),
                  ],
                  _themeToggleBtn(),
                  if (DesktopIntegration.isSupported) ...[
                    const SizedBox(width: 6),
                    widgetBtn,
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
