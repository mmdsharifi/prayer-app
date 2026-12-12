import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../core/app_settings.dart';
import '../core/azkar_controller.dart';
import '../core/muhasaba/auto_fill.dart';
import '../core/muhasaba/deeds.dart';
import '../core/muhasaba/muhasaba_journal.dart';
import '../core/prayer_data.dart';
import '../data/kv_store.dart';
import 'dhikr_session.dart';
import 'reading_log.dart';

/// Muhasaba (MHS-*): the deed list, the journal, and the counts the app
/// fills in from the adhkar, the free counter and Quran reading (MHS-02).
class MuhasabaSession extends ChangeNotifier {
  final DhikrSession dhikr;
  final ReadingLog reading;
  final SettingsController settings;

  /// Today's maghrib ("HH:mm"), for a day that closes at maghrib (MHS-06).
  final String? Function() maghrib;
  final DateTime Function() clock;
  final AssetBundle? _bundle;
  final Future<KeyValueStore> Function() _storeFn;

  late final MuhasabaJournal journal;

  MuhasabaSession({
    required Future<KeyValueStore> Function() store,
    required this.dhikr,
    required this.reading,
    required this.settings,
    required this.maghrib,
    this.clock = AppClock.now,
    AssetBundle? bundle,
  }) : _bundle = bundle,
       _storeFn = store {
    journal = MuhasabaJournal(store);
  }

  DeedCatalog? catalog;
  Object? loadError;
  Future<void>? _loading;
  AzkarController? _azkar;

  /// What each source showed when last counted, for one calendar day:
  /// `{date, values: {deedId: n}}`. Only the growth since then is added,
  /// so counts land on the Muhasaba day they were made in (MHS-06) and a
  /// cleared journal isn't filled again from the same counts (MHS-07).
  static const seenKey = 'muhasaba.seen';
  ({String date, Map<String, int> values})? _seen;

  bool get isReady => catalog != null && journal.isLoaded;

  /// The Muhasaba date now (MHS-06).
  String get today => muhasabaDay(
    clock(),
    boundary: settings.value.dayBoundary,
    maghrib: maghrib(),
  );

  Future<void> load(PrayerData data) => _loading ??= _load(data);

  bool _listening = false;

  Future<void> _load(PrayerData data) async {
    try {
      final bundle = _bundle ?? rootBundle;
      final raw = utf8.decode(
        (await bundle.load('assets/alamal/deeds.json')).buffer.asUint8List(),
      );
      catalog = DeedCatalog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      _azkar = dhikr.azkar(data);
      // Listen before anything shows, so a count made now is not missed;
      // only once, even when a failed load is tried again.
      if (!_listening) {
        _listening = true;
        _azkar!.addListener(sync);
        dhikr.tasbih.addListener(sync);
        reading.addListener(sync);
      }
      await Future.wait([journal.load(), reading.load(), _loadSeen()]);
      sync();
      // The library brings the free counter's saved counts.
      dhikr.load(data).then((_) => sync(), onError: (_) {});
    } catch (e) {
      loadError = e;
      _loading = null;
    }
    notifyListeners();
  }

  Future<void> _loadSeen() async {
    final saved = (await (await _storeFn()).getJson(seenKey)).valueOrNull;
    if (saved is Map && saved['date'] is String && saved['values'] is Map) {
      _seen = (
        date: saved['date'] as String,
        values: {
          for (final e in (saved['values'] as Map).entries)
            if (e.value is int) '${e.key}': e.value as int,
        },
      );
    } else {
      // First run since counts became additive: what the old version wrote
      // for today already holds today's counts.
      final date = isoDate(clock());
      await journal.load();
      _seen = (
        date: date,
        values: {for (final id in autoDeedIds) id: journal.count(date, id)},
      );
    }
  }

  Future<void> _seenWrites = Future.value();

  void _saveSeen() {
    final seen = _seen;
    if (seen == null) return;
    final json = {'date': seen.date, 'values': seen.values};
    _seenWrites = _seenWrites
        .then((_) async => (await _storeFn()).setJson(seenKey, json))
        .catchError((Object e) => debugPrint('muhasaba: seen not saved ($e)'));
  }

  /// Adds what the app's own sources counted since the last sync to the
  /// current Muhasaba day (MHS-02). Sources are calendar-day counters; a
  /// source not read back from storage yet is skipped, so its zero isn't
  /// taken as a reset.
  void sync() {
    final azkar = _azkar, deeds = catalog, seen = _seen;
    if (azkar == null || deeds == null || seen == null || !journal.isLoaded) {
      return;
    }
    final calendar = isoDate(clock());
    final last = seen.date == calendar ? seen.values : const <String, int>{};
    final now = autoCounts(
      morningDone: azkar.getProgress('morning') >= 1,
      eveningDone: azkar.getProgress('evening') >= 1,
      quranPages: reading.pagesToday,
      tasbih: dhikr.tasbih.todayCounts,
    );
    bool ready(String id) => switch (id) {
      'morning' || 'evening' => azkar.isRestored,
      'quran' => reading.isLoaded,
      _ => dhikr.tasbih.isLoaded,
    };
    final date = today;
    final values = {...last};
    for (final e in now.entries) {
      if (!ready(e.key)) continue;
      final delta = e.value - (last[e.key] ?? 0);
      values[e.key] = e.value;
      final deed = deeds.byId(e.key);
      if (deed != null && delta > 0) journal.addAuto(date, deed, delta);
    }
    if (seen.date != calendar || !mapEquals(values, seen.values)) {
      _seen = (date: calendar, values: values);
      _saveSeen();
    }
  }

  /// Delete all (MHS-07): the journal and the Quran pages read. What the
  /// counters show now stays counted as seen, so it isn't added back.
  Future<void> clearAll() async {
    await Future.wait([journal.load(), reading.load()]);
    await journal.clear();
    await reading.clear();
    sync();
  }

  @override
  void dispose() {
    _azkar?.removeListener(sync);
    dhikr.tasbih.removeListener(sync);
    reading.removeListener(sync);
    journal.dispose();
    super.dispose();
  }
}
