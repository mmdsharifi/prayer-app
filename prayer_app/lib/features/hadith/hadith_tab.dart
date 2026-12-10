import 'package:flutter/cupertino.dart';

import '../../ui/shell/tab_scaffold.dart';

class HadithTab extends StatelessWidget {
  const HadithTab({super.key});

  @override
  Widget build(BuildContext context) => const TabScaffold(
    title: 'حدیث',
    child: ComingSoon(
      title: 'کتابخانهٔ حدیث',
      description:
          'احادیث دسته‌بندی‌شده با جست‌وجو؛ مجموعهٔ کامل '
          'فقط با درخواست شما دانلود و ذخیره می‌شود.',
      icon: CupertinoIcons.quote_bubble,
      milestone: 'M4',
    ),
  );
}
