import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../core/app_settings.dart' show AppClock;
import '../core/azkar_controller.dart';
import '../core/dhikr/dhikr_library.dart';
import '../core/prayer_data.dart';
import '../data/kv_store.dart';

/// The Dhikr tab's state (DHK-*): the merged library, the one azkar
/// controller shared by Home and the tab (so progress is the same in both
/// and survives a restart, DHK-02), and the free counter (DHK-04).
class DhikrSession extends ChangeNotifier {
  final Future<KeyValueStore> Function() _store;
  final AssetBundle? _bundle;
  final DateTime Function() clock;

  DhikrSession(this._store, {AssetBundle? bundle, this.clock = AppClock.now})
    : _bundle = bundle;

  static const progressKey = 'azkar.progress';

  AzkarController? _azkar;
  DhikrLibrary? _library;
  Future<void>? _loading;
  Object? loadError;

  late final TasbihCounter tasbih = TasbihCounter(_store, clock: clock);

  DhikrLibrary? get library => _library;

  /// The shared controller. Morning/evening work at once; the library's
  /// other sets are added by [load].
  AzkarController azkar(PrayerData data) {
    final existing = _azkar;
    if (existing != null) return existing;
    final c = AzkarController(
      morningList: data.fullMorningAzkar,
      eveningList: data.fullEveningAzkar,
      clock: clock,
    );
    _azkar = c;
    _restore(c);
    return c;
  }

  Future<void> _restore(AzkarController c) async {
    final store = await _store();
    final saved = await store.getJson(progressKey);
    c.restore(saved.valueOrNull);
    c.addListener(() => store.setJson(progressKey, c.toJson()));
  }

  /// Loads the library (once) and registers its sets on the controller.
  Future<void> load(PrayerData data) => _loading ??= _load(data);

  Future<void> _load(PrayerData data) async {
    try {
      final bundle = _bundle ?? rootBundle;
      Future<Map<String, dynamic>> read(String path) async =>
          jsonDecode(await bundle.loadString(path)) as Map<String, dynamic>;
      final files = await Future.wait([
        read('assets/dhikr/hisn.json'),
        read('assets/category_mapping.json'),
        read('assets/alamal/dhikr_tiles.json'),
        read('assets/dhikr/tasbih.json'),
      ]);
      final lib = DhikrLibrary.parse(
        morning: DhikrSet(
          id: 'morning',
          title: 'اذکار صبح',
          items: data.fullMorningAzkar,
        ),
        evening: DhikrSet(
          id: 'evening',
          title: 'اذکار شام',
          items: data.fullEveningAzkar,
        ),
        hisn: files[0],
        groups: files[1],
        tiles: files[2],
        tasbih: files[3],
      );
      final c = azkar(data);
      for (final s in lib.sets.values) {
        if (s.id != 'morning' && s.id != 'evening') {
          c.registerSet(s.id, s.items);
        }
      }
      _library = lib;
      await tasbih.load(lib.tasbihPhrases);
    } catch (e) {
      loadError = e;
      _loading = null;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _azkar?.dispose();
    tasbih.dispose();
    super.dispose();
  }
}

/// The free counter (DHK-04): a preset or custom phrase, a target, and a
/// count per phrase that starts again each day.
class TasbihCounter extends ChangeNotifier {
  final Future<KeyValueStore> Function() _store;
  final DateTime Function() clock;
  TasbihCounter(this._store, {this.clock = AppClock.now});

  static const storeKey = 'tasbih';
  static const targets = [33, 99, 100];

  List<String> _phrases = const [];
  String _phrase = '';
  int _target = 33;
  final Map<String, int> _counts = {};
  String _date = '';
  bool _loaded = false;

  List<String> get phrases => _phrases;
  String get phrase => _phrase;
  int get target => _target;
  int get count => _countsToday[_phrase] ?? 0;
  bool get isLoaded => _loaded;

  /// Today's count for [phrase].
  int countOf(String phrase) => _countsToday[phrase] ?? 0;

  /// Today's count for every phrase (Muhasaba's dhikr counts, MHS-02).
  Map<String, int> get todayCounts => Map.unmodifiable(_countsToday);

  /// Rounds of [target] finished for the current phrase.
  int get rounds => _target > 0 ? count ~/ _target : 0;

  String get _today {
    final n = clock();
    return '${n.year}-${n.month}-${n.day}';
  }

  Map<String, int> get _countsToday {
    if (_date != _today) {
      _date = _today;
      _counts.clear();
    }
    return _counts;
  }

  Future<void> load(List<String> phrases) async {
    _phrases = phrases;
    final saved = (await (await _store()).getJson(storeKey)).valueOrNull;
    if (saved is Map) {
      final t = saved['target'];
      if (t is int && t > 0) _target = t;
      final p = saved['phrase'];
      if (p is String && p.isNotEmpty) _phrase = p;
      if (saved['date'] == _today && saved['counts'] is Map) {
        _date = _today;
        for (final e in (saved['counts'] as Map).entries) {
          if (e.value is int) _counts['${e.key}'] = e.value as int;
        }
      }
    }
    if (_phrase.isEmpty && phrases.isNotEmpty) _phrase = phrases.first;
    _loaded = true;
    notifyListeners();
  }

  /// Adds one; returns true when this tap completes a round of [target].
  bool increment() {
    final next = count + 1;
    _countsToday[_phrase] = next;
    _changed();
    return _target > 0 && next % _target == 0;
  }

  void reset() {
    _countsToday[_phrase] = 0;
    _changed();
  }

  void select(String phrase) {
    if (phrase.trim().isEmpty || phrase == _phrase) return;
    _phrase = phrase.trim();
    _changed();
  }

  void setTarget(int target) {
    if (target <= 0 || target == _target) return;
    _target = target;
    _changed();
  }

  /// Writes run in order, so an older count can't land after a newer one.
  Future<void> _writes = Future.value();

  void _changed() {
    notifyListeners();
    final json = {
      'date': _today,
      'phrase': _phrase,
      'target': _target,
      'counts': Map<String, int>.of(_countsToday),
    };
    _writes = _writes
        .then((_) async => (await _store()).setJson(storeKey, json))
        .catchError((Object e) => debugPrint('tasbih: save failed ($e)'));
  }
}
