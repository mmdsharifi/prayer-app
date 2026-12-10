import 'package:flutter/material.dart';

import '../../app/app_session.dart';
import '../../core/app_settings.dart';
import '../../ui/dashboard/dashboard.dart';
import '../../ui/shell/app_shell.dart';

/// Home: the living dashboard, fed by the shared [AppSession].
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    final data = session.data;
    if (data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return TabScrollToTop(
      tab: 0,
      controller: _scroll,
      child: Dashboard(
        data: data,
        now: AppClock.now(),
        settings: session.settings,
        catalog: session.catalog,
        repository: session.repository,
        city: session.city,
        store: session.store,
        scrollController: _scroll,
        initialThemeMode: session.settings.value.themeMode,
        onThemeChanged: (mode) => session.settings.update(
          session.settings.value.copyWith(themeMode: mode),
        ),
        onRefresh: session.refresh,
      ),
    );
  }
}
