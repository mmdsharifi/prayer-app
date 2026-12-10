import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'blob_store.dart';

Future<BlobStore> openPlatformBlobStore() async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory('${base.path}/blobs');
  await dir.create(recursive: true);
  return _FileBlobStore(dir);
}

/// One file per key; keys are restricted to `[a-z0-9_.-]`.
class _FileBlobStore implements BlobStore {
  final Directory dir;
  _FileBlobStore(this.dir);

  File _file(String key) {
    if (!RegExp(r'^[a-z0-9_.-]+$').hasMatch(key)) {
      throw ArgumentError.value(key, 'key');
    }
    return File('${dir.path}/$key');
  }

  @override
  Future<String?> read(String key) async {
    final f = _file(key);
    return await f.exists() ? f.readAsString() : null;
  }

  @override
  Future<void> write(String key, String value) async {
    // Write then rename, so a crash never leaves half a pack.
    final tmp = File('${_file(key).path}.tmp');
    await tmp.writeAsString(value, flush: true);
    await tmp.rename(_file(key).path);
  }

  @override
  Future<void> writeBytes(
    String key,
    Uint8List bytes, {
    String type = 'audio/mpeg',
  }) async {
    final tmp = File('${_file(key).path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(_file(key).path);
  }

  @override
  Future<Uint8List?> readBytes(String key) async {
    final f = _file(key);
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<Uri?> playableUri(String key) async {
    final f = _file(key);
    return await f.exists() ? f.uri : null;
  }

  @override
  Future<void> delete(String key) async {
    final f = _file(key);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<Set<String>> keys() async => {
    await for (final e in dir.list())
      if (e is File && !e.path.endsWith('.tmp')) e.uri.pathSegments.last,
  };
}
