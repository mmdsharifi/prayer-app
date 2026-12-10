import 'package:flutter/cupertino.dart';

import '../../ui/shell/tab_scaffold.dart';

class DhikrTab extends StatelessWidget {
  const DhikrTab({super.key});

  @override
  Widget build(BuildContext context) => const TabScaffold(
    title: 'اذکار',
    child: ComingSoon(
      title: 'اذکار و دعاها',
      description:
          'اذکار صبح و شام، بعد از نماز، خواب و سفر، '
          'با شمارنده و پخش یک‌جا.',
      icon: CupertinoIcons.sparkles,
      milestone: 'M5',
    ),
  );
}
