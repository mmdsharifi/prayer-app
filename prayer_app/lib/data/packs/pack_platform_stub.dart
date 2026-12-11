import 'dart:typed_data';

Future<String> gunzipText(Uint8List bytes) =>
    throw UnsupportedError('gzip is not available on this platform');

Uri appBase() => deployedAppBase;

Future<bool> requestPersistentStorage() async => false;

/// The GitHub Pages deployment (.github/workflows/ci_cd.yml).
final deployedAppBase = Uri.parse('https://mmdsharifi.github.io/prayer-app/');
