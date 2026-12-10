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
    this.padding = Space.cardPadding,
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
      duration: Motion.pressDuration,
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
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: Space.minTap, height: Space.minTap),
      icon: RotationTransition(
        turns: _controller,
        child: Icon(
          CupertinoIcons.arrow_2_circlepath,
          color: AppColors.of(widget.isDark).textSecondary,
          size: 16,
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

/// Hairline divider used inside cards, with symmetric breathing room.
class CardDivider extends StatelessWidget {
  final double spacing;
  final bool isDark;
  const CardDivider({super.key, required this.isDark, this.spacing = Space.section});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: spacing),
        child: SizedBox(height: 1, child: ColoredBox(color: AppColors.of(isDark).divider)),
      );
}

/// Tinted square icon tile. [size] is the outer box; the glyph scales with it.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final bool isDark;
  final double size;
  const IconBadge({super.key, required this.icon, required this.color, required this.isDark, this.size = 28});

  @override
  Widget build(BuildContext context) {
    final radius = size >= 36 ? Radii.md : Radii.sm;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, color: color, size: (size * 0.52).roundToDouble()),
    );
  }
}

class CardTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget? trailing;
  final Color? iconColor;
  final Color? textColor;
  final bool isDark;

  const CardTitle(
    this.title, {
    super.key,
    required this.icon,
    this.subtitle,
    this.trailing,
    this.iconColor,
    this.textColor,
    this.isDark = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final hasSub = subtitle != null && subtitle!.isNotEmpty;
    return Row(
      children: [
        IconBadge(icon: icon, color: iconColor ?? c.accent, isDark: isDark, size: hasSub ? 34 : 28),
        const SizedBox(width: Space.md - 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: AppText.cardTitle.c(textColor ?? c.textPrimary),
                overflow: TextOverflow.ellipsis,
              ),
              if (hasSub) ...[
                const SizedBox(height: Space.xxs),
                Text(
                  subtitle!,
                  style: AppText.caption.c(c.textMuted),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: Space.sm),
          trailing!,
        ],
      ],
    );
  }
}
