import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<String> gunzipText(Uint8List bytes) async {
  final input = web.Response(bytes.toJS).body!;
  final ds = web.DecompressionStream('gzip');
  final out = input.pipeThrough(
    web.ReadableWritablePair(readable: ds.readable, writable: ds.writable),
  );
  return (await web.Response(out).text().toDart).toDart;
}

/// The document's base URI honours `<base href>` (e.g. `/prayer-app/`).
Uri appBase() => Uri.parse(web.document.baseURI);

Future<bool> requestPersistentStorage() async {
  try {
    return (await web.window.navigator.storage.persist().toDart).toDart;
  } catch (_) {
    return false;
  }
}
