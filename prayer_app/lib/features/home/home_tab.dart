import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_session.dart';
import '../../core/app_settings.dart';
import '../../core/quran/quran.dart';
import '../../ui/dashboard/dashboard.dart';
import '../../ui/quran/quran_widgets.dart';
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
  void initState() {
    super.initState();
    // Metadata and the reading position only, after the first frame (§12.2).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.read(context).quran.loadLight();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// HOME-02: the reader needs the text ready on its first frame for the
  /// ayah to fly into it.
  Future<void> _openAyah(AyahRef r) async {
    final router = GoRouter.of(context);
    await AppScope.read(context).quran.load();
    router.push(ayahLocation(r));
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
      child: ListenableBuilder(
        listenable: session.quran,
        builder: (context, _) => Dashboard(
          data: data,
          now: AppClock.now(),
          settings: session.settings,
          catalog: session.catalog,
          repository: session.repository,
          city: session.city,
          store: session.store,
          continueReading: _continueReading(session),
          onOpenAyah: _openAyah,
          scrollController: _scroll,
          initialThemeMode: session.settings.value.themeMode,
          onThemeChanged: (mode) => session.settings.update(
            session.settings.value.copyWith(themeMode: mode),
          ),
          onRefresh: session.refresh,
        ),
      ),
    );
  }

  Widget? _continueReading(AppSession session) {
    final q = session.quran;
    final meta = q.meta, pos = q.position;
    if (meta == null || pos == null) return null;
    return ContinueReadingCard(
      meta: meta,
      position: pos,
      isDark: session.isDark(context),
      onTap: () => GoRouter.of(context).push(ayahLocation(pos)),
    );
  }
}
