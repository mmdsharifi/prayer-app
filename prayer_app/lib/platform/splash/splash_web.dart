import 'dart:js_interop';

@JS('hideSplash')
external JSFunction? get _hideSplash;

void hideWebSplash() => _hideSplash?.callAsFunction();
