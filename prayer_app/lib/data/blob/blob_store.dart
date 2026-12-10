import 'blob_store_stub.dart'
    if (dart.library.js_interop) 'blob_store_web.dart'
    if (dart.library.io) 'blob_store_io.dart';

/// Storage for large text blobs (downloaded Quran packs, later hadith data)
/// that don't fit settings-sized stores: the Cache API on web (no 5 MB
/// localStorage cap), files on native (spec 000 §8, D-8).
abstract class BlobStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<Set<String>> keys();

  /// The platform store; falls back to memory where none is available.
  static Future<BlobStore> open() async {
    try {
      return await openPlatformBlobStore();
    } catch (e) {
      return MemoryBlobStore();
    }
  }
}

class MemoryBlobStore implements BlobStore {
  final Map<String, String> _m = {};

  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> write(String key, String value) async => _m[key] = value;
  @override
  Future<void> delete(String key) async => _m.remove(key);
  @override
  Future<Set<String>> keys() async => _m.keys.toSet();
}
