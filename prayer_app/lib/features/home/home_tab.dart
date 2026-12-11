import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_router.dart' show loadHadithFeature;
import '../../app/app_session.dart';
import '../../core/hadith/hadith.dart';
import '../../ui/hadith/hadith_widgets.dart';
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
      if (!mounted) return;
      final s = AppScope.read(context);
      s.quran.loadLight();
      s.hadith.loadLight(); // the starter set only (HDT-01)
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
        listenable: Listenable.merge([session.quran, session.hadith]),
        builder: (context, _) => Dashboard(
          data: data,
          now: AppClock.now(),
          settings: session.settings,
          catalog: session.catalog,
          repository: session.repository,
          city: session.city,
          store: session.store,
          azkarController: session.dhikr.azkar(data),
          continueReading: _continueReading(session),
          dailyHadith: _dailyHadith(session),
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

  /// HOME-03: the hadith feature is a deferred library (HDT-07); load it
  /// before pushing so the Arabic text can fly into the detail page.
  Future<void> _openHadith(Hadith h) async {
    final router = GoRouter.of(context);
    await loadHadithFeature();
    router.push('/hadith/${h.id}');
  }

  Widget? _dailyHadith(AppSession session) {
    final h = session.hadith.daily(AppClock.now());
    if (h == null) return null;
    return DailyHadithCard(
      hadith: h,
      isDark: session.isDark(context),
      onTap: () => _openHadith(h),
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
