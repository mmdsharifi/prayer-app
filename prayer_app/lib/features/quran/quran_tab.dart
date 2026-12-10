import 'package:flutter/cupertino.dart';

import '../../ui/shell/tab_scaffold.dart';

class QuranTab extends StatelessWidget {
  const QuranTab({super.key});

  @override
  Widget build(BuildContext context) => const TabScaffold(
    title: 'قرآن',
    child: ComingSoon(
      title: 'قرآن کریم',
      description:
          'فهرست سوره‌ها و جزءها، خواندن آیه‌به‌آیه با ترجمه، '
          'و تلاوت با قاریان منتخب.',
      icon: CupertinoIcons.book,
      milestone: 'M2–M3',
    ),
  );
}
