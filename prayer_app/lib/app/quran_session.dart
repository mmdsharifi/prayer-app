import 'package:flutter/foundation.dart';

import '../core/quran/quran.dart';
import '../data/kv_store.dart';
import '../data/quran_repository.dart';

/// Download state of one pack.
class PackDownload {
  final double progress;
  final String? error;
  const PackDownload(this.progress, [this.error]);
  bool get failed => error != null;
}

/// Quran state for every screen: bundled text and metadata (loaded on first
/// use, never at startup), reader preferences, downloaded packs and the last
/// reading position (QRN-03, QRN-04, D-13).
class QuranSession extends ChangeNotifier {
  static const _prefsKey = 'quran.prefs';
  static const _positionKey = 'quran.position';

  final QuranRepository repository;
  final Future<KeyValueStore> Function() _store;

  QuranSession({
    required this.repository,
    required Future<KeyValueStore> Function() store,
  }) : _store = store;

  QuranMeta? meta;
  QuranText? text;
  List<PackInfo> catalog = const [];
  Set<String> installed = {};
  QuranPrefs prefs = const QuranPrefs();
  AyahRef? position;
  String? loadError;

  /// Loaded content of the chosen translation and tafsir.
  PackContent? translation;
  PackContent? tafsir;

  final Map<String, PackDownload> downloads = {};
  final Set<String> _cancelled = {};

  bool get isReady => meta != null && text != null;

  Future<void>? _light;
  Future<void>? _loading;

  /// Metadata, packs, preferences and position (small; Home uses this).
  Future<void> loadLight() => _light ??= _loadLight();

  /// Everything, including the 1.4 MB text; later calls share one future.
  Future<void> load() => _loading ??= _load();

  Future<void> _loadLight() async {
    final results = await Future.wait([
      repository.meta(),
      repository.catalog(),
    ]);
    meta = results[0].valueOrNull as QuranMeta?;
    catalog = (results[1].valueOrNull as List<PackInfo>?) ?? const [];
    if (meta == null) {
      loadError = 'متن قرآن بارگذاری نشد.';
      _light = null; // allow a retry
      notifyListeners();
      return;
    }
    installed = await repository.installed();
    final store = await _store();
    final p = (await store.getJson(_prefsKey)).valueOrNull;
    if (p is Map<String, dynamic>) prefs = QuranPrefs.fromJson(p);
    final pos = (await store.getJson(_positionKey)).valueOrNull;
    if (pos is List) {
      final r = AyahRef(pos[0] as int, pos[1] as int);
      if (meta!.isValid(r)) position = r;
    }
    notifyListeners();
  }

  Future<void> _load() async {
    await loadLight();
    text = (await repository.text()).valueOrNull;
    if (meta == null || text == null) {
      loadError = 'متن قرآن بارگذاری نشد.';
      _loading = null;
      notifyListeners();
      return;
    }
    await _loadSelected();
    loadError = null;
    notifyListeners();
  }

  Future<void> _loadSelected() async {
    translation = await _open(prefs.translation);
    tafsir = await _open(prefs.tafsir);
  }

  Future<PackContent?> _open(String? key) async {
    if (key == null || !installed.contains(key)) return null;
    return (await repository.pack(key)).valueOrNull;
  }

  PackInfo? packInfo(String key) {
    for (final p in catalog) {
      if (p.key == key) return p;
    }
    return null;
  }

  List<PackInfo> packsOf(PackKind kind) => [
    for (final p in catalog)
      if (p.kind == kind) p,
  ];

  Future<void> setPrefs(QuranPrefs next) async {
    final reload =
        next.translation != prefs.translation || next.tafsir != prefs.tafsir;
    prefs = next;
    notifyListeners();
    await (await _store()).setJson(_prefsKey, next.toJson());
    if (reload) {
      await _loadSelected();
      notifyListeners();
    }
  }

  /// Saved on every scroll settle (QRN-04).
  Future<void> savePosition(AyahRef r) async {
    if (r == position) return;
    position = r;
    notifyListeners();
    await (await _store()).setJson(_positionKey, r.toJson());
  }

  /// Downloads [key]; on success it becomes the selected pack of its kind
  /// when none is selected yet.
  Future<void> download(String key) async {
    if (downloads[key] != null && !downloads[key]!.failed) return;
    _cancelled.remove(key);
    downloads[key] = const PackDownload(0);
    notifyListeners();
    final result = await repository.download(
      key,
      onProgress: (p) {
        downloads[key] = PackDownload(p);
        notifyListeners();
      },
      isCancelled: () => _cancelled.contains(key),
    );
    if (_cancelled.remove(key)) {
      downloads.remove(key);
      notifyListeners();
      return;
    }
    if (result.valueOrNull == null) {
      downloads[key] = const PackDownload(
        0,
        'دانلود ناموفق بود. دوباره تلاش کنید.',
      );
      notifyListeners();
      return;
    }
    downloads.remove(key);
    installed = {...installed, key};
    final info = packInfo(key);
    if (info?.kind == PackKind.translation && prefs.translation == null) {
      await setPrefs(
        prefs.copyWith(translation: () => key, showTranslation: true),
      );
    } else if (info?.kind == PackKind.tafsir && prefs.tafsir == null) {
      await setPrefs(prefs.copyWith(tafsir: () => key, showTafsir: true));
    } else {
      await _loadSelected();
    }
    notifyListeners();
  }

  void cancel(String key) {
    _cancelled.add(key);
  }

  Future<void> delete(String key) async {
    await repository.delete(key);
    installed = {...installed}..remove(key);
    var next = prefs;
    if (prefs.translation == key) next = next.copyWith(translation: () => null);
    if (prefs.tafsir == key) next = next.copyWith(tafsir: () => null);
    if (next != prefs) {
      await setPrefs(next);
    } else {
      notifyListeners();
    }
  }
}
