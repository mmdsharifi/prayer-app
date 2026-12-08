import 'package:flutter/widgets.dart';

import '../../widgets/pressable_scale.dart';

/// Tappable story card with a subtle press-scale effect.
class StoryCardInteractive extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;

  const StoryCardInteractive({
    super.key,
    required this.child,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      pressedScale: 0.985,
      child: child,
    );
  }
}
