import 'dart:typed_data';

import 'dart:ui' show loadFontFromList;
import 'package:http/http.dart' as http;

import '../core/quran/quran_fonts.dart';
import 'blob/blob_store.dart';

/// Quran fonts the user downloads (QRN-16): stored as `font.{key}` blobs and
/// registered with the engine at runtime.
class FontDownloads {
  final Future<BlobStore>? _given;
  final http.Client _client;
  final Future<void> Function(Uint8List bytes, String family) _register;

  /// Opened on first use, not at startup.
  late final Future<BlobStore> _blobs = _given ?? BlobStore.open();

  FontDownloads({
    Future<BlobStore>? blobs,
    http.Client? client,
    Future<void> Function(Uint8List bytes, String family)? register,
  }) : _given = blobs,
       _client = client ?? http.Client(),
       _register = register ?? ((b, f) => loadFontFromList(b, fontFamily: f));

  static String _key(QuranFont f) => 'font.${f.key}';

  /// Keys of the downloaded fonts.
  Future<Set<String>> installed() async {
    final keys = await (await _blobs).keys();
    return {
      for (final f in QuranFont.all)
        if (!f.bundled && keys.contains(_key(f))) f.key,
    };
  }

  /// Downloads [font] and registers it. Throws on a network error.
  Future<void> download(QuranFont font) async {
    final res = await _client.get(font.url!);
    if (res.statusCode != 200) {
      throw http.ClientException('HTTP ${res.statusCode}', font.url);
    }
    await (await _blobs).writeBytes(
      _key(font),
      res.bodyBytes,
      type: 'font/ttf',
    );
    await _register(res.bodyBytes, font.family);
  }

  /// Registers a downloaded [font]; false when it isn't stored.
  Future<bool> load(QuranFont font) async {
    final bytes = await (await _blobs).readBytes(_key(font));
    if (bytes == null) return false;
    await _register(bytes, font.family);
    return true;
  }

  Future<void> delete(QuranFont font) async =>
      (await _blobs).delete(_key(font));
}
