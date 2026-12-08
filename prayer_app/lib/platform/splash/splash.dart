/// Removes the HTML splash in web/index.html once real content is on screen.
/// No-op on non-web platforms.
library;

export 'splash_stub.dart' if (dart.library.js_interop) 'splash_web.dart';
