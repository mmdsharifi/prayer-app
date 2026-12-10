import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'blob_store.dart';

Future<BlobStore> openPlatformBlobStore() async => _CacheBlobStore(
  await web.window.caches.open(_CacheBlobStore.cacheName).toDart,
);

/// Cache API storage. Entries live under a synthetic same-origin path so the
/// offline service worker (tool/postbuild_web.mjs) never serves or evicts them.
class _CacheBlobStore implements BlobStore {
  static const cacheName = 'prayer-app-blobs-v1';
  static const _prefix = '/__blobs__/';
  final web.Cache cache;
  _CacheBlobStore(this.cache);

  String _url(String key) => '$_prefix${Uri.encodeComponent(key)}';

  @override
  Future<String?> read(String key) async {
    final res = await cache.match(_url(key).toJS).toDart;
    if (res == null) return null;
    return (await res.text().toDart).toDart;
  }

  @override
  Future<void> write(String key, String value) async {
    final res = web.Response(
      value.toJS,
      web.ResponseInit(
        headers: web.Headers()
          ..set('content-type', 'application/json; charset=utf-8'),
      ),
    );
    await cache.put(_url(key).toJS, res).toDart;
  }

  @override
  Future<void> writeBytes(
    String key,
    Uint8List bytes, {
    String type = 'audio/mpeg',
  }) async {
    final res = web.Response(
      bytes.toJS,
      web.ResponseInit(headers: web.Headers()..set('content-type', type)),
    );
    await cache.put(_url(key).toJS, res).toDart;
  }

  @override
  Future<Uint8List?> readBytes(String key) async {
    final res = await cache.match(_url(key).toJS).toDart;
    if (res == null) return null;
    return (await res.arrayBuffer().toDart).toDart.asUint8List();
  }

  /// The last object URL handed out; revoked on the next, so only one
  /// clip's bytes stay in memory.
  String? _objectUrl;

  @override
  Future<Uri?> playableUri(String key) async {
    final res = await cache.match(_url(key).toJS).toDart;
    if (res == null) return null;
    final blob = await res.blob().toDart;
    if (_objectUrl case final old?) web.URL.revokeObjectURL(old);
    final url = web.URL.createObjectURL(blob);
    _objectUrl = url;
    return Uri.parse(url);
  }

  @override
  Future<void> delete(String key) async {
    await cache.delete(_url(key).toJS).toDart;
  }

  @override
  Future<Set<String>> keys() async {
    final reqs = (await cache.keys().toDart).toDart;
    return {
      for (final r in reqs)
        if (Uri.parse(r.url).path.startsWith(_prefix))
          Uri.decodeComponent(Uri.parse(r.url).path.substring(_prefix.length)),
    };
  }
}
