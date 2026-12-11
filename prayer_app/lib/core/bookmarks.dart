import 'package:flutter/foundation.dart';

import '../data/kv_store.dart';

/// What a bookmark points at (spec 000 BMK-01).
enum BookmarkType {
  ayah('آیه'),
  dhikr('ذکر'),
  hadith('حدیث'),
  moment('لحظه');

  final String label;
  const BookmarkType(this.label);
}

/// One saved item: `{type, id, createdAt, note?}` (BMK-01), plus a display
/// snapshot ([label], [detail]) so the Bookmarks list renders without
/// loading the Quran text or a hadith pack.
@immutable
class Bookmark {
  final BookmarkType type;

  /// Ayah: `s:a`; hadith: its corpus id; dhikr and moment: their data id.
  final String id;
  final DateTime createdAt;
  final String? note;
  final String label;
  final String? detail;

  const Bookmark({
    required this.type,
    required this.id,
    required this.createdAt,
    required this.label,
    this.note,
    this.detail,
  });

  String get key => '${type.name}:$id';

  Map<String, Object?> toJson() => {
    'type': type.name,
    'id': id,
    'createdAt': createdAt.toUtc().toIso8601String(),
    if (note != null) 'note': note,
    'label': label,
    if (detail != null) 'detail': detail,
  };

  /// Null when [j] isn't a bookmark this version understands.
  static Bookmark? fromJson(Object? j) {
    if (j is! Map) return null;
    final type = BookmarkType.values.asNameMap()[j['type']];
    final id = j['id'], at = DateTime.tryParse('${j['createdAt']}');
    if (type == null || id is! String || at == null) return null;
    return Bookmark(
      type: type,
      id: id,
      createdAt: at.toLocal(),
      note: j['note'] as String?,
      label: (j['label'] as String?) ?? id,
      detail: j['detail'] as String?,
    );
  }
}

/// The one bookmark store for every content type (BMK-01). Loads on first
/// use; every change is written through to the [KeyValueStore].
class BookmarkStore extends ChangeNotifier {
  static const storageKey = 'bookmarks';

  final Future<KeyValueStore> Function() _store;
  final DateTime Function() _now;
  BookmarkStore(this._store, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Map<String, Bookmark> _items = {};
  Future<void>? _loading;
  bool _loaded = false;
  bool get isLoaded => _loaded;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final r = await (await _store()).getJson(storageKey);
    final list = r.valueOrNull;
    if (list is List) {
      for (final j in list) {
        final b = Bookmark.fromJson(j);
        if (b != null) _items[b.key] = b;
      }
    }
    _loaded = true;
    notifyListeners();
  }

  /// Newest first, optionally of one [type] (BMK-02).
  List<Bookmark> items([BookmarkType? type]) =>
      [
        for (final b in _items.values)
          if (type == null || b.type == type) b,
      ]..sort((a, b) {
        final c = b.createdAt.compareTo(a.createdAt);
        return c != 0 ? c : a.key.compareTo(b.key);
      });

  bool contains(BookmarkType type, String id) =>
      _items.containsKey('${type.name}:$id');

  /// Adds a bookmark for [type]/[id] stamped now; a no-op if it exists.
  Future<void> add(
    BookmarkType type,
    String id, {
    required String label,
    String? detail,
    String? note,
  }) async {
    await load();
    final b = Bookmark(
      type: type,
      id: id,
      createdAt: _now(),
      label: label,
      detail: detail,
      note: note,
    );
    if (_items.containsKey(b.key)) return;
    _items[b.key] = b;
    await _save();
  }

  /// Removes and returns the bookmark, for undo with [restore].
  Future<Bookmark?> remove(BookmarkType type, String id) async {
    await load();
    final b = _items.remove('${type.name}:$id');
    if (b != null) await _save();
    return b;
  }

  /// Puts back a removed bookmark with its original date (undo).
  Future<void> restore(Bookmark b) async {
    await load();
    _items[b.key] = b;
    await _save();
  }

  /// Adds or removes; returns whether it is bookmarked afterwards.
  Future<bool> toggle(
    BookmarkType type,
    String id, {
    required String label,
    String? detail,
  }) async {
    await load();
    if (contains(type, id)) {
      await remove(type, id);
      return false;
    }
    await add(type, id, label: label, detail: detail);
    return true;
  }

  Future<void> _save() async {
    notifyListeners();
    await (await _store()).setJson(storageKey, [
      for (final b in _items.values) b.toJson(),
    ]);
  }
}
