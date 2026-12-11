import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'pack_platform_stub.dart' show deployedAppBase;

Future<String> gunzipText(Uint8List bytes) async =>
    utf8.decode(gzip.decode(bytes));

Uri appBase() => deployedAppBase;

Future<bool> requestPersistentStorage() async => true;
