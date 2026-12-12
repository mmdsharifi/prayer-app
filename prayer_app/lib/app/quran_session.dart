import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/quran/quran.dart';
import '../core/quran/quran_fonts.dart';
import '../data/font_downloads.dart';
import '../data/kv_store.dart';
import '../data/quran_repository.dart';
import 'reading_log.dart';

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

  /// Downloadable scripts (QRN-16); null where fonts can't be added.
  final FontDownloads? fonts;

  QuranSession({
    required this.repository,
    required Future<KeyValueStore> Function() store,
    this.fonts,
  }) : _store = store;

  /// Pages read per day (MHS-02, ME-01).
  late final ReadingLog reading = ReadingLog(_store);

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
    // Storage is opened only when a downloaded script is in use.
    if (!font.bundled) unawaited(loadFonts().then((_) => _loadFont(font)));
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

  // Scripts (QRN-16) ----------------------------------------------------------

  /// Downloaded font keys.
  Set<String> fontsInstalled = {};
  final Set<String> _fontsLoaded = {};

  /// Fonts downloading now.
  final Set<String> fontsDownloading = {};
  String? fontError;

  QuranFont get font => QuranFont.byKey(prefs.font);

  /// The family to draw the Arabic with: the chosen script once it is
  /// registered, else the bundled default.
  String get fontFamily => font.bundled || _fontsLoaded.contains(font.key)
      ? font.family
      : QuranFont.standard.family;

  bool _fontsChecked = false;

  /// Finds the downloaded fonts (the Aa sheet calls this when it opens).
  Future<void> loadFonts() async {
    final store = fonts;
    if (store == null || _fontsChecked) return;
    _fontsChecked = true;
    fontsInstalled = await store.installed();
    notifyListeners();
  }

  bool hasFont(QuranFont f) => f.bundled || fontsInstalled.contains(f.key);

  Future<void> _loadFont(QuranFont f) async {
    final store = fonts;
    if (f.bundled || store == null || _fontsLoaded.contains(f.key)) return;
    if (await store.load(f)) {
      _fontsLoaded.add(f.key);
      notifyListeners();
    }
  }

  /// Uses [f], downloading it first when needed.
  Future<void> selectFont(QuranFont f) async {
    if (hasFont(f)) {
      await setPrefs(prefs.copyWith(font: f.key));
      await _loadFont(f);
      return;
    }
    final store = fonts;
    if (store == null || fontsDownloading.contains(f.key)) return;
    fontError = null;
    fontsDownloading.add(f.key);
    notifyListeners();
    try {
      await store.download(f);
      fontsInstalled.add(f.key);
      _fontsLoaded.add(f.key);
      await setPrefs(prefs.copyWith(font: f.key));
    } catch (e) {
      fontError =
          'دانلود خط «${f.name}» کامل نشد. اتصال اینترنت را بررسی کنید.';
    } finally {
      fontsDownloading.remove(f.key);
      notifyListeners();
    }
  }

  Future<void> deleteFont(QuranFont f) async {
    final store = fonts;
    if (f.bundled || store == null) return;
    if (prefs.font == f.key) {
      await setPrefs(prefs.copyWith(font: QuranFont.standard.key));
    }
    await store.delete(f);
    fontsInstalled.remove(f.key);
    notifyListeners();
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

  /// Saved on every scroll settle (QRN-04). With [countPage] the page
  /// counts as read today (MHS-02): only after the reader scrolled there.
  Future<void> savePosition(AyahRef r, {bool countPage = true}) async {
    final m = meta;
    if (countPage && m != null) unawaited(reading.add(m.pageOf(r)));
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
