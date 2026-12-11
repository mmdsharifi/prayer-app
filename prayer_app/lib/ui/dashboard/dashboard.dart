import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_settings.dart';
import '../../core/azkar_controller.dart';
import '../../core/moments/moment_engine.dart';
import '../../core/prayer_cities.dart';
import '../../core/prayer_data.dart';
import '../../core/prayer_schedule.dart';
import '../../core/quran/quran.dart' show AyahRef;
import '../../core/theme_resolution.dart';
import '../../data/islamic_data_repository.dart';
import '../../data/kv_store.dart';
import '../../platform/desktop_integration.dart';
import '../../platform/splash/splash.dart';
import '../azkar/azkar_view.dart';
import '../../core/scene_phase.dart';
import '../../core/weather_codes.dart';
import '../background/scene_backdrop.dart';
import '../background/season.dart';
import '../design/design_system.dart';
import '../moments/moment_carousel.dart';
import '../moments/moment_page.dart';
import '../settings/settings_page.dart';
import 'widgets/dashboard_header.dart';
import 'widgets/hadith_card.dart';
import 'widgets/prayer_times_bar.dart';
import 'widgets/quran_juz_card.dart';
import 'widgets/sunan_card.dart';
import 'widgets/today_card.dart';
import 'widgets/weather_card.dart';
import 'widgets/zikr_progress_card.dart';
import '../widgets/glass_card.dart';

// ─────────────────────── Dashboard & Calendar View ───────────────────────

class Dashboard extends StatefulWidget {
  final PrayerData data;
  final DateTime now;
  final VoidCallback? onRefresh;
  final AppThemeMode? initialThemeMode;
  final ValueChanged<AppThemeMode>? onThemeChanged;

  /// User settings (city, time zone, …). When null the settings button is
  /// hidden.
  final SettingsController? settings;

  /// Cities offered in settings, and the one in use (weather is fetched for it).
  final PrayerCityCatalog catalog;
  final PrayerCity city;

  /// Weather source; defaults to the network repository.
  final IslamicDataRepository? repository;

  /// Lets the shell scroll Home back to the top on tab re-tap (NAV-03).
  /// Owned by the dashboard when null.
  final ScrollController? scrollController;

  /// Where "hide for today" is kept (MOM-33); in memory when null.
  final KeyValueStore? store;

  /// The app's shared azkar progress (DHK-02); the dashboard makes its own
  /// when null (tests).
  final AzkarController? azkarController;

  /// *Continue reading* (QRN-04), shown after the Moment carousel (HOME-01).
  final Widget? continueReading;

  /// Home's daily hadith (HDT-04); replaces the legacy card when given.
  final Widget? dailyHadith;

  /// Opens the Quran reader at an ayah (HOME-02).
  final ValueChanged<AyahRef>? onOpenAyah;

  const Dashboard({
    super.key,
    required this.data,
    required this.now,
    this.continueReading,
    this.dailyHadith,
    this.onOpenAyah,
    this.onRefresh,
    this.initialThemeMode,
    this.onThemeChanged,
    this.settings,
    this.catalog = PrayerCityCatalog.fallback,
    this.city = PrayerCity.bukan,
    this.repository,
    this.scrollController,
    this.store,
    this.azkarController,
  });

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  Map<String, dynamic>? weather;
  String weatherError = '';
  bool _isLoadingWeather = false;
  bool _isRefreshing = false;
  late AppThemeMode _themeMode;

  late AzkarController _azkarController;
  late final ScrollController _scrollController =
      widget.scrollController ?? ScrollController();

  /// Moments hidden for today (MOM-33) and the day they belong to.
  Set<String> _hiddenMoments = const {};
  String _hiddenDay = '';
  static const _hiddenKey = 'moments.hidden';

  /// When rain was last seen, for "rain just stopped" (MOM-08b).
  DateTime? _lastRainAt;

  /// Fires at the next Moment window boundary (MOM-32).
  Timer? _momentTimer;

  /// The first card: rain splashes on it, snow settles on it.
  final GlobalKey _todayKey = GlobalKey();

  /// Scene preview overrides, e.g. `?phase=sunset&season=winter&weather=snow`.
  static final Map<String, String> _sceneOverrides = Uri.base.queryParameters;

  static T? _override<T extends Enum>(String key, List<T> values) {
    final v = _sceneOverrides[key];
    if (v == null) return null;
    for (final e in values) {
      if (e.name == v) return e;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialThemeMode ?? AppThemeMode.system;
    _azkarController = widget.azkarController ??
        AzkarController(
          morningList: widget.data.fullMorningAzkar,
          eveningList: widget.data.fullEveningAzkar,
        );
    _azkarController.addListener(_onAzkarChanged);
    _loadWeather();
    _loadHiddenMoments();
    _scheduleMomentTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) => hideWebSplash());
  }

  @override
  void didUpdateWidget(Dashboard old) {
    super.didUpdateWidget(old);
    final mode = widget.initialThemeMode;
    if (mode != null && mode != old.initialThemeMode) _themeMode = mode;
    final c = widget.city;
    if (c.latitude != _weatherLat || c.longitude != _weatherLon) {
      weather = null;
      _lastRainAt = null;
      _loadWeather();
    }
    _scheduleMomentTimer();
  }

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadHiddenMoments() async {
    final store = widget.store;
    if (store == null) return;
    final res = await store.getJson(_hiddenKey);
    final v = res.valueOrNull;
    if (!mounted || v is! Map) return;
    setState(() {
      _hiddenDay = v['day'] as String? ?? '';
      _hiddenMoments = {for (final id in (v['ids'] as List? ?? const [])) '$id'};
    });
  }

  /// Hidden ids for [now]'s day; yesterday's choices no longer apply.
  Set<String> _hiddenFor(DateTime now) =>
      _hiddenDay == _dayKey(now) ? _hiddenMoments : const {};

  void _hideMoment(Recommendation r) {
    final day = _dayKey(widget.now);
    setState(() {
      _hiddenMoments = {..._hiddenFor(widget.now), r.id};
      _hiddenDay = day;
    });
    widget.store?.setJson(_hiddenKey, {'day': day, 'ids': _hiddenMoments.toList()});
  }

  MomentContext _momentContext(PrayerSchedule schedule) {
    final now = widget.now;
    bool done(String category) => _azkarController
        .getProgressInfo(category: category, now: now, prayerTimes: schedule.prayerTimes)
        .isCompleted;
    final code = weather?['code'] as int?;
    return MomentContext(
      now: now,
      times: MomentContext.timesFromData(widget.data, now),
      weather: code == null
          ? null
          : MomentWeather(
              code: code,
              windKmh: (weather?['wind'] as num?)?.toDouble(),
              lastRainAt: _lastRainAt,
            ),
      morningDone: done('morning'),
      eveningDone: done('evening'),
      includeWeak: widget.settings?.value.showWeakNarrations ?? false,
      hidden: _hiddenFor(now),
    );
  }

  /// Re-evaluates the carousel exactly when a window opens or closes,
  /// instead of polling (MOM-32).
  void _scheduleMomentTimer() {
    _momentTimer?.cancel();
    if (widget.data.moments.isEmpty) return;
    final schedule = PrayerSchedule.resolve(data: widget.data, now: widget.now);
    final next = nextMomentChange(widget.data.moments, _momentContext(schedule));
    if (next == null) return;
    final wait = next.difference(widget.now);
    _momentTimer = Timer(wait.isNegative ? Duration.zero : wait, () {
      if (!mounted) return;
      widget.onRefresh?.call();
      setState(() {});
    });
  }

  void _openMoment(Recommendation r, bool isDark) {
    final path = r.rule.link.path;
    if (path == '/dhikr/morning' || path == '/dhikr/evening') {
      _openFullAzkar(isDark: isDark, category: path.split('/').last, storyMode: true);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (path.startsWith('/quran') && router != null) {
      // The surah reader arrives in M2; until then open the Quran tab.
      router.go('/quran');
      return;
    }
    Navigator.of(context).push(MomentPage.route(r.rule, isDark: isDark));
  }

  Future<void> _openSettings(bool isDark) async {
    final controller = widget.settings;
    if (controller == null) return;
    // Settings covers the tab bar, so it goes on the root navigator.
    await Navigator.of(context, rootNavigator: true).push(
      SettingsPage.route(controller: controller, catalog: widget.catalog, isDark: isDark),
    );
  }

  @override
  void dispose() {
    _momentTimer?.cancel();
    _azkarController.removeListener(_onAzkarChanged);
    if (widget.azkarController == null) _azkarController.dispose();
    if (widget.scrollController == null) _scrollController.dispose();
    super.dispose();
  }

  void _onAzkarChanged() {
    if (mounted) setState(() {});
  }

  void _setThemeMode(AppThemeMode mode) {
    setState(() => _themeMode = mode);
    widget.onThemeChanged?.call(mode);
  }

  late final IslamicDataRepository _repository = widget.repository ?? HttpIslamicDataRepository();

  double? _weatherLat;
  double? _weatherLon;

  Future<void> _loadWeather() async {
    final city = widget.city;
    _weatherLat = city.latitude;
    _weatherLon = city.longitude;
    setState(() {
      _isLoadingWeather = true;
      weatherError = '';
    });
    try {
      final w = await _repository.fetchWeather(lat: city.latitude, lon: city.longitude);
      if (city.latitude != _weatherLat || city.longitude != _weatherLon) return; // superseded
      if (mounted) {
        setState(() {
          if (w != null) {
            weather = w;
            weatherError = '';
            if (MomentWeather.isRainCode(w['code'] as int? ?? 0)) {
              _lastRainAt = widget.now;
            }
          } else {
            weatherError = 'عدم اتصال به اینترنت';
          }
          _isLoadingWeather = false;
        });
        final schedule = PrayerSchedule.resolve(data: widget.data, now: widget.now);
        String? hadith;
        if (widget.data.hadiths.isNotEmpty) {
          hadith = widget.data.hadiths[schedule.jalali.day % widget.data.hadiths.length]['fa'] as String?;
        }
        DesktopIntegration.sync(schedule: schedule, hadith: hadith);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          weatherError = 'عدم اتصال به اینترنت';
          _isLoadingWeather = false;
        });
      }
    }
  }

  Future<void> _refreshAll() async {
    setState(() => _isRefreshing = true);
    await _loadWeather();
    widget.onRefresh?.call();
    final schedule = PrayerSchedule.resolve(data: widget.data, now: AppClock.now());
    String? hadith;
    if (widget.data.hadiths.isNotEmpty) {
      hadith = widget.data.hadiths[schedule.jalali.day % widget.data.hadiths.length]['fa'] as String?;
    }
    await DesktopIntegration.sync(schedule: schedule, hadith: hadith);
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) {
      setState(() => _isRefreshing = false);
    }
  }

  Future<void> _openFullAzkar({
    required bool isDark,
    String? category,
    bool storyMode = true,
    int? initialIndex,
  }) async {
    final cat = category ?? 'morning';
    await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (context) => AzkarView(
          data: widget.data,
          controller: _azkarController,
          initialCategory: cat,
          initialStoryMode: storyMode,
          initialIndex: initialIndex,
          isDark: isDark,
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final schedule = PrayerSchedule.resolve(data: widget.data, now: widget.now);
    final isDark = resolveIsDark(
      _themeMode,
      platformBrightness: MediaQuery.maybeOf(context)?.platformBrightness,
      isSolarNight: schedule.isNight,
    );

    final macHeader = DashboardHeader(
      isDark: isDark,
      themeMode: _themeMode,
      onThemeModeChanged: _setThemeMode,
      onOpenSettings: widget.settings == null ? null : () => _openSettings(isDark),
    );

    final unifiedPrayerBar = PrayerTimesBar(schedule: schedule, isDark: isDark, now: widget.now);

    final weatherCard = WeatherCard(
      isDark: isDark,
      weather: weather,
      weatherError: weatherError,
      cityName: widget.city.name,
      isLoadingWeather: _isLoadingWeather,
      isRefreshing: _isRefreshing,
      onRefresh: _refreshAll,
    );

    final activeAzkarCategory = AzkarController.resolveCategoryForTime(
      now: widget.now,
      prayerTimes: schedule.prayerTimes,
    );
    final azkarInfo = _azkarController.getProgressInfo(
      category: activeAzkarCategory,
      now: widget.now,
      prayerTimes: schedule.prayerTimes,
    );

    final zikrCard = ZikrProgressCard(
      isDark: isDark,
      activeAzkarCategory: activeAzkarCategory,
      azkarInfo: azkarInfo,
      onTap: () => _openFullAzkar(isDark: isDark, category: activeAzkarCategory, storyMode: true),
    );

    Widget metricsBar = LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 580;
        if (isWide) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 11, child: weatherCard),
                const SizedBox(width: Space.cardGap),
                Expanded(flex: 10, child: zikrCard),
              ],
            ),
          );
        } else {
          return Column(
            children: [
              weatherCard,
              const SizedBox(height: Space.cardGap),
              zikrCard,
            ],
          );
        }
      },
    );

    final moments = recommend(widget.data.moments, _momentContext(schedule));
    final momentCarousel = MomentCarousel(
      key: const ValueKey('momentCarousel'),
      items: moments,
      isDark: isDark,
      onOpen: (r) => _openMoment(r, isDark),
      onHide: _hideMoment,
    );

    final todayCard = KeyedSubtree(
      key: _todayKey,
      child: TodayCard(schedule: schedule, now: widget.now, isDark: isDark),
    );
    final hadithCard = widget.dailyHadith ??
        HadithCard(data: widget.data, now: widget.now, isDark: isDark);
    final sunanCard = SunanCard(sunan: schedule.sunan, isDark: isDark);
    final quranCard = QuranJuzCard(
      data: widget.data,
      now: widget.now,
      isDark: isDark,
      onOpenAyah: widget.onOpenAyah,
    );

    return Theme(
      data: AppTheme.build(isDark: isDark),
      child: Stack(children: [
      Positioned.fill(
        child: SceneBackdrop(
          phase: _override('phase', ScenePhase.values) ?? schedule.phase,
          season: _override('season', Season.values) ?? seasonForJalaliMonth(schedule.jalali.month),
          condition: _override('weather', SkyCondition.values) ?? skyConditionFor(weather?['code'] as int?),
          weatherObstacleKey: _todayKey,
          isDark: isDark,
          now: widget.now,
          prayerTimes: schedule.prayerTimes,
          hijriDay: schedule.hijri.day,
          scrollController: _scrollController,
        ),
      ),
      if (!_sceneOverrides.containsKey('bare')) SafeArea(
        child: Column(children: [
          macHeader,
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: Space.pageGutter, vertical: Space.sm),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: Space.contentMaxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top 1/3 viewport space to showcase animated landscape & celestial visuals
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final h = MediaQuery.of(context).size.height;
                          final topGap = (h * 0.26).clamp(100.0, 220.0);
                          return SizedBox(height: topGap);
                        },
                      ),
                      StaggerItem(index: 0, child: todayCard),
                      const SizedBox(height: Space.cardGap),
                      StaggerItem(index: 1, child: unifiedPrayerBar),
                      // HOME-01: the Moment carousel follows the times bar.
                      if (widget.data.moments.isNotEmpty) ...[
                        const SizedBox(height: Space.cardGap),
                        StaggerItem(index: 2, child: momentCarousel),
                      ],
                      if (widget.continueReading != null) ...[
                        const SizedBox(height: Space.cardGap),
                        StaggerItem(index: 2, child: widget.continueReading!),
                      ],
                      const SizedBox(height: Space.cardGap),
                      StaggerItem(index: 3, child: metricsBar),
                      const SizedBox(height: Space.cardGap),
                      StaggerItem(index: 4, child: quranCard),
                      const SizedBox(height: Space.cardGap),
                      StaggerItem(
                        index: 5,
                        child: LayoutBuilder(builder: (context, constraints) {
                          final isWide = constraints.maxWidth > 640;
                          if (isWide) {
                            return IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: sunanCard),
                                  const SizedBox(width: Space.cardGap),
                                  Expanded(child: hadithCard),
                                ],
                              ),
                            );
                          } else {
                            return Column(
                              children: [
                                sunanCard,
                                const SizedBox(height: Space.cardGap),
                                hadithCard,
                              ],
                            );
                          }
                        }),
                      ),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    ]),
    );
  }
}


