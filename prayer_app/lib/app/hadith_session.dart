import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/hadith/hadith.dart';
import '../core/hadith/hadith_search.dart';
import '../data/hadith_repository.dart';

/// Hadith state shared by Home, the Hadith tab and Bookmarks: the starter
/// set, the downloadable pack and the search index. Nothing loads until a
/// screen asks (spec 000 §12.2, HDT-06).
class HadithSession extends ChangeNotifier {
  final HadithRepository repository;
  HadithSession(this.repository);

  List<Hadith> _starter = const [];
  List<Hadith> get starter => _starter;

  HadithPackState packState = HadithPackState.none;
  DateTime? downloadedAt;

  /// Bytes of the whole pack, once the manifest has been read.
  int? packBytes;

  /// 0…1 while downloading, else null.
  double? progress;
  bool get isDownloading => progress != null;
  String? downloadError;
  HadithCancelToken? _cancel;

  bool _disposed = false;
  Future<void>? _light;

  /// The starter set and the pack's state; cheap (one small asset).
  Future<void> loadLight() => _light ??= _loadLight();

  Future<void> _loadLight() async {
    _starter = await repository.starter();
    await _refreshState();
  }

  Future<void> _refreshState() async {
    packState = await repository.state();
    downloadedAt = await repository.downloadedAt();
    _notify();
  }

  /// Today's hadith from the starter set (HDT-04): the same on every device.
  Hadith? daily(DateTime day) => dailyHadith(_starter, day);

  /// Reads the manifest for the download card's size.
  Future<void> loadManifest() async {
    if (packBytes != null) return;
    final m = await repository.manifest();
    packBytes = m.valueOrNull?.bytes;
    _notify();
  }

  /// Starts or resumes the pack download (HDT-05).
  Future<void> download() async {
    if (isDownloading) return;
    final cancel = _cancel = HadithCancelToken();
    downloadError = null;
    progress = 0;
    _notify();
    try {
      await repository.download(
        cancel: cancel,
        onProgress: (n, total) {
          progress = total == 0 ? 1 : n / total;
          _notify();
        },
      );
      _index = null; // rebuild with the full corpus
    } on HadithDownloadCancelled {
      // Kept files resume on the next call.
    } catch (e) {
      downloadError =
          'دانلود کامل نشد. اتصال را بررسی کنید و دوباره تلاش کنید.';
    } finally {
      progress = null;
      _cancel = null;
      await _refreshState();
    }
  }

  void cancelDownload() => _cancel?.cancel();

  Future<void> deleteDownload() async {
    await repository.delete();
    _index = null;
    await _refreshState();
  }

  /// Items of [category]: the pack's when stored, else the starter's.
  Future<List<Hadith>> items(HadithCategory category) async {
    await loadLight();
    final full = await repository.category(category.name);
    return full ??
        [
          for (final h in _starter)
            if (h.category == category.name) h,
        ];
  }

  /// One hadith by id: the pack's richer copy when stored, else the
  /// starter's. Null when it isn't available offline.
  Future<Hadith?> byId(String id) async {
    await loadLight();
    final starterHit = _starter.where((h) => h.id == id).firstOrNull;
    final cats = starterHit != null
        ? [starterHit.category]
        : (await repository.installed()).toList();
    for (final c in cats) {
      final list = await repository.category(c);
      final hit = list?.where((h) => h.id == id).firstOrNull;
      if (hit != null) return hit;
    }
    return starterHit;
  }

  // ── Search (HDT-02) ──
  HadithIndex? _index;
  Future<HadithIndex>? _building;

  /// Items indexed so far, and how many there will be; null when idle.
  ({int done, int total})? indexing;

  /// The search index, built in slices of [HadithIndex.sliceSize] items
  /// with a frame between them so scrolling stays smooth (HDT-06).
  Future<HadithIndex> index() {
    final ready = _index;
    if (ready != null) return Future.value(ready);
    return _building ??= _build().whenComplete(() => _building = null);
  }

  Future<HadithIndex> _build() async {
    await loadLight();
    final ix = HadithIndex();
    final lists = <List<Hadith>>[];
    for (final c in HadithCategory.values) {
      lists.add(await items(c));
    }
    final all = [for (final l in lists) ...l];
    // Starter-only items not in a stored category still count.
    all.addAll(_starter);
    indexing = (done: 0, total: all.length);
    _notify();
    for (var i = 0; i < all.length; i += HadithIndex.sliceSize) {
      final end = (i + HadithIndex.sliceSize).clamp(0, all.length);
      ix.addSlice(all.sublist(i, end));
      indexing = (done: end, total: all.length);
      _notify();
      await Future<void>.delayed(Duration.zero); // yield a frame
    }
    indexing = null;
    _index = ix;
    _notify();
    return ix;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancel?.cancel();
    super.dispose();
  }
}
