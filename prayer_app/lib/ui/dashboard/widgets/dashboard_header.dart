import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/prayer_schedule.dart' show AppThemeMode;
import '../../../platform/desktop_integration.dart';

class DashboardHeader extends StatelessWidget {
  final bool isDark;
  final AppThemeMode themeMode;
  final ValueChanged<AppThemeMode> onThemeModeChanged;

  const DashboardHeader({
    super.key,
    required this.isDark,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  Widget _themeToggleBtn() {
    return Container(
      key: const ValueKey('themeToggleBtn'),
      decoration: BoxDecoration(
        gradient: isDark
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF1E293B).withValues(alpha: 0.62),
                  const Color(0xFF0F172A).withValues(alpha: 0.72),
                ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFFFFFFFF).withValues(alpha: 0.92),
                  const Color(0xFFF8FAFC).withValues(alpha: 0.85),
                ],
              ),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: isDark ? const Color(0xFF7DD3FC).withValues(alpha: 0.25) : const Color(0xFFE2E8F0),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? Colors.black.withValues(alpha: 0.25) : const Color(0xFF0F172A).withValues(alpha: 0.05),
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
                      ? const Color(0xFFF59E0B)
                      : themeMode == AppThemeMode.dark
                          ? const Color(0xFF38BDF8)
                          : (isDark ? const Color(0xFF34D399) : const Color(0xFF0284C7)),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final isVeryNarrow = constraints.maxWidth < 360;

        Widget brandBadge = Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: isDark ? Colors.black.withValues(alpha: 0.45) : Colors.white.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.16) : const Color(0xFFE2E8F0),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark ? Colors.black.withValues(alpha: 0.25) : const Color(0xFF0F172A).withValues(alpha: 0.05),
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
                  color: Color(0xFF10B981),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'اذکار من',
                style: TextStyle(
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                  fontSize: 13.0,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        );

        Widget widgetBtn = Container(
          decoration: BoxDecoration(
            gradient: isDark
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF1E293B).withValues(alpha: 0.62),
                      const Color(0xFF0F172A).withValues(alpha: 0.72),
                    ],
                  )
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFFFFFFFF).withValues(alpha: 0.92),
                      const Color(0xFFF8FAFC).withValues(alpha: 0.85),
                    ],
                  ),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isDark ? const Color(0xFF7DD3FC).withValues(alpha: 0.25) : const Color(0xFFE2E8F0),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark ? Colors.black.withValues(alpha: 0.25) : const Color(0xFF0F172A).withValues(alpha: 0.05),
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
              color: isDark ? Colors.white : const Color(0xFF0F172A),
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
