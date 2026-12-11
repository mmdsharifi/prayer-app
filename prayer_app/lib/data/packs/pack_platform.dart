import 'dart:typed_data';

import 'pack_platform_stub.dart'
    if (dart.library.js_interop) 'pack_platform_web.dart'
    if (dart.library.io) 'pack_platform_io.dart'
    as impl;

/// Decompresses gzip [bytes] to UTF-8 text: `dart:io` on native, the
/// browser's `DecompressionStream` on web (no extra package, HDT-05).
Future<String> gunzipText(Uint8List bytes) => impl.gunzipText(bytes);

/// Where the static data packs live: next to the web build (its base href),
/// or the deployed site on native.
Uri packsBase() => impl.appBase().resolve('packs/');

/// Asks the browser not to evict our storage (HDT-06); no-op on native.
Future<bool> requestPersistentStorage() => impl.requestPersistentStorage();
