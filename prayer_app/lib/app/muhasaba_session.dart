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

  late final MuhasabaJournal journal;

  MuhasabaSession({
    required Future<KeyValueStore> Function() store,
    required this.dhikr,
    required this.reading,
    required this.settings,
    required this.maghrib,
    this.clock = AppClock.now,
    AssetBundle? bundle,
  }) : _bundle = bundle {
    journal = MuhasabaJournal(store);
  }

  DeedCatalog? catalog;
  Object? loadError;
  Future<void>? _loading;
  AzkarController? _azkar;

  bool get isReady => catalog != null && journal.isLoaded;

  /// The Muhasaba date now (MHS-06).
  String get today => muhasabaDay(
    clock(),
    boundary: settings.value.dayBoundary,
    maghrib: maghrib(),
  );

  Future<void> load(PrayerData data) => _loading ??= _load(data);

  Future<void> _load(PrayerData data) async {
    try {
      final bundle = _bundle ?? rootBundle;
      final raw = utf8.decode(
        (await bundle.load('assets/alamal/deeds.json')).buffer.asUint8List(),
      );
      catalog = DeedCatalog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      // Listen before anything shows, so a count made now is not missed.
      _azkar = dhikr.azkar(data)..addListener(sync);
      dhikr.tasbih.addListener(sync);
      reading.addListener(sync);
      await Future.wait([journal.load(), reading.load()]);
      sync();
      // The library brings the free counter's saved counts.
      dhikr.load(data).then((_) => sync(), onError: (_) {});
    } catch (e) {
      loadError = e;
      _loading = null;
    }
    notifyListeners();
  }

  /// Writes today's known counts (MHS-02). Calendar-day sources don't
  /// match the next Islamic day after maghrib, so they wait until midnight.
  void sync() {
    final azkar = _azkar;
    if (azkar == null || !journal.isLoaded) return;
    final date = today;
    if (date != isoDate(clock())) return;
    journal.syncAuto(
      date,
      autoCounts(
        morningDone: azkar.getProgress('morning') >= 1,
        eveningDone: azkar.getProgress('evening') >= 1,
        quranPages: reading.pagesToday,
        tasbih: dhikr.tasbih.todayCounts,
      ),
    );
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
