import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/app_settings.dart';
import '../core/bookmarks.dart';
import '../core/prayer_cities.dart';
import '../core/prayer_data.dart';
import '../core/prayer_schedule.dart';
import '../core/theme_resolution.dart';
import '../data/islamic_data_repository.dart';
import '../data/audio_downloads.dart';
import '../data/audio_engine.dart';
import '../data/font_downloads.dart';
import '../data/hadith_repository.dart';
import '../data/media_controls.dart';
import '../data/kv_store.dart';
import '../data/notify/local_notifier.dart';
import 'dhikr_audio.dart';
import 'dhikr_session.dart';
import '../data/quran_repository.dart';
import '../platform/desktop_integration.dart';
import 'hadith_session.dart';
import 'muhasaba_session.dart';
import 'reminder_scheduler.dart';
import 'quran_session.dart';
import 'recitation_session.dart';

/// App-wide state shared by every tab: content, settings, the chosen city
/// and its prayer table. Lives above the router so tabs never reload it.
class AppSession extends ChangeNotifier {
  final IslamicDataRepository repository;
  final SettingsController settings;

  /// Rebuild cadence for clocks and countdowns.
  static const tick = Duration(seconds: 15); // Timer interval

  AppSession({
    IslamicDataRepository? repository,
    SettingsController? settings,
    KeyValueStore? store,
    QuranRepository? quranRepository,
    AudioEngine Function()? audioEngine,
    MediaControls? mediaControls,
    AudioDownloads? audioDownloads,
    FontDownloads? fontDownloads,
    HadithRepository? hadithRepository,
    LocalNotifier? notifier,
  }) : _notifier = notifier ?? NoLocalNotifier(granted: false),
       repository = repository ?? HttpIslamicDataRepository(),
       settings = settings ?? SettingsController(),
       _store = store,
       _quranRepository = quranRepository,
       _audioEngine = audioEngine ?? JustAudioEngine.new,
       _mediaControls = mediaControls ?? const NoMediaControls(),
       _audioDownloads = audioDownloads,
       _fontDownloads = fontDownloads,
       _hadithRepository = hadithRepository {
    this.settings.addListener(_onSettingsChanged);
  }

  PrayerCityCatalog catalog = PrayerCityCatalog.fallback;

  /// Small persistent data (hidden moments, later bookmarks); opened on load.
  KeyValueStore? _store;
  KeyValueStore? get store => _store;

  final QuranRepository? _quranRepository;
  final LocalNotifier _notifier;

  /// Local reminders (NTF-*), replanned whenever the times change.
  late final ReminderScheduler reminders = ReminderScheduler(
    notifier: _notifier,
    settings: settings,
    timesOn: timesOn,
    store: () async => _store ??= await _openStore(),
  );
  final AudioEngine Function() _audioEngine;
  final MediaControls _mediaControls;
  final AudioDownloads? _audioDownloads;
  final FontDownloads? _fontDownloads;
  final HadithRepository? _hadithRepository;

  /// Quran text, packs and reading position; loads on first use (not at
  /// startup, spec 000 §12.2).
  late final QuranSession quran = QuranSession(
    repository: _quranRepository ?? AssetQuranRepository(),
    fonts: _fontDownloads ?? FontDownloads(),
    store: () async => _store ??= await _openStore(),
  );

  /// Recitation playback; the audio player is created on first play.
  late final RecitationSession recitation = RecitationSession(
    engine: _audioEngine,
    media: _mediaControls,
    text: () => quran.text,
    downloads: _audioDownloads ?? AudioDownloads(),
    store: () async => _store ??= await _openStore(),
  );

  /// Hadith starter set, pack and search (HDT-*); loads on first use.
  late final HadithSession hadith = HadithSession(
    _hadithRepository ??
        HadithRepository(store: () async => _store ??= await _openStore()),
  );

  /// Dhikr library, shared azkar progress and the free counter (DHK-*).
  late final DhikrSession dhikr = DhikrSession(
    () async => _store ??= await _openStore(),
  );

  /// Dhikr recitations (DHK-05). Starting one stops the Quran recitation.
  late final DhikrAudio dhikrAudio = DhikrAudio(
    engine: _audioEngine,
    saveAfterPlay: () => settings.value.saveDhikrAudio,
    onStart: () {
      if (recitation.active) recitation.stop();
    },
  );

  /// Saved ayahs, dhikrs, hadiths and moments (BMK-01); loads on first use.
  late final BookmarkStore bookmarks = BookmarkStore(
    () async => _store ??= await _openStore(),
  );

  /// The daily review (MHS-*); loads when Me or Muhasaba opens.
  late final MuhasabaSession muhasaba = MuhasabaSession(
    store: () async => _store ??= await _openStore(),
    dhikr: dhikr,
    reading: quran.reading,
    settings: settings,
    maghrib: () => timesOn(AppClock.now())['maghrib'],
  );

  /// Prayer times ("HH:mm", adjusted) on [day]'s date; empty before load.
  Map<String, String> timesOn(DateTime day) {
    final jt = jalaliToday(day);
    final raw = _data?.times['${jt.month}-${jt.day}'];
    return {
      if (raw is Map)
        for (final e in raw.entries)
          if (e.value is String) '${e.key}': e.value as String,
    };
  }

  /// Bundled content as loaded; [data] is it with the chosen city's table and
  /// the user's adjustments applied.
  PrayerData? _baseData;
  PrayerData? _data;
  Map<String, dynamic> _cityTimes = const {};
  int? _cityTimesId;
  AppSettings? _appliedSettings;
  int _cityRequest = 0;
  Timer? _timer;
  Future<void>? _loading;
  Object? loadError;

  PrayerData? get data => _data;
  bool get isReady => _data != null;
  PrayerCity get city => catalog.resolve(settings.value.cityId);

  /// Today's schedule, or null before the first load.
  PrayerSchedule? schedule([DateTime? now]) {
    final d = _data;
    return d == null
        ? null
        : PrayerSchedule.resolve(data: d, now: now ?? AppClock.now());
  }

  /// Dark or light for screens outside the dashboard (which owns its own
  /// toggle): the user's choice, else the platform, else solar night.
  bool isDark(BuildContext context) => resolveIsDark(
    settings.value.themeMode,
    platformBrightness: MediaQuery.maybePlatformBrightnessOf(context),
    isSolarNight: schedule()?.isNight ?? false,
  );

  /// Rebuilds dependents (pull-to-refresh, clock-sensitive views).
  void refresh() => notifyListeners();

  /// Loads content, the catalog, settings and the city table (once).
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        repository.loadData(),
        PrayerCityCatalog.load(),
      ]);
      _baseData = results[0] as PrayerData;
      _store ??= await _openStore();
      catalog = results[1] as PrayerCityCatalog;
      await settings.load(catalog: catalog);
      await _loadCity(settings.value.cityId);
      unawaited(reminders.start());
      _timer = Timer.periodic(tick, (_) {
        notifyListeners();
        _syncDesktop();
      });
    } catch (e) {
      loadError = e;
      notifyListeners();
    }
  }

  static Future<KeyValueStore> _openStore() async {
    try {
      return await SharedPrefsKeyValueStore.create();
    } catch (e) {
      // No platform storage (e.g. a test host): keep choices for this run.
      return MemoryKeyValueStore();
    }
  }

  /// Loads [cityId]'s table (falling back to the default city) and applies it.
  Future<void> _loadCity(int cityId) async {
    final request = ++_cityRequest;
    final city = catalog.resolve(cityId);
    Map<String, dynamic> times;
    try {
      times = await loadCityTimes(city.id);
    } catch (_) {
      times = city.id == catalog.defaultCityId
          ? const {}
          : await loadCityTimes(catalog.defaultCityId);
    }
    if (request != _cityRequest) return; // a newer city was picked meanwhile
    _cityTimes = times;
    _cityTimesId = city.id;
    _applySettings();
    notifyListeners();
  }

  void _applySettings() {
    final base = _baseData;
    if (base == null) return;
    _appliedSettings = settings.value;
    _data = applyPrayerSettings(base, settings.value, _cityTimes);
    _syncDesktop();
    unawaited(reminders.replan());
  }

  void _onSettingsChanged() {
    final next = settings.value;
    if (_baseData == null) return;
    if (catalog.resolve(next.cityId).id != _cityTimesId) {
      _loadCity(next.cityId);
    } else if (_appliedSettings == null ||
        _appliedSettings!.copyWith(themeMode: next.themeMode) != next) {
      // Theme-only changes don't need the table rebuilt.
      _applySettings();
    }
    notifyListeners();
  }

  void _syncDesktop() {
    final data = _data;
    if (data == null) return;
    final s = PrayerSchedule.resolve(data: data, now: AppClock.now());
    String? hadith;
    if (data.hadiths.isNotEmpty) {
      hadith =
          data.hadiths[s.jalali.day % data.hadiths.length]['fa'] as String?;
    }
    DesktopIntegration.sync(schedule: s, hadith: hadith);
  }

  @override
  void dispose() {
    _timer?.cancel();
    settings.removeListener(_onSettingsChanged);
    settings.dispose();
    quran.dispose();
    recitation.dispose();
    bookmarks.dispose();
    muhasaba.dispose();
    reminders.dispose();
    hadith.dispose();
    dhikr.dispose();
    dhikrAudio.dispose();
    super.dispose();
  }
}

/// Gives every route access to the [AppSession] and rebuilds dependents when
/// it notifies.
class AppScope extends InheritedNotifier<AppSession> {
  const AppScope({super.key, required AppSession session, required super.child})
    : super(notifier: session);

  static AppSession of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Without subscribing to changes (for callbacks).
  static AppSession read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Null outside the app (widget tests of a single component).
  static AppSession? maybeRead(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()?.notifier;
}
