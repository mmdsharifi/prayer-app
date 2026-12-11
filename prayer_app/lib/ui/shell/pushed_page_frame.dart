import 'package:flutter/material.dart';

import '../design/design_system.dart';

/// Opaque page frame for routes pushed over the shell (hadith and dhikr
/// pages): themed top bar with the shared back button, content capped at
/// 720 wide.
class PushedPageFrame extends StatelessWidget {
  final String title;
  final bool isDark;
  final Widget child;
  final List<Widget> actions;
  const PushedPageFrame({
    super.key,
    required this.title,
    required this.isDark,
    required this.child,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(isDark);
    final bg = isDark ? Palette.slate950 : Palette.slate50;
    return Theme(
      data: AppTheme.build(isDark: isDark),
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          leading: const AppBackButton(),
          backgroundColor: bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Text(title, style: AppText.title.c(c.textPrimary)),
          actions: actions,
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
