import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/result.dart';

/// Small JSON storage for settings-sized data (bookmarks, muhasaba, habits).
/// Values are stored as `{"v": version, "data": …}` so a format change can be
/// detected instead of mis-read. Spec 000 KV-01…03.
abstract class KeyValueStore {
  /// The value at [key], `Ok(null)` if absent or written with another
  /// [version], or a [Failure] if it can't be decoded (it is then removed).
  Future<Result<Object?>> getJson(String key, {int version = 1});

  Future<void> setJson(String key, Object? value, {int version = 1});

  Future<void> remove(String key);

  /// Our keys starting with [prefix], sorted.
  Future<List<String>> keys(String prefix);

  /// Writes an undecoded string; for tests of corrupt data only.
  Future<void> debugWriteRaw(String key, String raw);
}

/// Shared decoding for both implementations.
mixin _Envelope on KeyValueStore {
  Future<String?> readRaw(String key);

  Future<Result<Object?>> decode(String key, int version) async {
    final raw = await readRaw(key);
    if (raw == null) return const Ok(null);
    try {
      final j = jsonDecode(raw);
      if (j is! Map || !j.containsKey('v')) {
        throw const FormatException('missing version envelope');
      }
      return Ok(j['v'] == version ? j['data'] : null);
    } on FormatException catch (e) {
      await remove(key);
      return Failure('Corrupt value at "$key" was removed', e);
    }
  }

  String encode(Object? value, int version) =>
      jsonEncode({'v': version, 'data': value});
}

/// `shared_preferences`-backed store. Keys are prefixed with `kv.` so they
/// never collide with older settings keys.
class SharedPrefsKeyValueStore extends KeyValueStore with _Envelope {
  static const _ns = 'kv.';
  final SharedPreferences _prefs;
  SharedPrefsKeyValueStore(this._prefs);

  static Future<SharedPrefsKeyValueStore> create() async =>
      SharedPrefsKeyValueStore(await SharedPreferences.getInstance());

  @override
  Future<String?> readRaw(String key) async => _prefs.getString('$_ns$key');

  @override
  Future<Result<Object?>> getJson(String key, {int version = 1}) =>
      decode(key, version);

  @override
  Future<void> setJson(String key, Object? value, {int version = 1}) =>
      _prefs.setString('$_ns$key', encode(value, version));

  @override
  Future<void> remove(String key) => _prefs.remove('$_ns$key');

  @override
  Future<List<String>> keys(String prefix) async => [
    for (final k in _prefs.getKeys())
      if (k.startsWith('$_ns$prefix')) k.substring(_ns.length),
  ]..sort();

  @override
  Future<void> debugWriteRaw(String key, String raw) =>
      _prefs.setString('$_ns$key', raw);
}

/// In-memory store: the fake for tests, and the fallback when storage is
/// unavailable.
class MemoryKeyValueStore extends KeyValueStore with _Envelope {
  final Map<String, String> _data = {};

  @override
  Future<String?> readRaw(String key) async => _data[key];

  @override
  Future<Result<Object?>> getJson(String key, {int version = 1}) =>
      decode(key, version);

  @override
  Future<void> setJson(String key, Object? value, {int version = 1}) async =>
      _data[key] = encode(value, version);

  @override
  Future<void> remove(String key) async => _data.remove(key);

  @override
  Future<List<String>> keys(String prefix) async =>
      [for (final k in _data.keys) if (k.startsWith(prefix)) k]..sort();

  @override
  Future<void> debugWriteRaw(String key, String raw) async => _data[key] = raw;
}
