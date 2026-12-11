import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../design/design_system.dart';

/// Frame for pages that open over the live sky from Me (Settings,
/// Bookmarks): a blurred scrim, a transparent bar with a back chevron and a
/// centred title.
class OverlayPageFrame extends StatelessWidget {
  final String title;
  final bool isDark;
  final Widget body;

  /// Key of the back button (tests).
  final Key? backKey;

  const OverlayPageFrame({
    super.key,
    required this.title,
    required this.isDark,
    required this.body,
    this.backKey,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    return Theme(
      data: AppTheme.build(isDark: isDark),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Stack(
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: Glass.blur / 2,
                  sigmaY: Glass.blur / 2,
                ),
                child: ColoredBox(
                  color: c.scrim.withValues(alpha: isDark ? 0.55 : 0.35),
                ),
              ),
            ),
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                leading: AppBackButton(key: backKey),
                title: Text(title, style: AppText.title.c(c.textPrimary)),
              ),
              body: body,
            ),
          ],
        ),
      ),
    );
  }
}
