import 'dart:async';
import 'package:flutter/material.dart';
import 'core/app_settings.dart';
import 'core/prayer_cities.dart';
import 'core/prayer_data.dart';
import 'core/prayer_schedule.dart';
import 'data/islamic_data_repository.dart';
import 'platform/desktop_integration.dart';
import 'ui/dashboard/dashboard.dart';
import 'ui/design/design_system.dart';

class PrayerApp extends StatelessWidget {
  /// Content and weather source; defaults to the network repository.
  final IslamicDataRepository? repository;
  const PrayerApp({super.key, this.repository});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'اذکار من',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(isDark: false),
        darkTheme: AppTheme.build(isDark: true),
        home: HomePage(repository: repository),
      );
}

class HomePage extends StatefulWidget {
  final IslamicDataRepository? repository;
  const HomePage({super.key, this.repository});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final IslamicDataRepository _repository =
      widget.repository ?? HttpIslamicDataRepository();
  final SettingsController _settings = SettingsController();
  late Future<PrayerData> _future;
  Timer? _timer;

  PrayerCityCatalog _catalog = PrayerCityCatalog.fallback;

  /// Bundled content as loaded; [_data] is it with the chosen city's prayer
  /// table and the user's adjustments applied.
  PrayerData? _baseData;
  PrayerData? _data;
  Map<String, dynamic> _cityTimes = const {};
  int? _cityTimesId;
  AppSettings? _appliedSettings;
  int _cityRequest = 0;

  @override
  void initState() {
    super.initState();
    _future = _initialLoad();
    _settings.addListener(_onSettingsChanged);
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
      _syncDesktop();
    });
  }

  Future<PrayerData> _initialLoad() async {
    final results = await Future.wait([
      _repository.loadData(),
      PrayerCityCatalog.load(),
    ]);
    _baseData = results[0] as PrayerData;
    _catalog = results[1] as PrayerCityCatalog;
    await _settings.load(catalog: _catalog);
    await _loadCity(_settings.value.cityId);
    return _data!;
  }

  PrayerCity get _city => _catalog.resolve(_settings.value.cityId);

  /// Loads [cityId]'s table (falling back to the default city) and applies it.
  Future<void> _loadCity(int cityId) async {
    final request = ++_cityRequest;
    final city = _catalog.resolve(cityId);
    Map<String, dynamic> times;
    try {
      times = await loadCityTimes(city.id);
    } catch (_) {
      times = city.id == _catalog.defaultCityId
          ? const {}
          : await loadCityTimes(_catalog.defaultCityId);
    }
    if (request != _cityRequest) return; // a newer city was picked meanwhile
    _cityTimes = times;
    _cityTimesId = city.id;
    _applySettings();
    if (mounted) setState(() {});
  }

  void _applySettings() {
    final base = _baseData;
    if (base == null) return;
    _appliedSettings = _settings.value;
    _data = applyPrayerSettings(base, _settings.value, _cityTimes);
    _syncDesktop();
  }

  void _onSettingsChanged() {
    final next = _settings.value;
    if (_baseData == null) return;
    if (_catalog.resolve(next.cityId).id != _cityTimesId) {
      _loadCity(next.cityId);
    } else if (_appliedSettings == null ||
        _appliedSettings!.copyWith(themeMode: next.themeMode) != next) {
      // Theme-only changes don't need the table rebuilt.
      _applySettings();
    }
    if (mounted) setState(() {});
  }

  void _syncDesktop() {
    final data = _data;
    if (data == null) return;
    final schedule = PrayerSchedule.resolve(data: data, now: AppClock.now());
    String? hadith;
    if (data.hadiths.isNotEmpty) {
      hadith =
          data.hadiths[schedule.jalali.day % data.hadiths.length]['fa']
              as String?;
    }
    DesktopIntegration.sync(schedule: schedule, hadith: hadith);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _settings.removeListener(_onSettingsChanged);
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: FutureBuilder<PrayerData>(
          future: _future,
          builder: (context, snap) {
            if (!snap.hasData || _data == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return Dashboard(
              data: _data!,
              now: AppClock.now(),
              settings: _settings,
              catalog: _catalog,
              repository: _repository,
              city: _city,
              initialThemeMode: _settings.value.themeMode,
              onThemeChanged: (mode) =>
                  _settings.update(_settings.value.copyWith(themeMode: mode)),
              onRefresh: () {
                if (mounted) setState(() {});
              },
            );
          },
        ),
      ),
    );
  }
}
