import 'dart:async' show Timer;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../design/design_system.dart';

// ─────────────────────── Liquid Glass Card & Foundations ───────────────────────

class LiquidGlassCard extends StatefulWidget {
  final Widget child;
  final EdgeInsets padding;
  final bool isDark;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;

  const LiquidGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.isDark = true,
    this.onTap,
    this.borderRadius,
  });

  @override
  State<LiquidGlassCard> createState() => _LiquidGlassCardState();
}

class _LiquidGlassCardState extends State<LiquidGlassCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final br = widget.borderRadius ?? Radii.cardBr;
    final isDark = widget.isDark;
    final c = AppColors.of(isDark);

    return AnimatedScale(
      scale: (_isPressed && widget.onTap != null) ? 0.985 : 1.0,
      duration: Motion.press,
      curve: Motion.standard,
      child: ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: Glass.blur, sigmaY: Glass.blur),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: widget.onTap != null
                  ? (val) => setState(() => _isPressed = val)
                  : null,
              borderRadius: br,
              splashColor: c.splash,
              highlightColor: c.pressHighlight,
              child: Container(
                width: double.infinity,
                padding: widget.padding,
                decoration: BoxDecoration(
                  gradient: c.glassGradient,
                  borderRadius: br,
                  border: Border.all(
                    color: c.glassRim,
                    width: isDark ? Glass.rimWidthDark : Glass.rimWidthLight,
                  ),
                  boxShadow: [
                    BoxShadow(color: c.shadow, blurRadius: isDark ? 26 : 24, offset: const Offset(0, 8)),
                    BoxShadow(color: c.glow, blurRadius: 18, spreadRadius: -2, offset: const Offset(0, 1)),
                  ],
                ),
                // Top specular sheen: a thin highlight that reads as glass edge.
                foregroundDecoration: BoxDecoration(
                  borderRadius: br,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.18],
                    colors: [
                      Colors.white.withValues(alpha: isDark ? 0.06 : 0.35),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Backward-compatible alias
class GlassCard extends LiquidGlassCard {
  const GlassCard({
    super.key,
    required super.child,
    super.padding,
    super.isDark,
    super.onTap,
  });
}

class DashboardRefreshButton extends StatefulWidget {
  final bool isRefreshing;
  final VoidCallback? onPressed;
  final bool isDark;

  const DashboardRefreshButton({
    super.key,
    required this.isRefreshing,
    this.onPressed,
    this.isDark = true,
  });

  @override
  State<DashboardRefreshButton> createState() => _DashboardRefreshButtonState();
}

class _DashboardRefreshButtonState extends State<DashboardRefreshButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    if (widget.isRefreshing) _controller.repeat();
  }

  @override
  void didUpdateWidget(DashboardRefreshButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRefreshing != oldWidget.isRefreshing) {
      if (widget.isRefreshing) {
        _controller.repeat();
      } else {
        _controller.animateTo(
          1.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        ).then((_) {
          if (mounted) _controller.reset();
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'به‌روزرسانی (Refresh • ⌘R)',
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(),
      icon: RotationTransition(
        turns: _controller,
        child: Icon(
          CupertinoIcons.arrow_2_circlepath,
          color: AppColors.of(widget.isDark).textPrimary,
          size: 15,
        ),
      ),
      onPressed: widget.isRefreshing ? null : widget.onPressed,
    );
  }
}

class StaggerItem extends StatefulWidget {
  final int index;
  final Widget child;
  const StaggerItem({super.key, required this.index, required this.child});

  @override
  State<StaggerItem> createState() => _StaggerItemState();
}

class _StaggerItemState extends State<StaggerItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _opacity;
  late Animation<Offset> _offset;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _opacity = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

    if (widget.index == 0) {
      _ctrl.forward();
    } else {
      _timer = Timer(Duration(milliseconds: 35 * widget.index), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _offset,
        child: widget.child,
      ),
    );
  }
}

class CardTitle extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget? trailing;
  final Color? iconColor;
  final Color? textColor;
  final bool isDark;

  const CardTitle(
    this.title, {
    super.key,
    required this.icon,
    this.trailing,
    this.iconColor,
    this.textColor,
    this.isDark = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: iconColor?.withValues(alpha: isDark ? 0.18 : 0.12) ?? c.accentSoft,
                    borderRadius: const BorderRadius.all(Radius.circular(7)),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor ?? c.accent,
                    size: 14.5,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: AppText.cardTitle.c(textColor ?? c.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ]),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      );
  }
}
