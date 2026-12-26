import 'dart:js_interop';

/// Only iPhones and iPads know this word. It is true in an app that was opened
/// from the Home Screen.
@JS('navigator.standalone')
external JSBoolean? get _standalone;

bool get inIphoneBrowser => _standalone?.toDart == false;
