import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

import '../design/design_system.dart';
import 'widgets/confetti.dart';

// ─────────────────────── Azkar Completion Celebratory Dialog ───────────────────────

class AzkarCompletionDialog extends StatefulWidget {
  final String categoryTitle;
  final bool isDark;
  final VoidCallback onReturnToDashboard;
  final VoidCallback? onReviewAzkar;

  const AzkarCompletionDialog({
    super.key,
    required this.categoryTitle,
    required this.isDark,
    required this.onReturnToDashboard,
    this.onReviewAzkar,
  });

  static Future<void> show(
    BuildContext context, {
    required String categoryTitle,
    required bool isDark,
    required VoidCallback onReturnToDashboard,
    VoidCallback? onReviewAzkar,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Palette.black.withValues(alpha: isDark ? 0.65 : 0.45),
      builder: (dialogCtx) => AzkarCompletionDialog(
        categoryTitle: categoryTitle,
        isDark: isDark,
        onReturnToDashboard: onReturnToDashboard,
        onReviewAzkar: onReviewAzkar,
      ),
    );
  }

  @override
  State<AzkarCompletionDialog> createState() => _AzkarCompletionDialogState();
}

class _AzkarCompletionDialogState extends State<AzkarCompletionDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;
  late List<ConfettiParticle> _particles;
  final math.Random _rng = math.Random();

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );

    const colors = [
      Palette.emerald500, // Emerald
      Palette.sky400, // Sky Blue
      Palette.amber500, // Gold / Amber
      Color(0xFF8B5CF6), // Purple
      Color(0xFFEC4899), // Pink
      Palette.emerald400, // Mint
      Palette.amber400, // Yellow
      Palette.white,
    ];

    _particles = List.generate(65, (i) {
      final angle = _rng.nextDouble() * math.pi * 2;
      final speed = 0.4 + _rng.nextDouble() * 1.8;
      return ConfettiParticle(
        x: 0,
        y: 0,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - 1.2, // bias upwards initially
        size: 5.0 + _rng.nextDouble() * 7.0,
        color: colors[_rng.nextInt(colors.length)],
        rotation: _rng.nextDouble() * math.pi * 2,
        vRot: (_rng.nextDouble() - 0.5) * 8.0,
        isCircle: i % 3 == 0,
      );
    });

    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final c = AppColors.of(isDark);

    return Stack(
      alignment: Alignment.center,
      children: [
        // Confetti Canvas in the background
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _animCtrl,
              builder: (context, _) => CustomPaint(
                painter: ConfettiPainter(
                  particles: _particles,
                  progress: _animCtrl.value,
                ),
              ),
            ),
          ),
        ),

        // Dialog Content
        Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Radii.xl),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 26,
                  ),
                  decoration: BoxDecoration(
                    gradient: isDark
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Palette.slate800.withValues(alpha: 0.92),
                              Palette.slate900.withValues(alpha: 0.95),
                              Palette.slate950.withValues(alpha: 0.98),
                            ],
                          )
                        : LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Palette.white.withValues(alpha: 0.96),
                              Palette.slate50.withValues(alpha: 0.92),
                              Palette.sky50.withValues(alpha: 0.94),
                            ],
                          ),
                    borderRadius: BorderRadius.circular(Radii.xl),
                    border: Border.all(
                      color: isDark
                          ? Palette.emerald400.withValues(alpha: 0.35)
                          : Palette.emerald500.withValues(alpha: 0.40),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Palette.emerald500.withValues(
                          alpha: isDark ? 0.25 : 0.15,
                        ),
                        blurRadius: 32,
                        spreadRadius: 2,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: Palette.black.withValues(
                          alpha: isDark ? 0.40 : 0.08,
                        ),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Glowing Festive Icon
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Palette.emerald500, Palette.emerald600],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Palette.emerald500.withValues(alpha: 0.45),
                              blurRadius: 20,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          CupertinoIcons.checkmark_seal_fill,
                          color: Palette.white,
                          size: 38,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Main Title: الحمدلله
                      Text(
                        '«الْحَمْدُ لِلَّٰهِ»',
                        style: TextStyle(
                          color: c.highlight,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),

                      // Subtitle
                      Text(
                        'اذکار امروز خوانده شده',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),

                      Text(
                        'تمام ${widget.categoryTitle} به لطف خداوند با موفقیت و تسبیح به پایان رسید.',
                        style: AppText.body.copyWith(
                          color: c.textMuted,
                          height: 1.5,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),

                      // Spiritual Ayah Box
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (isDark ? Palette.emerald500 : Palette.emerald600)
                                  .withValues(alpha: isDark ? 0.12 : 0.08),
                          borderRadius: Radii.mdBr,
                          border: Border.all(
                            color: Palette.emerald500.withValues(
                              alpha: isDark ? 0.25 : 0.20,
                            ),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          '«أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ»',
                          style: TextStyle(
                            color: isDark ? Palette.emerald300 : c.active,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            fontStyle: FontStyle.italic,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 22),

                      // Action Button 1: بازگشت به صفحه اصلی (Primary)
                      SizedBox(
                        width: double.infinity,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Palette.emerald500, Palette.emerald600],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Palette.emerald500.withValues(
                                  alpha: 0.35,
                                ),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                Navigator.of(context).pop(); // Close dialog
                                widget.onReturnToDashboard();
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(vertical: 13),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      CupertinoIcons.house_fill,
                                      color: Palette.white,
                                      size: 17,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'بازگشت به صفحه اصلی',
                                      style: TextStyle(
                                        color: Palette.white,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Action Button 2: مرور مجدد ذکرها (Secondary)
                      SizedBox(
                        width: double.infinity,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              Navigator.of(context).pop(); // Close dialog
                              widget.onReviewAzkar?.call();
                            },
                            borderRadius: Radii.mdBr,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Center(
                                child: Text(
                                  'مرور مجدد ذکرها',
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 13.0,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
