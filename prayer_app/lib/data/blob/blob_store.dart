import 'dart:typed_data';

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

  /// Binary blobs (offline recitation audio, QRN-15).
  Future<void> writeBytes(String key, Uint8List bytes, {String type});

  /// A binary blob's bytes, or null when absent.
  Future<Uint8List?> readBytes(String key);

  /// A URI the audio player can open for a binary blob, or null when absent:
  /// a `blob:` object URL on web, a `file:` URI on native.
  Future<Uri?> playableUri(String key);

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
  final Map<String, Object> _m = {};

  @override
  Future<String?> read(String key) async => switch (_m[key]) {
    final String s => s,
    _ => null,
  };
  @override
  Future<void> write(String key, String value) async => _m[key] = value;
  @override
  Future<void> writeBytes(
    String key,
    Uint8List bytes, {
    String type = 'audio/mpeg',
  }) async => _m[key] = bytes;
  @override
  Future<Uint8List?> readBytes(String key) async => switch (_m[key]) {
    final Uint8List b => b,
    _ => null,
  };
  @override
  Future<Uri?> playableUri(String key) async =>
      _m[key] is Uint8List ? Uri.parse('memory:$key') : null;
  @override
  Future<void> delete(String key) async => _m.remove(key);
  @override
  Future<Set<String>> keys() async => _m.keys.toSet();
}
