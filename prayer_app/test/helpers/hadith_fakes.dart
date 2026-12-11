import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Serves the committed hadith pack (web/packs/hadith) like the static
/// host does; tests never hit the network. [corrupt] flips a byte of that
/// file; [requests] collects every URL; [offline] fails every request.
http.Client fakeHadithServer({
  List<Uri>? requests,
  String? corrupt,
  bool offline = false,
}) => MockClient((req) async {
  requests?.add(req.url);
  if (offline) throw http.ClientException('offline', req.url);
  final f = File('web/packs/hadith/${req.url.pathSegments.last}');
  if (!f.existsSync()) return http.Response('not found', 404);
  final bytes = f.readAsBytesSync();
  if (req.url.pathSegments.last == corrupt) bytes[bytes.length ~/ 2] ^= 0xff;
  return http.Response.bytes(bytes, 200);
});

/// Bytes of the first [n] pack files in manifest order.
Future<int> packBytes(int n) async {
  final m =
      jsonDecode(File('web/packs/hadith/manifest.json').readAsStringSync())
          as Map;
  return (m['files'] as List)
      .take(n)
      .fold<int>(0, (s, f) => s + ((f as Map)['bytes'] as int));
}
