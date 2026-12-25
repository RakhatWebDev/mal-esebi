import 'dart:js_interop';

@JS('navigator.storage')
external _StorageManager? get _storage;

extension type _StorageManager(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> persist();
}

/// Asks the browser not to delete the database when the device runs out of
/// space. The browser may refuse.
void requestPersistentStorage() => _storage?.persist().toDart.ignore();
